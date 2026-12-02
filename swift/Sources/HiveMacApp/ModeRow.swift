import SwiftUI
import HiveMacCore

/// What the whole run does: nothing special (the field list and its steps), cycle the boosters, or work for one quest giver.
struct ModeRow: View {
    @EnvironmentObject var model: AppModel
    @State private var pending: String?

    private func isOn(_ b: Booster) -> Binding<Bool> {
        Binding(get: { model.profile.boosters.contains(b.rawValue) },
                set: { on in
                    model.profile.boosters.removeAll { $0 == b.rawValue }
                    if on { model.profile.boosters.append(b.rawValue) }
                })
    }

    private func timerText(_ giver: String) -> String {
        let key = giver + " quest"
        let left = model.mobTimers.remaining(key, now: Date().timeIntervalSince1970)
        return MobTimers.respawn[key] == 0 ? "no cooldown" : MobTimers.describe(remaining: left, timed: true)
    }

    private var modeBinding: Binding<String> {
        Binding(get: { model.profile.mode },
                set: { new in
                    guard new != model.profile.mode else { return }
                    let loss = model.profile.lossOnEntering(new)
                    if loss.fields + loss.steps > 0 { pending = new } else { model.profile.enterMode(new) }
                })
    }

    private var hasBlessingPicture: Bool {
        _ = model.settingsVersion
        let fm = FileManager.default
        return fm.fileExists(atPath: model.dirs.templates.appendingPathComponent("balloon_blessing.png").path)
            || fm.fileExists(atPath: AppModel.builtInHud.appendingPathComponent("balloon_blessing.png").path)
    }

    private var confirmText: String {
        guard let new = pending else { return "" }
        let l = model.profile.lossOnEntering(new)
        var parts: [String] = []
        if l.fields > 0 { parts.append("\(l.fields) other field\(l.fields == 1 ? "" : "s")") }
        if l.steps > 0 { parts.append("\(l.steps) step\(l.steps == 1 ? "" : "s")") }
        let keep = model.profile.fields.first.map { $0.name.capitalized } ?? "the first field"
        return "This keeps \(keep) and removes \(parts.joined(separator: " and "))."
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.s2) {
            HStack(spacing: Theme.s3) {
                Text("Run mode").font(Theme.body).foregroundStyle(Theme.resin)
                Choice(options: [("none", "None"), ("booster", "Booster mode"), ("quests", "Quests")],
                       selection: modeBinding, width: 130).disabled(model.running)
                switch model.profile.mode {
                case "booster":
                    ForEach(Booster.allCases, id: \.rawValue) { b in
                        Toggle(b.title, isOn: isOn(b)).toggleStyle(.checkbox).font(Theme.body).disabled(model.running)
                    }
                case "quests":
                    Choice(options: QuestGivers.all.map { ($0, $0.capitalized) }, selection: $model.profile.questGiver, width: 130)
                        .disabled(model.running).accessibilityLabel("Quest giver")
                    Text(timerText(model.profile.questGiver)).font(Theme.caption).foregroundStyle(Theme.dust)
                default:
                    AutoBoostRow(part: .toggle)
                    blessingToggle
                }
                Spacer(minLength: 0)
            }
            if model.profile.mode != "none" || model.profile.autoBoost.enabled {
              HStack(spacing: Theme.s4) {
                if model.profile.mode == "none" {
                    if model.profile.autoBoost.enabled { AutoBoostRow(part: .slots) }
                } else {
                    Toggle("Wealth clock", isOn: $model.profile.modeClock).toggleStyle(.checkbox).font(Theme.body).disabled(model.running)
                    blessingToggle
                }
                Spacer(minLength: 0)
              }
            }
        }
        .padding(Theme.s3)
        .background(RoundedRectangle(cornerRadius: Theme.controlRadius).fill(Theme.plank.opacity(0.5)))
        .confirmationDialog("Switch to \(pending == "quests" ? "Quests" : "Booster mode")?", isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } })) {
            Button("Switch", role: .destructive) { if let p = pending { model.profile.enterMode(p) }; pending = nil }
            Button("Cancel", role: .cancel) { pending = nil }
        } message: { Text(confirmText) }
    }

    private var blessingToggle: some View {
        HStack(spacing: Theme.s2) {
            Toggle("Keep balloon blessing", isOn: $model.profile.keepBlessing).toggleStyle(.checkbox).font(Theme.body)
                .disabled(model.running || !hasBlessingPicture)
            if !hasBlessingPicture {
                Text("Take the Balloon blessing picture in Settings first").font(Theme.caption).foregroundStyle(Theme.dust)
            }
        }
    }
}
