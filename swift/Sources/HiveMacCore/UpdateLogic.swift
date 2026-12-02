import Foundation
import CryptoKit

/// Pure logic for the built-in updater: version compare, reading the GitHub releases JSON, hash and
/// signature checks, and when to check. No network and no file access except hashing, so it is all testable.

// MARK: - Versions

/// A version like "0.4.0" or "v0.4.0-beta.1". Missing parts count as 0.
public struct SemanticVersion: Comparable, Equatable, Sendable, CustomStringConvertible {
    public let numbers: [Int]
    public let prerelease: [String]

    public init?(_ text: String) {
        var s = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("v") || s.hasPrefix("V") { s.removeFirst() }
        if let plus = s.firstIndex(of: "+") { s = String(s[..<plus]) }   // build metadata is ignored
        var pre: [String] = []
        if let dash = s.firstIndex(of: "-") {
            pre = s[s.index(after: dash)...].split(separator: ".", omittingEmptySubsequences: false).map(String.init)
            s = String(s[..<dash])
            if pre.contains(where: \.isEmpty) { return nil }
        }
        let parts = s.split(separator: ".", omittingEmptySubsequences: false)
        guard (1...4).contains(parts.count) else { return nil }
        var nums: [Int] = []
        for p in parts {
            guard !p.isEmpty, p.allSatisfy({ $0.isASCII && $0.isNumber }), let n = Int(p) else { return nil }
            nums.append(n)
        }
        numbers = nums
        prerelease = pre
    }

    public var description: String {
        numbers.map(String.init).joined(separator: ".") + (prerelease.isEmpty ? "" : "-" + prerelease.joined(separator: "."))
    }

    public static func == (a: SemanticVersion, b: SemanticVersion) -> Bool { !(a < b) && !(b < a) }

    public static func < (a: SemanticVersion, b: SemanticVersion) -> Bool {
        let n = max(a.numbers.count, b.numbers.count)
        for i in 0..<n {
            let x = i < a.numbers.count ? a.numbers[i] : 0
            let y = i < b.numbers.count ? b.numbers[i] : 0
            if x != y { return x < y }
        }
        // Same numbers: a prerelease is older than the release itself.
        if a.prerelease.isEmpty != b.prerelease.isEmpty { return !a.prerelease.isEmpty }
        for (p, q) in zip(a.prerelease, b.prerelease) where p != q {
            if let pi = Int(p), let qi = Int(q) { return pi < qi }
            if Int(p) != nil { return true }    // numbers sort before words
            if Int(q) != nil { return false }
            return p < q
        }
        return a.prerelease.count < b.prerelease.count
    }
}

// MARK: - Release JSON

public struct ReleaseAsset: Equatable, Sendable {
    public let name: String
    public let url: URL
    public let size: Int
    /// GitHub's own "sha256:<hex>" digest for the asset, when the API reports it.
    public let digest: String?
}

public struct ReleaseInfo: Equatable, Sendable {
    public let version: SemanticVersion
    public let tag: String
    public let notesURL: URL
    public let zip: ReleaseAsset
    /// Asset holding the zip's SHA-256, when the release has one.
    public let hashAsset: ReleaseAsset?
    /// Hex SHA-256 taken from the API digest. Nil when only a separate hash file (or nothing) is published.
    public let expectedSHA256: String?
}

public enum UpdateLogic {
    public static let repoPath = "/jonathanbrantner/hivemac/"
    /// The list of releases, newest first. (/releases/latest is not used: it skips pre-releases, and HiveMac ships as a beta.)
    public static let releasesURL = URL(string: "https://api.github.com/repos/jonathanbrantner/HiveMac/releases?per_page=10")!
    public static let userAgent = "HiveMac-updater"
    public static let acceptLanguage = "en"
    /// A release zip bigger than this is refused (HiveMac is about 2 MB).
    public static let maxZipBytes = 50_000_000

    /// While HiveMac ships as a beta (see the README), a release that GitHub marks "pre-release" is a normal update.
    /// Set this to false when 1.0 ships as a full release: from then on pre-releases are ignored.
    /// Either way the tag must be plain semver (v0.4.0), never v0.4.0-rc.1, and drafts are always ignored.
    public static let acceptsPrereleases = true

