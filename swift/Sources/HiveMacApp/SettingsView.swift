import SwiftUI
import AppKit
import HiveMacCore

/// All settings on one page: Roblox, permissions, the macro, and a "More" fold for the rest.
struct SettingsView: View {
    @EnvironmentObject var model: AppModel

    private func num(_ path: String, _ fallback: Double) -> Binding<Double> {
        Binding(get: { _ = model.settingsVersion; return model.store.double(path, fallback) }, set: { model.set(path, $0) })
    }
    private func int(_ path: String, _ fallback: Int) -> Binding<Int> {
        Binding(get: { _ = model.settingsVersion; return model.store.int(path, fallback) }, set: { model.set(path, $0) })
    }
    private func flag(_ path: String, _ fallback: Bool = false) -> Binding<Bool> {
        Binding(get: { _ = model.settingsVersion; return model.store.bool(path, fallback) }, set: { model.set(path, $0) })
    }
    private func str(_ path: String, _ fallback: String) -> Binding<String> {
        Binding(get: { _ = model.settingsVersion; return model.store.string(path, fallback) }, set: { model.set(path, $0) })
    }

    @State private var savedAt: Date?
    @State private var showMore = ProcessInfo.processInfo.environment["HIVEMAC_OPEN"] != nil

    static let hotbarItems: [(String, String)] = [
        ("", "Empty"), ("sprinkler", "Sprinkler"), ("micro-converter", "Micro-Converter"), ("glitter", "Glitter"),
        ("enzymes", "Enzymes"), ("oil", "Oil"), ("glue", "Glue"), ("gumdrops", "Gumdrops"), ("stinger", "Stinger"), ("other", "Something else")]

    /// What is in hotbar slot `n`. A sprinkler slot is also the key the macro presses to place it.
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

    /// Hotbar slots two columns wide, so seven slots take four rows instead of seven.
    private func hotbarColumn(_ slots: ClosedRange<Int>) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(slots), id: \.self) { n in
                HStack(spacing: Theme.s2) {
                    Text("Slot \(n)").font(Theme.body).foregroundStyle(Theme.wax).frame(width: 48, alignment: .leading)
                    Choice(options: Self.hotbarItems, selection: hotbar(n), width: 160)
                }
                .frame(minHeight: Theme.rowHeight)
            }
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                RobloxSection()

                SectionTitle("Hive")
                SettingRow(label: "Hive color") {
                    Choice(options: [("blue", "Blue"), ("red", "Red"), ("white", "White"), ("mixed", "Mixed")],
                           selection: $model.hive.color, width: 120)
                }
                SettingRow(label: "Backpack percent") { TextField("", value: $model.hive.backpackPercent, format: .number).fieldStyle(width: 64, label: "Backpack percent") }

                SectionTitle("Every field")
                SettingRow(label: "Minutes") { TextField("", value: num("fields.minutes", 10), format: .number).fieldStyle(width: 64, label: "Minutes") }
                SettingRow(label: "Pattern size") {
                    Choice(options: [("xs", "Tiny"), ("s", "Small"), ("m", "Medium"), ("l", "Large"), ("xl", "Huge")], selection: str("fields.size", "m"), width: 120)
                }
                SettingRow(label: "Pattern repeats") { TextField("", value: int("fields.width", 4), format: .number).fieldStyle(width: 64, label: "Pattern repeats") }
                SettingRow(label: "Back to hive") {
                    Choice(options: [("walk", "Walk back"), ("reset", "Respawn")], selection: str("fields.return", "walk"), width: 120)
                }
                HStack {
                    Button("Apply to all fields in this run") { model.applyFieldDefaultsToAll() }
                        .buttonStyle(QuietButtonStyle()).disabled(model.running)
                    Text("New fields get these too, and the backpack percent above.").font(Theme.caption).foregroundStyle(Theme.dust)
                }.padding(.top, Theme.s2)

                SectionTitle("Walking")
                SettingRow(label: "Walk speed, no buffs") { TextField("", value: num("game.walk_speed", 28), format: .number).fieldStyle(width: 64, label: "Walk speed, no buffs") }
                SettingRow(label: "Follow speed buffs") { Toggle("Read haste, bear morph, oil from the buff bar (like Natro)", isOn: flag("game.haste_compensation", true)).toggleStyle(.checkbox) }
                SettingRow(label: "Bear morph adds") { TextField("", value: num("game.bear_morph_bonus", 4), format: .number).fieldStyle(width: 64, label: "Bear morph adds") }
                SettingRow(label: "Default travel") {
                    Choice(options: [("walk", "Walk"), ("cannon", "Cannon")], selection: str("game.travel", "walk"), width: 120)
                }
                if model.store.string("game.travel", "walk") == "cannon" {
                    Text("Cannon: needs the Red Cannon.\nMust have the Glider (Mountain Top Shop, the upgrade of the Parachute).")
                        .font(Theme.caption).foregroundStyle(Theme.dust).fixedSize(horizontal: false, vertical: true)
                        .padding(.bottom, Theme.s2)
                }
                SettingRow(label: "Roblox window") {
                    Choice(options: [("windowed", "Windowed"), ("fullscreen", "Full screen")], selection: str("game.window_mode", "windowed"), width: 120)
                }

                SectionTitle("Sprinkler")
                SettingRow(label: "Type") {
                    Choice(options: Sprinkler.types.map { ($0, $0.capitalized) }, selection: str("game.sprinkler_type", "none"), width: 120)
                }

                SectionTitle("Hotbar")
                HStack(alignment: .top, spacing: Theme.s6) {
                    hotbarColumn(1...4)
                    hotbarColumn(5...7)
                    Spacer(minLength: 0)
                }

                Fold(title: "More", tint: Theme.honeyText, isOpen: $showMore) {
                    VStack(alignment: .leading, spacing: 0) {
                        SettingRow(label: "Practice mode") { Toggle("Press nothing, only read the screen", isOn: flag("app.practice_mode")).toggleStyle(.checkbox) }
                        MoreAppSettings()
                    }
                }
                .padding(.top, Theme.s6)
            HStack {
                Button("Save") { model.set("game.saved", Date().timeIntervalSince1970); model.saveSettings(); savedAt = Date() }
                    .buttonStyle(QuietButtonStyle())
                if let savedAt, Date().timeIntervalSince(savedAt) < 3 {
                    Text("Saved").font(Theme.caption).foregroundStyle(Theme.leaf)
                }
                Spacer()
            }
            .padding(.top, Theme.s6)
            }
            .padding(.horizontal, Theme.s6).padding(.bottom, Theme.s6)
        }
        .onChange(of: model.hive) { _, _ in model.saveSettings() }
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
