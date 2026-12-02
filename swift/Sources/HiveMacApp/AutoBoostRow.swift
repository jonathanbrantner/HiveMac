import SwiftUI
import HiveMacCore

/// Auto field boost: roll Field Dice or use Glitter from the hotbar when a field is not boosted yet.
struct AutoBoostRow: View {
    enum Part { case toggle, slots }
    var part: Part
    @EnvironmentObject var model: AppModel
    private let slots = [0, 2, 3, 4, 5, 6, 7]

    private func slotPicker(_ title: String, _ value: Binding<Int>) -> some View {
        HStack(spacing: Theme.s2) {
            Text(title).font(Theme.caption).foregroundStyle(Theme.dust)
            Picker(title + " slot", selection: value) {
                ForEach(slots, id: \.self) { Text($0 == 0 ? "None" : "Slot \($0)").tag($0) }
            }.labelsHidden().frame(width: 84).disabled(model.running)
        }
    }

    private static let help = "When the macro arrives at a field that is not boosted yet, it rolls Field Dice and uses Glitter from your hotbar on that field until its boost shows."

    /// The checkbox alone. The long explanation is its tooltip and its VoiceOver hint.
    private var toggle: some View {
        Toggle("Boost my field (dice, glitter)", isOn: $model.profile.autoBoost.enabled).toggleStyle(.checkbox).font(Theme.body)
            .disabled(model.running)
            .help(Self.help).accessibilityHint(Self.help)
    }

    /// The two hotbar slots, shown only while boosting is on.
    private var slotPickers: some View {
        HStack(spacing: Theme.s4) {
            slotPicker("Dice", $model.profile.autoBoost.diceSlot)
            slotPicker("Glitter", $model.profile.autoBoost.glitterSlot)
        }
    }

    var body: some View {
        switch part {
        case .toggle: toggle
        case .slots: slotPickers
        }
    }
}