    /// The asset name release.sh produces for a version.
    public static func zipName(for version: SemanticVersion) -> String { "HiveMac-\(version)-macOS.zip" }

    /// Reads the GitHub releases list and returns the newest acceptable release. Nil for anything unexpected.
    /// A release is skipped when it is a draft, a pre-release while pre-releases are not accepted, has a tag that is
    /// not plain semver, lacks the zip asset with a sane size, or links anywhere but this repository on github.com over HTTPS.
    public static func parseReleases(_ data: Data, acceptsPrereleases: Bool = acceptsPrereleases) -> ReleaseInfo? {
        guard let list = (try? JSONSerialization.jsonObject(with: data)) as? [[String: Any]] else { return nil }
        return list.compactMap { parseRelease($0, acceptsPrereleases: acceptsPrereleases) }.max { $0.version < $1.version }
    }

    /// One release object (the shape GitHub uses for each entry of the list, and for "latest").
    public static func parseRelease(_ obj: [String: Any], acceptsPrereleases: Bool = acceptsPrereleases) -> ReleaseInfo? {
        guard let tag = obj["tag_name"] as? String,
              let version = SemanticVersion(tag), version.prerelease.isEmpty,
              (obj["draft"] as? Bool) != true,
              acceptsPrereleases || (obj["prerelease"] as? Bool) != true,
              let htmlString = obj["html_url"] as? String, let notes = URL(string: htmlString), isRepoURL(notes),
              let assets = obj["assets"] as? [[String: Any]]
        else { return nil }
        let parsed = assets.compactMap(asset)
        let zipName = zipName(for: version)
        guard let zip = parsed.first(where: { $0.name == zipName }), zip.size > 0, zip.size <= maxZipBytes else { return nil }
        let hashAsset = parsed.first { $0.name == zipName + ".sha256" && $0.size > 0 && $0.size <= 4096 }
        return ReleaseInfo(version: version, tag: tag, notesURL: notes, zip: zip, hashAsset: hashAsset,
                           expectedSHA256: zip.digest.flatMap(hashFromDigest))
    }

    private static func asset(_ dict: [String: Any]) -> ReleaseAsset? {
        guard let name = dict["name"] as? String,
              let link = dict["browser_download_url"] as? String, let url = URL(string: link), isRepoURL(url),
              let size = dict["size"] as? Int
        else { return nil }
        return ReleaseAsset(name: name, url: url, size: size, digest: dict["digest"] as? String)
    }

    /// Only https://github.com/jonathanbrantner/HiveMac/... is trusted as a link target (GitHub ignores letter case in the name).
    public static func isRepoURL(_ url: URL) -> Bool {
        url.scheme == "https" && url.host == "github.com" && url.port == nil && url.user == nil
            && url.path.lowercased().hasPrefix(repoPath)
    }

    /// "sha256:abc..." -> "abc..." (64 lowercase hex), else nil.
    public static func hashFromDigest(_ digest: String) -> String? {
        guard digest.hasPrefix("sha256:") else { return nil }
        return normalizedHash(String(digest.dropFirst(7)))
    }

    /// Reads a `shasum -a 256` style file ("<hex>  HiveMac-0.4.0-macOS.zip") or a bare hex string.
    public static func hashFromFile(_ text: String, expectedName: String) -> String? {
        for line in text.split(whereSeparator: \.isNewline) {
            let parts = line.split(whereSeparator: { $0 == " " || $0 == "\t" || $0 == "*" })
            guard let first = parts.first, let hash = normalizedHash(String(first)) else { continue }
            if parts.count == 1 || parts.last.map(String.init) == expectedName { return hash }
        }
        return nil
    }

    private static func normalizedHash(_ s: String) -> String? {
        let h = s.lowercased()
        return h.count == 64 && h.allSatisfy({ $0.isASCII && $0.isHexDigit }) ? h : nil
    }

    // MARK: Hash

