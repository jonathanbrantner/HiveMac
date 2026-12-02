import SwiftUI
import AppKit

struct LogView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: Theme.s1) {
                        ForEach(Array(model.log.enumerated()), id: \.offset) { i, line in
                            entry(line, latest: i == model.log.count - 1).id(i)
                        }
                    }
                    .padding(.horizontal, Theme.s6).padding(.vertical, Theme.s4)
                }
                .overlay {
                    if model.log.isEmpty {
                        VStack(spacing: Theme.s2) {
                            Text("Nothing logged yet").font(Theme.serif(17)).foregroundStyle(Theme.wax)
                            Text("Press Start and each step the macro takes shows up here.").font(Theme.caption).foregroundStyle(Theme.dust)
                        }
                    }
                }
                .onChange(of: model.log.count) { _, count in proxy.scrollTo(count - 1, anchor: .bottom) }
            }
            Divider().overlay(Theme.grain)
            HStack {
                Text("\(model.log.count) lines  \u{00B7}  \(model.stats.cycles) cycles, \(model.stats.converts) converts, \(model.stats.deaths) \(model.stats.deaths == 1 ? "death" : "deaths")").font(Theme.caption).foregroundStyle(Theme.dust)
                Spacer()
                Button("Save snapshot") { model.saveSnapshot() }
                    .buttonStyle(QuietButtonStyle()).help("Saves the Roblox window, readings, settings and log into one folder")
                Button("Copy log") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(model.log.joined(separator: "\n"), forType: .string)
                }.buttonStyle(QuietButtonStyle())
            }
            .padding(.horizontal, Theme.s6).padding(.vertical, Theme.s3)
        }
    }

    /// A log line is "time  message". The time is quiet, the newest message is bright, problems are red.
    private func entry(_ line: String, latest: Bool) -> some View {
        let parts = line.components(separatedBy: "  ")
        let time = parts.count > 1 ? parts[0] : ""
        let text = parts.count > 1 ? parts.dropFirst().joined(separator: "  ") : line
        let bad = text.lowercased().hasPrefix("error") || text.lowercased().contains("failed")
        return HStack(alignment: .firstTextBaseline, spacing: Theme.s3) {
            Text(time).foregroundStyle(Theme.dust).frame(width: 84, alignment: .leading)
            Text(text).foregroundStyle(bad ? Theme.ember : (latest ? Theme.wax : Theme.resin))
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(.system(size: 12, design: .monospaced)).textSelection(.enabled)
    }
}
