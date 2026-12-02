import AppKit
import Combine
import HiveMacCore

/// Built-in updater. It asks the public GitHub Releases API for the newest release (no account, no token, nothing
/// identifying: a plain "HiveMac-updater" User-Agent) and shows a quiet row when a newer version exists.
/// Installing downloads the release zip, checks its SHA-256 and code signature, then hands the swap to a small
/// helper script that waits for HiveMac to quit, replaces the app and opens it again.
/// It never installs or restarts while a macro run is going, and it never touches the data folder.
/// All decisions live in UpdateLogic (HiveMacCore) so they can be tested.
@MainActor
final class Updater: ObservableObject {
    enum State: Equatable {
        case idle
        case checking
        case upToDate
        case available(ReleaseInfo)
        case installing(String)
        case failed(String)
    }

    @Published private(set) var state: State = .idle
    /// Why the last install attempt stopped. The release stays available so the user can retry or open the notes.
    @Published private(set) var installError: String?
    /// The Settings switch "Check for updates automatically". Off means no outside connection from the updater at all.
    @Published var checkForUpdates: Bool {
        didSet {
            UserDefaults.standard.set(checkForUpdates, forKey: Self.enabledKey)
            settingChanged()
        }
    }

    private static let enabledKey = "checkForUpdates"
    private static let legacyKey = "checkForUpdatesOnLaunch"   // the older "Check on launch" box; its answer carries over
    private let lastCheckKey = "updateLastCheck"
    private var scheduler: UpdateScheduler?
    private var checkTask: Task<Void, Never>?
    private var installTask: Task<PreparedUpdate, Error>?
    private var isRunActive: () -> Bool = { false }
    private var started = false

    /// The version of this running app, nil for a bare `swift run` build (nothing to compare then).
    private let current: SemanticVersion? = {
        (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String).flatMap(SemanticVersion.init)
    }()
    var currentVersionText: String { current?.description ?? "development build" }

    /// True when this copy can never go online: HIVEMAC_DISABLE_UPDATES in the environment or HiveMacDisableUpdates in Info.plist.
    let hardDisabled = UpdateLogic.isHardDisabled(
        environment: ProcessInfo.processInfo.environment,
        infoValue: Bundle.main.object(forInfoDictionaryKey: "HiveMacDisableUpdates"))

    init() {
        let d = UserDefaults.standard
        checkForUpdates = d.object(forKey: Self.enabledKey) as? Bool ?? d.object(forKey: Self.legacyKey) as? Bool ?? true
    }

    /// The one gate for every request. Off means no check, no download, no timer.
    var networkAllowed: Bool { !hardDisabled && checkForUpdates }

    /// Check shortly after launch, then look again every 6 hours; a check only happens when 24 hours have passed
    /// since the last good one and the setting is on. Switching the setting off removes the timers and cancels a
    /// check or download that is running; switching it on schedules again.
    func start(isRunActive: @escaping () -> Bool) {
        guard !started else { return }
        started = true
        self.isRunActive = isRunActive
        var firstCheck = 30.0
        #if DEBUG
        if ProcessInfo.processInfo.environment["HIVEMAC_UPDATE_FEED"] != nil || ProcessInfo.processInfo.environment["HIVEMAC_UPDATE_HTTP"] != nil { firstCheck = 3 }   // test feed: no wait
        #endif
        let key = lastCheckKey
        scheduler = UpdateScheduler(
            firstDelay: firstCheck,
            isAllowed: { [weak self] in self?.networkAllowed ?? false },
            lastCheck: { UserDefaults.standard.object(forKey: key) as? Date },
            perform: { [weak self] in self?.startCheck(manual: false) })
        settingChanged()
    }

    private func settingChanged() {
        if networkAllowed {
            scheduler?.refresh()
        } else {
            scheduler?.stop()
            checkTask?.cancel(); checkTask = nil
            installTask?.cancel(); installTask = nil
            state = .idle
            installError = nil
        }
    }

    /// The "Check now" button and the timers both come through here, so a switch-off can cancel either.
    func startCheck(manual: Bool) {
        guard networkAllowed, checkTask == nil else { return }
        checkTask = Task { await check(manual: manual); checkTask = nil }
    }

    // MARK: Check

