import SwiftUI
import AppKit
import HiveMacCore

/// Every setting in one place, in five panes: Run (what each run does), Hotbar, Calibrate (finding Roblox),
/// App (the Mac app itself) and Danger (walks and pictures that ship ready). Settings save as they change.
struct SettingsView: View {
    @EnvironmentObject var model: AppModel
    @State private var savedAt: Date?

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: Theme.s2) {
                PaneBar(pane: $model.settingsPane)
                Spacer(minLength: Theme.s2)
                if let savedAt, Date().timeIntervalSince(savedAt) < 3 {
                    Text("Saved").font(Theme.caption).foregroundStyle(Theme.leaf)
                }
                Button("Save") { model.set("game.saved", Date().timeIntervalSince1970); model.saveSettings(); savedAt = Date() }
                    .buttonStyle(QuietButtonStyle()).help("Settings save as you change them. This also stamps the save time.")
            }
            .padding(.horizontal, Theme.s6).padding(.vertical, Theme.s2)
            Divider().overlay(Theme.grain)
            ScrollView {
                Group {
                    switch model.settingsPane {
                    case .run: RunPane()
                    case .hotbar: HotbarPane()
                    case .calibrate: CalibratePane()
                    case .app: AppPane()
                    case .danger: DangerPane()
                    }
                }
                .frame(maxWidth: 760, alignment: .leading)
                .padding(.horizontal, Theme.s6).padding(.bottom, Theme.s6)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .onChange(of: model.hive) { _, _ in model.saveSettings() }
    }
}

/// Typed bindings into the settings store, shared by the panes.
extension AppModel {
    func numBinding(_ path: String, _ fallback: Double) -> Binding<Double> {
        Binding(get: { _ = self.settingsVersion; return self.store.double(path, fallback) }, set: { self.set(path, $0) })
    }
    func intBinding(_ path: String, _ fallback: Int) -> Binding<Int> {
        Binding(get: { _ = self.settingsVersion; return self.store.int(path, fallback) }, set: { self.set(path, $0) })
    }
    func flagBinding(_ path: String, _ fallback: Bool = false) -> Binding<Bool> {
        Binding(get: { _ = self.settingsVersion; return self.store.bool(path, fallback) }, set: { self.set(path, $0) })
    }
    func strBinding(_ path: String, _ fallback: String) -> Binding<String> {
        Binding(get: { _ = self.settingsVersion; return self.store.string(path, fallback) }, set: { self.set(path, $0) })
    }
}

/// What every run does: the hive, the defaults for each field, walking, practice mode.
struct RunPane: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionTitle("Hive")
            Flow {
                SettingCell(label: "Hive color") {
                    Choice(options: [("blue", "Blue"), ("red", "Red"), ("white", "White"), ("mixed", "Mixed")], selection: $model.hive.color, width: 112)
                }
                SettingCell(label: "Backpack percent", hint: "Leave a field when the backpack is this full") {
                    TextField("", value: $model.hive.backpackPercent, format: .number).fieldStyle(width: 64, label: "Backpack percent")
                }
            }

            SectionTitle("Every field")
            Flow {
                SettingCell(label: "Minutes") { TextField("", value: model.numBinding("fields.minutes", 10), format: .number).fieldStyle(width: 64, label: "Minutes") }
                SettingCell(label: "Pattern size") {
                    Choice(options: [("xs", "Tiny"), ("s", "Small"), ("m", "Medium"), ("l", "Large"), ("xl", "Huge")], selection: model.strBinding("fields.size", "m"), width: 112)
                }
                SettingCell(label: "Pattern repeats") { TextField("", value: model.intBinding("fields.width", 4), format: .number).fieldStyle(width: 64, label: "Pattern repeats") }
                SettingCell(label: "Back to hive") {
                    Choice(options: [("walk", "Walk back"), ("reset", "Respawn")], selection: model.strBinding("fields.return", "walk"), width: 112)
                }
            }
            Button("Apply to all fields in this run") { model.applyFieldDefaultsToAll() }
                .buttonStyle(QuietButtonStyle()).disabled(model.running).padding(.top, Theme.s2)
                .help("New fields get these too, and the backpack percent above.")

            SectionTitle("Walking")
            Flow {
                SettingCell(label: "Walk speed", hint: "Walk speed with no buffs") { TextField("", value: model.numBinding("game.walk_speed", 28), format: .number).fieldStyle(width: 64, label: "Walk speed, no buffs") }
                SettingCell(label: "Default travel") {
                    Choice(options: [("walk", "Walk"), ("cannon", "Cannon")], selection: model.strBinding("game.travel", "walk"), width: 112)
                }
            }
            if model.store.string("game.travel", "walk") == "cannon" {
                Text("Cannon: needs the Red Cannon.\nMust have the Glider (Mountain Top Shop, the upgrade of the Parachute).")
                    .font(Theme.caption).foregroundStyle(Theme.dust).fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, Theme.s1)
            }
            HStack(spacing: Theme.s4) {
                Toggle("Follow speed buffs", isOn: model.flagBinding("game.haste_compensation", true)).toggleStyle(.checkbox)
                    .help("Read haste, bear morph and oil from the buff bar (like Natro)")
                if model.store.bool("game.haste_compensation", true) {
                    HStack(spacing: Theme.s2) {
                        Text("Bear morph adds").font(Theme.body).foregroundStyle(Theme.wax).fixedSize()
                        TextField("", value: model.numBinding("game.bear_morph_bonus", 4), format: .number).fieldStyle(width: 56, label: "Bear morph adds")
                    }
                }
            }
            .frame(minHeight: 32)

            SectionTitle("Practice")
            Toggle("Practice mode: press nothing, only read the screen", isOn: model.flagBinding("app.practice_mode")).toggleStyle(.checkbox)
                .frame(minHeight: 32)
        }
    }
}

