import SwiftUI
import AppKit
import HiveMacCore

enum Tab: String, CaseIterable, Identifiable {
    case fields = "Fields", settings = "Settings", log = "Log"
    var id: String { rawValue }

    /// The tabs to show. The Log tab only exists while "Keep a log" is on.
    static func visible(logEnabled: Bool) -> [Tab] { logEnabled ? allCases : allCases.filter { $0 != .log } }
}

struct MainView: View {
    @EnvironmentObject var model: AppModel
    @State private var clickMonitor: Any?

    var body: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: 0).onAppear(perform: installClickAway)
            HeaderView()
            StatusPanel()
            ControlsView().padding(.horizontal, Theme.s6).padding(.top, Theme.s2).padding(.bottom, Theme.s3)
            UpdateBanner()
            TabBar(tab: $model.tab, tabs: Tab.visible(logEnabled: model.logEnabled))
            Group {
                switch model.tab {
                case .fields: FieldsView()
                case .settings: SettingsView()
                case .log: LogView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.bench)
        }
        .background(Theme.shed)
        .tint(Theme.honey)
        .onAppear {
            model.refreshLive()
            if model.tab == .log && !model.logEnabled { model.tab = .settings }
        }
    }
}

/// Name on the left, app settings on the right. The run state lives in the status panel below.
struct HeaderView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        HStack(spacing: Theme.s3) {
            HiveMark(size: 24)
            Text(model.profile.name).font(Theme.serif(20, .semibold)).foregroundStyle(Theme.wax).lineLimit(1).truncationMode(.tail)
            Spacer(minLength: Theme.s4)
            Button { model.settingsPane = .app; model.tab = .settings } label: {
                Image(systemName: "gearshape").font(.system(size: 15))
                    .foregroundStyle(model.permissions.allGranted ? Theme.resin : Theme.ember)
                    .frame(width: 24, height: 24).contentShape(Rectangle())
            }
            .accessibilityLabel("App settings")
            .buttonStyle(.plain).help(model.permissions.allGranted ? "App settings" : "App settings: a permission is missing")
        }
        .padding(.horizontal, Theme.s6)
        .frame(height: 48)
    }
}

/// What matters at a glance: the state and field, the time, and one slim backpack bar.
/// Totals and the pattern line live in the Log tab; the pattern is also the tooltip of the status line.
struct StatusPanel: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var dot: Color {
        switch model.state {
        case .idle: return Theme.dust
        case .gathering: return Theme.leaf
        case .resetting, .converting, .traveling: return Theme.honey
        case .paused: return Theme.resin
        case .warning: return Theme.honey
        case .error: return Theme.ember
        }
    }

    private var timer: String {
        let s = model.runtimeSeconds
        return String(format: "%d:%02d:%02d", s / 3600, (s / 60) % 60, s % 60)
    }

    /// "Gathering on Sunflower", or just the state when no field is known.
    private var headline: String {
        model.currentField.isEmpty || model.state == .idle ? model.state.label : "\(model.state.label) on \(model.currentField.capitalized)"
    }

    var body: some View {
        VStack(spacing: Theme.s3) {
            HStack(spacing: Theme.s2) {
                HexDot(color: dot).modifier(Pulse(active: model.running && !model.paused && !reduceMotion))
                Text(headline).font(Theme.bodyStrong).foregroundStyle(Theme.wax).lineLimit(1)
                    .help(model.detail.replacingOccurrences(of: "_", with: " "))
                if model.stats.deaths > 0 {
                    Text("\(model.stats.deaths) \(model.stats.deaths == 1 ? "death" : "deaths")").font(Theme.caption).foregroundStyle(Theme.ember)
                }
                Spacer(minLength: Theme.s4)
                Text(timer).font(Theme.figure).foregroundStyle(model.running ? Theme.resin : Theme.dust)
                    .accessibilityLabel("Running for \(timer)")
            }
            .accessibilityElement(children: .combine)
            BackpackBar(percent: model.backpack, active: model.running && !model.paused)
            if model.state == .error, !model.detail.isEmpty {
                Text(model.detail).font(Theme.caption).foregroundStyle(Theme.ember).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, Theme.s6).padding(.vertical, Theme.s2)
    }
}