    /// `manual` (the "Check now" button) also reports "up to date" and failures; automatic checks stay silent.
    func check(manual: Bool) async {
        guard networkAllowed else { return }
        if case .installing = state { return }
        guard let current else { return }
        if manual { state = .checking }
        let fetched = try? await Net.data(UpdateLogic.releasesURL)
        guard networkAllowed, !Task.isCancelled else {   // switched off while waiting: show nothing
            if case .checking = state { state = .idle }
            return
        }
        guard let data = fetched else {
            if manual { state = .failed("Could not check for updates.") }
            return
        }
        UserDefaults.standard.set(Date(), forKey: lastCheckKey)
        guard let info = UpdateLogic.parseReleases(data) else {
            // No release with an installable zip (for example only the release page exists): nothing to offer.
            if manual { state = .upToDate } else if case .available = state { state = .idle }
            return
        }
        if UpdateLogic.isNewer(info.version, than: current) {
            state = .available(info)
            #if DEBUG
            if ProcessInfo.processInfo.environment["HIVEMAC_UPDATE_AUTOINSTALL"] != nil { await install() }   // test only
            #endif
        } else if manual {
            state = .upToDate
        } else if case .available = state {
            state = .idle
        }
    }

    // MARK: Install

    func install() async {
        guard networkAllowed, case .available(let info) = state, let current else { return }
        installError = nil
        let appURL = Bundle.main.bundleURL
        // Refuse before downloading anything when a run is going or the app cannot replace itself from here.
        if let why = UpdateLogic.installRefusal(runActive: isRunActive(), appPath: appURL.path,
                                                folderWritable: FileManager.default.isWritableFile(atPath: appURL.deletingLastPathComponent().path)) {
            installError = why
            return
        }
        state = .installing("Downloading")
        do {
            let task = Task.detached { try await Self.prepare(info: info, current: current) }
            installTask = task
            let helper = try await withTaskCancellationHandler { try await task.value } onCancel: { task.cancel() }
            installTask = nil
            guard networkAllowed else { state = .idle; return }
            // The download took a while: a run may have started meanwhile. Look again right before the swap.
            if isRunActive() {
                try? FileManager.default.removeItem(at: helper.work)
                state = .available(info)
                installError = UpdateLogic.runActiveMessage
                return
            }
            state = .installing("Restarting")
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/bin/bash")
            p.arguments = [helper.script.path, String(ProcessInfo.processInfo.processIdentifier),
                           helper.newApp.path, appURL.path, helper.work.path]
            p.environment = ["PATH": "/usr/bin:/bin:/usr/sbin:/sbin", "HIVEMAC_UPDATE_LOG": Self.logPath]
            p.standardInput = FileHandle.nullDevice
            p.standardOutput = FileHandle.nullDevice
            p.standardError = FileHandle.nullDevice
            try p.run()
            NSApplication.shared.terminate(nil)
        } catch let e as UpdateError {
            installTask = nil
            state = networkAllowed ? .available(info) : .idle
            installError = networkAllowed ? e.message : nil
        } catch {
            installTask = nil
            state = networkAllowed ? .available(info) : .idle
            installError = networkAllowed ? "The update did not work. Nothing was changed." : nil
        }
    }

    /// Next to the app's other logs in the system's Logs folder, never inside the data folder.
    nonisolated static var logPath: String { NSHomeDirectory() + "/Library/Logs/HiveMac-update.log" }

    struct PreparedUpdate: Sendable { let script: URL; let newApp: URL; let work: URL }
    struct UpdateError: Error { let message: String }

