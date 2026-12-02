import SwiftUI
import AppKit
import HiveMacCore

/// A quiet row under the Start button: shown only when a newer version exists (or while one installs).
/// Not a modal, no filled button: Start stays the only filled button in the window.
struct UpdateBanner: View {
    @EnvironmentObject var updates: Updater
    @EnvironmentObject var model: AppModel

    var body: some View {
        switch updates.state {
        case .available(let info): row(info)
        case .installing(let step): workingRow(step)
        default: EmptyView()
        }
    }

    private func row(_ info: ReleaseInfo) -> some View {
        VStack(alignment: .leading, spacing: Theme.s1) {
            HStack(spacing: Theme.s3) {
                Image(systemName: "arrow.down.circle").font(.system(size: 14)).foregroundStyle(Theme.honeyText).accessibilityHidden(true)
                Text("Update available: v\(info.version.description)").font(Theme.bodyStrong).foregroundStyle(Theme.wax).lineLimit(1)
                Spacer(minLength: Theme.s2)
                Button("Install") { Task { await updates.install() } }
                    .buttonStyle(QuietButtonStyle(tint: Theme.honeyText))
                    .accessibilityLabel("Install version \(info.version.description)")
                    .help(model.running ? "Waits until the run is over" : "Download, check and install, then restart HiveMac")
                Button("Release notes") { NSWorkspace.shared.open(info.notesURL) }
                    .buttonStyle(QuietButtonStyle())
                    .accessibilityLabel("Release notes for version \(info.version.description)")
                    .help("Opens the release page in your browser")
            }
            if let error = updates.installError {
                Text(error).font(Theme.caption).foregroundStyle(Theme.ember).fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel("Update problem: \(error)")
            }
        }
        .padding(.horizontal, Theme.s6).padding(.bottom, Theme.s3)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Update available")
    }

    private func workingRow(_ step: String) -> some View {
        HStack(spacing: Theme.s2) {
            ProgressView().controlSize(.small)
            Text("\(step)...").font(Theme.caption).foregroundStyle(Theme.dust)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Theme.s6).padding(.bottom, Theme.s3)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Update: \(step)")
    }
}

/// The Updates settings in the App pane, under General: the switch, Check now, the always visible line and the "What does this send?" text.
struct UpdatesSettings: View {
    @EnvironmentObject var updates: Updater
    @State private var showDetails = false

    private var on: Bool { updates.networkAllowed }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SettingRow(label: "Updates", hint: "Version \(updates.currentVersionText)") {
                Flow(spacing: Theme.s3) {
                    Toggle("Check for updates automatically", isOn: $updates.checkForUpdates)
                        .toggleStyle(.checkbox).disabled(updates.hardDisabled)
                    if case .checking = updates.state {
                        Text("Checking...").font(Theme.caption).foregroundStyle(Theme.dust)
                    } else {
                        Button("Check now") { updates.startCheck(manual: true) }
                            .buttonStyle(QuietButtonStyle()).disabled(!on)
                            .help(on ? "Ask GitHub if a newer version exists" : "Updates are off")
                    }
                }
            }
            Text(Self.summary(hardDisabled: updates.hardDisabled, enabled: updates.checkForUpdates))
                .font(Theme.caption).foregroundStyle(Theme.dust).fixedSize(horizontal: false, vertical: true)
            if !updates.hardDisabled {
                Button { showDetails.toggle() } label: {
                    HStack(spacing: Theme.s1) {
                        Image(systemName: "chevron.right").font(.system(size: 10, weight: .bold))
                            .rotationEffect(.degrees(showDetails ? 90 : 0)).accessibilityHidden(true)
                        Text("What does this send?")
                        Spacer(minLength: 0)
                    }
                    .font(Theme.caption).foregroundStyle(Theme.resin)
                    .frame(minHeight: 24).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("What does this send?")
                .accessibilityValue(showDetails ? "Expanded" : "Collapsed")
                if showDetails {
                    Text(Self.disclaimer).font(Theme.caption).foregroundStyle(Theme.dust)
                        .fixedSize(horizontal: false, vertical: true).padding(.bottom, Theme.s2)
                }
            }
            if let result { Text(result).font(Theme.caption).foregroundStyle(Theme.resin).padding(.top, Theme.s1) }
        }
    }

    private var result: String? {
        guard on else { return nil }
        switch updates.state {
        case .upToDate: return "HiveMac is up to date."
        case .available(let info): return "Version \(info.version.description) is available. Install it from the row under Start."
        case .failed(let message): return message
        default: return nil
        }
    }

    /// The one line that is always visible.
    static func summary(hardDisabled: Bool, enabled: Bool) -> String {
        if hardDisabled { return "Updates are switched off in this copy of HiveMac. The updater makes no outside connection at all." }
        if !enabled { return "Update checks are off. The updater is not connecting to anything." }
        return "HiveMac only contacts GitHub to look for new versions. Turn this off for no connection at all."
    }

    /// What the update check does and does not do. Kept true by Updater.swift and the Net session in it.
    static let disclaimer = """
        HiveMac goes online only to ask GitHub if a newer version exists. The request says "HiveMac-updater" and nothing else, \
        besides the normal network address any website sees: no identifiers, no usage data, nothing about you, your Mac or the game, \
        and no other server is contacted. Nothing installs until you press Install, and never while a run is going. \
        When this is off, the updater makes no outside connection at all. \
        The phone remote is separate: it is a small page on your own network that you switch on yourself, and it is not part of update checks.
        """
}