/// A slow breath on the hexagon while a run is going. Skipped when Reduce Motion is on.
struct Pulse: ViewModifier {
    var active: Bool
    @State private var big = false
    func body(content: Content) -> some View {
        content
            .scaleEffect(active && big ? 1.25 : 1).opacity(active && big ? 0.75 : 1)
            .animation(active ? .easeInOut(duration: 1.1).repeatForever(autoreverses: true) : .default, value: big)
            .onAppear { big = true }
    }
}

/// A slim bar with its percent on the same line.
struct BackpackBar: View {
    var percent: Int?
    var active: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        HStack(spacing: Theme.s3) {
            Text("Backpack").font(Theme.caption).foregroundStyle(Theme.dust)
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.plank)
                    Capsule().fill(active ? Theme.honeyText : Theme.dust)
                        .frame(width: g.size.width * CGFloat(min(100, max(0, percent ?? 0))) / 100)
                        .animation(reduceMotion ? nil : .easeOut(duration: 0.4), value: percent)
                    Capsule().strokeBorder(Theme.edge, lineWidth: 1)
                }
            }
            .frame(height: 8)
            Text(percent.map { "\($0)%" } ?? "n/a").font(Theme.figure).foregroundStyle(Theme.wax).frame(width: 40, alignment: .trailing)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Backpack")
        .accessibilityValue(percent.map { "\($0) percent" } ?? "not readable")
    }
}

/// Start while idle; Pause and Stop while a run is going. Same height, text centred, the stop key as a quiet hint.
struct ControlsView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let w: CGFloat = 96
    var body: some View {
        HStack(spacing: Theme.s2) {
            if model.running {
                Button(model.paused ? "Resume" : "Pause") { model.paused ? model.resume() : model.pause() }
                    .buttonStyle(QuietButtonStyle(width: w))
                Button("Stop") { model.stop("stop button") }
                    .buttonStyle(QuietButtonStyle(tint: Theme.ember, width: w))
            } else {
                Button("Start") { model.start() }
                    .buttonStyle(HoneyButtonStyle(width: w))
                    .keyboardShortcut(.return, modifiers: .command)
            }
            Spacer()
            Text("Stop key").font(Theme.caption).foregroundStyle(Theme.dust)
            StopKeyField(compact: true)
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: model.running)
    }
}

extension MainView {
    /// A click anywhere that is not the text being edited ends the edit, like a normal Mac app.
    func installClickAway() {
        guard clickMonitor == nil else { return }
        clickMonitor = NSEvent.addLocalMonitorForEvents(matching: .leftMouseDown) { event in
            guard let window = event.window, let editor = window.firstResponder as? NSTextView, editor.isFieldEditor else { return event }
            let hit = window.contentView?.hitTest(event.locationInWindow)
            if hit !== editor && !(hit?.isDescendant(of: editor) ?? false) { window.makeFirstResponder(nil) }
            return event
        }
    }
}

/// Underlined tabs, centered over a single divider. The selected tab has a honey underline.
struct TabBar: View {
    @Binding var tab: Tab
    var tabs: [Tab] = Tab.allCases
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var underline
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: Theme.s6) {
                ForEach(tabs) { t in
                    Button { if reduceMotion { tab = t } else { withAnimation(.easeOut(duration: 0.2)) { tab = t } } } label: {
                        Text(t.rawValue).font(Theme.bodyStrong)
                            .foregroundStyle(tab == t ? Theme.wax : Theme.resin)
                            .padding(.horizontal, Theme.s2).frame(height: 32)
                            .overlay(alignment: .bottom) {
                                if tab == t { Rectangle().fill(Theme.honey).frame(height: 2).matchedGeometryEffect(id: "underline", in: underline) }
                            }
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(tab == t ? .isSelected : [])
                }
            }
            .frame(maxWidth: .infinity)
            Divider().overlay(Theme.grain)
        }
    }
}