    /// Download, verify and unpack. Runs off the main thread. Throws before anything is replaced.
    nonisolated private static func prepare(info: ReleaseInfo, current: SemanticVersion) async throws -> PreparedUpdate {
        let fm = FileManager.default
        let appURL = Bundle.main.bundleURL
        guard let script = Bundle.main.url(forResource: "update-helper", withExtension: "sh") else {
            throw UpdateError(message: UpdateLogic.cannotReplaceMessage)
        }

        // The checksum must come from the release; without one nothing is installed.
        var expected = info.expectedSHA256
        if expected == nil, let hashAsset = info.hashAsset, let text = try? await Net.data(hashAsset.url) {
            expected = UpdateLogic.hashFromFile(String(decoding: text, as: UTF8.self), expectedName: info.zip.name)
        }
        guard let expected else {
            throw UpdateError(message: "This release has no checksum, so HiveMac will not install it. Use the release page.")
        }

        let work = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("hivemac-update-\(UUID().uuidString)")
        try fm.createDirectory(at: work, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        var keep = false
        defer { if !keep { try? fm.removeItem(at: work) } }

        let zip = work.appendingPathComponent(info.zip.name)
        guard (try? await Net.download(info.zip.url, to: zip)) != nil,
              let size = (try? fm.attributesOfItem(atPath: zip.path)[.size]) as? Int, size > 0, size <= UpdateLogic.maxZipBytes
        else { throw UpdateError(message: "The download did not finish. Nothing was changed.") }
        guard let actual = try? UpdateLogic.sha256Hex(ofFile: zip), UpdateLogic.hashMatches(actual, expected) else {
            throw UpdateError(message: "The download does not match its checksum, so it was not installed.")
        }

        let out = work.appendingPathComponent("unpacked")
        try fm.createDirectory(at: out, withIntermediateDirectories: false)
        guard run("/usr/bin/ditto", ["-x", "-k", zip.path, out.path]).status == 0,
              (try? fm.contentsOfDirectory(atPath: out.path)) == ["HiveMac.app"]
        else { throw UpdateError(message: "The download could not be unpacked.") }
        let newApp = out.appendingPathComponent("HiveMac.app")

        guard run("/usr/bin/codesign", ["--verify", "--deep", "--strict", newApp.path]).status == 0 else {
            throw UpdateError(message: "The new app's signature is not valid, so it was not installed.")
        }
        let mine = UpdateLogic.parseSignature(run("/usr/bin/codesign", ["-dvv", appURL.path]).output)
        let theirs = UpdateLogic.parseSignature(run("/usr/bin/codesign", ["-dvv", newApp.path]).output)
        switch UpdateLogic.compareSignatures(running: mine, candidate: theirs) {
        case .ok: break
        case .wrongIdentifier: throw UpdateError(message: "The new app is not HiveMac, so it was not installed.")
        case .teamMismatch:
            throw UpdateError(message: "This copy was signed differently than the release. Rebuild from source or use the release page.")
        }
        // The app inside the zip must really be the version the release says, and newer than this one.
        guard let plist = NSDictionary(contentsOf: newApp.appendingPathComponent("Contents/Info.plist")),
              let v = (plist["CFBundleShortVersionString"] as? String).flatMap(SemanticVersion.init),
              v == info.version, v > current
        else { throw UpdateError(message: "The downloaded app has the wrong version, so it was not installed.") }

        let helper = work.appendingPathComponent("update-helper.sh")
        try fm.copyItem(at: script, to: helper)   // a copy, because the running app is about to be replaced
        keep = true
        return PreparedUpdate(script: helper, newApp: newApp, work: work)
    }

    nonisolated private static func run(_ tool: String, _ args: [String]) -> (status: Int32, output: String) {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: tool)
        p.arguments = args
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = pipe
        do { try p.run() } catch { return (-1, "") }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        return (p.terminationStatus, String(decoding: data, as: UTF8.self))
    }
}

/// Network access: no cookies, no cache, no credentials, a plain User-Agent. Failures just throw.
/// This is the only place in HiveMac that opens an outside connection for updates.
enum Net {
    private static let session: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.httpCookieStorage = nil
        c.urlCache = nil
        c.httpShouldSetCookies = false
        c.timeoutIntervalForRequest = 20
        c.timeoutIntervalForResource = 120
        c.requestCachePolicy = .reloadIgnoringLocalCacheData
        c.urlCredentialStorage = nil
        c.httpAdditionalHeaders = ["User-Agent": UpdateLogic.userAgent, "Accept": "application/vnd.github+json, application/octet-stream",
                                   "Accept-Language": UpdateLogic.acceptLanguage]   // fixed, so the Mac's language list is not sent
        return URLSession(configuration: c)
    }()

    struct BadResponse: Error {}

    static func data(_ url: URL) async throws -> Data {
        try Task.checkCancellation()
        #if DEBUG
        if let fake = feedFile(url) { return try Data(contentsOf: fake) }
        let url = testListener(url) ?? url
        #endif
        let (data, response) = try await session.data(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200, data.count <= 2_000_000 else { throw BadResponse() }
        return data
    }

    static func download(_ url: URL, to dest: URL) async throws {
        try Task.checkCancellation()
        #if DEBUG
        if let fake = feedFile(url) { try FileManager.default.copyItem(at: fake, to: dest); return }
        let url = testListener(url) ?? url
        #endif
        let (tmp, response) = try await session.download(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw BadResponse() }
        try FileManager.default.moveItem(at: tmp, to: dest)
    }

    #if DEBUG
    /// Debug builds only: HIVEMAC_UPDATE_FEED=<folder> serves the release list (releases.json) and release files from a folder,
    /// so the update flow can be tried without publishing anything. Release builds do not contain this.
    private static func feedFile(_ url: URL) -> URL? {
        guard let dir = ProcessInfo.processInfo.environment["HIVEMAC_UPDATE_FEED"] else { return nil }
        let name = url == UpdateLogic.releasesURL ? "releases.json" : url.lastPathComponent
        return URL(fileURLWithPath: dir).appendingPathComponent(name)
    }

    /// Debug builds only: HIVEMAC_UPDATE_HTTP=http://127.0.0.1:<port> sends the real request, with the real session and
    /// headers, to a local listener instead of GitHub, to see exactly what goes on the wire.
    private static func testListener(_ url: URL) -> URL? {
        guard let base = ProcessInfo.processInfo.environment["HIVEMAC_UPDATE_HTTP"], let b = URL(string: base),
              b.host == "127.0.0.1" || b.host == "localhost" else { return nil }
        return URL(string: base + url.path + (url.query.map { "?" + $0 } ?? ""))
    }
    #endif
}