/// What is on each hotbar slot, and which sprinkler is used. A sprinkler slot is also the key the macro presses to place it.
struct HotbarPane: View {
    @EnvironmentObject var model: AppModel

    static let hotbarItems: [(String, String)] = [
        ("", "Empty"), ("sprinkler", "Sprinkler"), ("micro-converter", "Micro-Converter"), ("glitter", "Glitter"),
        ("enzymes", "Enzymes"), ("oil", "Oil"), ("glue", "Glue"), ("gumdrops", "Gumdrops"), ("stinger", "Stinger"), ("other", "Something else")]

    private func hotbar(_ n: Int) -> Binding<String> {
        Binding(get: {
            _ = model.settingsVersion
            let v = model.store.string("game.hotbar.\(n)", "")
            if v.isEmpty && model.store.string("game.hotbar.set", "") == "" && model.store.string("game.sprinkler_slot_key", "1") == "\(n)" { return "sprinkler" }
            return v
        }, set: { item in
            model.set("game.hotbar.set", "1")
            for k in 1...7 where model.store.string("game.hotbar.\(k)", "") == "sprinkler" && item == "sprinkler" { model.set("game.hotbar.\(k)", "") }
            model.set("game.hotbar.\(n)", item)
            if item == "sprinkler" { model.set("game.sprinkler_slot_key", "\(n)") }
            if item == "micro-converter" { model.set("game.micro_converter_key", "\(n)") }
            if item == "gumdrops" { model.set("game.gumdrops_key", "\(n)") }
            else if model.store.string("game.gumdrops_key", "") == "\(n)" { model.set("game.gumdrops_key", "") }
        })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionTitle("Sprinkler")
            SettingCell(label: "Type") {
                Choice(options: Sprinkler.types.map { ($0, $0.capitalized) }, selection: model.strBinding("game.sprinkler_type", "none"), width: 112)
            }
            SectionTitle("Hotbar slots")
            Flow {
                ForEach(1...7, id: \.self) { n in
                    SettingCell(label: "Slot \(n)") { Choice(options: Self.hotbarItems, selection: hotbar(n), width: 124) }
                }
            }
        }
    }
}

/// Click, then press the key you want. Keys the macro presses itself are refused.
struct StopKeyField: View {
    @EnvironmentObject var model: AppModel
    var compact = false
    @State private var capturing = false
    @State private var monitor: Any?

    var body: some View {
        if compact {
            Button { capturing ? finish() : begin() } label: {
                Text(capturing ? "Press a key" : model.stopKeyName.uppercased())
                    .font(Theme.figure).foregroundStyle(capturing ? Theme.honeyText : Theme.wax)
                    .padding(.horizontal, Theme.s2).frame(minWidth: 28, minHeight: 24)
                    .background(RoundedRectangle(cornerRadius: Theme.controlRadius).fill(Theme.plank))
                    .overlay(RoundedRectangle(cornerRadius: Theme.controlRadius).stroke(capturing ? Theme.honeyText : Theme.edge, lineWidth: 1))
            }
            .buttonStyle(.plain).help("Click, then press the key you want")
            .onDisappear { finish() }
        } else {
            Button { capturing ? finish() : begin() } label: {
                Text(capturing ? "Press a key" : model.stopKeyName.uppercased()).frame(minWidth: 90)
            }
            .buttonStyle(QuietButtonStyle(tint: capturing ? Theme.honeyText : Theme.wax))
            .onDisappear { finish() }
        }
    }

    private func begin() {
        capturing = true
        model.capturingStopKey = true; model.syncHotKey()
        model.stopKeyMessage = nil
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == 53 && model.stopKeyName != "esc" { finish(); return nil }      // Esc cancels
            let name = KeyCodes.name(for: event.keyCode) ?? ""
            model.setStopKey(name)
            finish()
            return nil
        }
    }

    private func finish() {
        capturing = false
        model.capturingStopKey = false; model.syncHotKey()
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }
}
