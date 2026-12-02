import SwiftUI
import AppKit

/// What the macro did, newest at the bottom. One slim line on top holds the totals and the two actions.
struct LogView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: Theme.s2) {
                Text("\(model.log.count) \(model.log.count == 1 ? "line" : "lines")  \u{00B7}  \(model.stats.cycles) cycles, \(model.stats.converts) converts, \(model.stats.deaths) \(model.stats.deaths == 1 ? "death" : "deaths")")
                    .font(Theme.caption).foregroundStyle(Theme.dust).lineLimit(1).truncationMode(.tail)
                Spacer(minLength: Theme.s2)
                Button { model.saveSnapshot() } label: { Image(systemName: "camera") }
                    .buttonStyle(IconButtonStyle()).help("Save snapshot: the Roblox window, readings, settings and log in one folder")
                    .accessibilityLabel("Save snapshot")
                Button {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(model.log.joined(separator: "\n"), forType: .string)
                } label: { Image(systemName: "doc.on.doc") }
                    .buttonStyle(IconButtonStyle()).help("Copy log").accessibilityLabel("Copy log")
                    .disabled(model.log.isEmpty)
            }
            .padding(.horizontal, Theme.s6).padding(.vertical, Theme.s2)
            Divider().overlay(Theme.grain)
            if !model.logEnabled {
                HStack(spacing: Theme.s3) {
                    Text("Logging is off").font(Theme.bodyStrong).foregroundStyle(Theme.wax)
                    Text("New lines are not kept.").font(Theme.caption).foregroundStyle(Theme.dust)
                    Spacer(minLength: Theme.s2)
                    Button("Turn on logging") { model.setLogging(true) }.buttonStyle(QuietButtonStyle())
                }
                .padding(.horizontal, Theme.s6).padding(.vertical, Theme.s2)
                .accessibilityElement(children: .contain)
                Divider().overlay(Theme.grain)
            }
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: Theme.s1) {
                        ForEach(Array(model.log.enumerated()), id: \.offset) { i, line in
                            entry(line, latest: i == model.log.count - 1).id(i)
                        }
                    }
                    .padding(.horizontal, Theme.s6).padding(.vertical, Theme.s3)
                }
                .overlay {
                    if model.log.isEmpty && model.logEnabled {
                        VStack(spacing: Theme.s2) {
                            Text("Nothing logged yet").font(Theme.serif(17)).foregroundStyle(Theme.wax)
                            Text("Press Start and each step the macro takes shows up here.").font(Theme.caption).foregroundStyle(Theme.dust)
                        }
                    }
                }
                .onChange(of: model.log.count) { _, count in proxy.scrollTo(count - 1, anchor: .bottom) }
            }
        }
    }

    /// A log line is "time  message". The time is quiet, the newest message is bright, problems are red.
    private func entry(_ line: String, latest: Bool) -> some View {
        let parts = line.components(separatedBy: "  ")
        let time = parts.count > 1 ? parts[0] : ""
        let text = parts.count > 1 ? parts.dropFirst().joined(separator: "  ") : line
        let bad = text.lowercased().hasPrefix("error") || text.lowercased().contains("failed")
        return HStack(alignment: .firstTextBaseline, spacing: Theme.s3) {
            Text(time).foregroundStyle(Theme.dust).frame(width: 80, alignment: .leading)
            Text(text).foregroundStyle(bad ? Theme.ember : (latest ? Theme.wax : Theme.resin))
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(.system(size: 12, design: .monospaced)).textSelection(.enabled)
    }
}