    public static func sha256Hex(of data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    /// Hashes a file in 1 MB pieces.
    public static func sha256Hex(ofFile url: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var hasher = SHA256()
        while let chunk = try handle.read(upToCount: 1 << 20), !chunk.isEmpty { hasher.update(data: chunk) }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    public static func hashMatches(_ actual: String, _ expected: String) -> Bool {
        normalizedHash(actual) != nil && normalizedHash(actual) == normalizedHash(expected)
    }

    // MARK: Signature

    /// What `codesign -dvv` says about an app.
    public struct SignatureInfo: Equatable, Sendable {
        public var identifier: String?
        public var teamID: String?
        public var adHoc: Bool
        public init(identifier: String?, teamID: String?, adHoc: Bool) {
            self.identifier = identifier; self.teamID = teamID; self.adHoc = adHoc
        }
    }

    /// Parses the text `codesign -dvv` prints (it goes to standard error).
    public static func parseSignature(_ output: String) -> SignatureInfo {
        var id: String?, team: String?, adHoc = false
        for line in output.split(whereSeparator: \.isNewline) {
            if line.hasPrefix("Identifier=") { id = String(line.dropFirst("Identifier=".count)) }
            if line.hasPrefix("TeamIdentifier=") {
                let v = String(line.dropFirst("TeamIdentifier=".count))
                team = (v == "not set" || v.isEmpty) ? nil : v
            }
            if line.hasPrefix("Signature=adhoc") { adHoc = true }
        }
        return SignatureInfo(identifier: id, teamID: team, adHoc: adHoc)
    }

    public enum SignatureVerdict: Equatable, Sendable {
        case ok
        case wrongIdentifier
        case teamMismatch
    }

    /// The new app must have the same bundle identifier and the same Team ID as the running app, and be signed the same
    /// way: a copy signed with your own certificate (no Team ID, not ad hoc) does not take an ad hoc release, because
    /// macOS would then forget its permissions. Two ad hoc builds match, but that only proves the file is intact, not who made it.
    /// The caller must also run `codesign --verify --deep --strict` on the new app.
    public static func compareSignatures(running: SignatureInfo, candidate: SignatureInfo) -> SignatureVerdict {
        guard let a = running.identifier, let b = candidate.identifier, a == b else { return .wrongIdentifier }
        return running.teamID == candidate.teamID && running.adHoc == candidate.adHoc ? .ok : .teamMismatch
    }

    // MARK: Schedule

    public static let checkInterval: TimeInterval = 24 * 3600

    /// Check at launch (no earlier check) and then about once a day, only if switched on.
    /// A clock set back counts as "due" so a wrong date cannot block checks forever.
    public static func shouldCheck(now: Date, lastCheck: Date?, enabled: Bool) -> Bool {
        guard enabled else { return false }
        guard let last = lastCheck else { return true }
        let age = now.timeIntervalSince(last)
        return age >= checkInterval || age < 0
    }

    public static func isNewer(_ latest: SemanticVersion, than current: SemanticVersion) -> Bool { latest > current }

    // MARK: Where the app may replace itself

    /// The running app can only swap itself from a normal place: an .app that is not on a mounted disk image
    /// and not an App Translocation copy (what macOS makes of a downloaded, quarantined app that was not moved).
    public static func isInstallablePath(_ path: String) -> Bool {
        path.hasSuffix(".app") && !path.contains("/AppTranslocation/") && !path.hasPrefix("/Volumes/")
    }

    // MARK: Switching it off

    /// True when updates are switched off for the whole app, whatever the setting says: the environment variable
    /// HIVEMAC_DISABLE_UPDATES (1, true or yes) or the Info.plist key HiveMacDisableUpdates (true or 1).
    public static func isHardDisabled(environment: [String: String], infoValue: Any?) -> Bool {
        func truthy(_ s: String) -> Bool { ["1", "true", "yes"].contains(s.lowercased()) }
        if let e = environment["HIVEMAC_DISABLE_UPDATES"], truthy(e) { return true }
        if let b = infoValue as? Bool { return b }
        if let s = infoValue as? String { return truthy(s) }
        return false
    }

    /// The one line shown when an install is pressed while the macro is running.
    public static let runActiveMessage = "A run is going. Stop it first, then press Install again."
    public static let cannotReplaceMessage = "HiveMac cannot replace itself from here. Move it to Applications, or use the release page."

    /// Why an install must not go ahead right now, or nil when it may. A running macro always wins: nothing is swapped or
    /// restarted while a run is going, so a game run is never interrupted.
    public static func installRefusal(runActive: Bool, appPath: String, folderWritable: Bool) -> String? {
        if runActive { return runActiveMessage }
        if !isInstallablePath(appPath) || !folderWritable { return cannotReplaceMessage }
        return nil
    }
}
