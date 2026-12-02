import SwiftUI
import AppKit
import Combine
import HiveMacCore
import HiveMacPlatform

/// The app itself (the gear opens this pane): permissions, stop key, phone remote, updates, log, snapshots, data folder.
/// The macro's own settings are in the other panes.
struct AppPane: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var updates: UpdateChecker
    /// The status was only read at launch and on Start, so it could show an old answer. Look again while this is on screen.
    private let tick = Timer.publish(every: 2, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .lastTextBaseline) {
                SectionTitle("Permissions")
                Spacer()
                Menu {
                    Button("Check again") { model.refreshPermissions() }
                    Button("Reset and ask again") {
                        Permissions.reset(); Permissions.request(.screenRecording); Permissions.request(.accessibility)
                        model.refreshPermissions()
                    }
                } label: { Image(systemName: "ellipsis") }
                .menuStyle(.button).menuIndicator(.hidden).buttonStyle(IconButtonStyle()).fixedSize()
                .help("Check again, or reset and ask again when a permission shows as on but does nothing. Then quit and reopen HiveMac.")
                .accessibilityLabel("Permission tools")
            }
            PermissionRow(title: "Screen Recording", ok: model.permissions.screenRecording,
                          why: "Lets HiveMac read the backpack and health bars.", pane: .screenRecording)
            PermissionRow(title: "Accessibility", ok: model.permissions.accessibility,
                          why: "Lets HiveMac press keys.", pane: .accessibility)
            PermissionRow(title: "Input Monitoring", ok: Permissions.inputMonitoring,
                          why: "Only for recording walks. Playing a run does not need it.", pane: .inputMonitoring)
            if !model.permissions.allGranted {
                Text("After turning one on, quit and reopen HiveMac.").font(Theme.caption).foregroundStyle(Theme.dust)
            }
            if let msg = model.stopKeyMessage { Text(msg).font(Theme.caption).foregroundStyle(Theme.ember) }

            SectionTitle("General")
            SettingRow(label: "Stop key") { StopKeyField() }
            SettingRow(label: "Phone remote") {
                Toggle("Control from a phone", isOn: Binding(get: { model.remoteOn }, set: { model.setRemote($0) })).toggleStyle(.checkbox)
            }
            if model.remoteOn {
                HStack(spacing: Theme.s2) {
                    Text(model.remoteURL).font(Theme.caption).foregroundStyle(Theme.resin).lineLimit(1).truncationMode(.middle)
                    Button("Copy link") {
                        NSPasteboard.general.clearContents(); NSPasteboard.general.setString(model.remoteURL, forType: .string)
                    }.buttonStyle(QuietButtonStyle())
                }
                Text("Same Wi-Fi or Tailscale. Anyone with this link can start and stop the macro.").font(Theme.caption).foregroundStyle(Theme.dust)
            }
            if let m = model.remoteMessage { Text(m).font(Theme.caption).foregroundStyle(Theme.ember) }
            UpdateRow(checker: updates)

            SectionTitle("Log and files")
            SettingRow(label: "Keep a log") {
                Flow(spacing: Theme.s3) {
                    Toggle("Record what the macro does", isOn: Binding(get: { _ = model.settingsVersion; return model.logEnabled }, set: { model.setLogging($0) }))
                        .toggleStyle(.checkbox)
                    if model.logEnabled {
                        Choice(options: [("capped", "Newest 2 MB"), ("all", "Keep everything")],
                               selection: Binding(get: { _ = model.settingsVersion; return LogPolicy.fileMode(model.store) }, set: { model.set(LogPolicy.modeKey, $0) }), width: 140)
                            .accessibilityLabel("Log file size")
                    }
                }
            }
            .help("Off: nothing new is recorded in the Log tab or the log file. Lines already kept stay.")
            SettingRow(label: "Auto snapshots") {
                Choice(options: [("keep20", "Newest 20"), ("all", "Keep all"), ("off", "Off")],
                       selection: Binding(get: { _ = model.settingsVersion; return model.store.string("app.snapshots", model.store.bool("app.auto_snapshots", true) ? "keep20" : "off") }, set: { model.set("app.snapshots", $0) }), width: 140)
            }
            SettingRow(label: "Snapshot") {
                Button("Save snapshot") { model.saveSnapshot() }.buttonStyle(QuietButtonStyle())
                    .help("Save the Roblox window, readings and settings in one folder")
            }
            SettingRow(label: "Data folder") {
                Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([model.dirs.data]) }.buttonStyle(QuietButtonStyle())
            }
        }
        .onAppear { model.refreshPermissions() }
        .onReceive(tick) { _ in model.refreshPermissions() }
    }
}
