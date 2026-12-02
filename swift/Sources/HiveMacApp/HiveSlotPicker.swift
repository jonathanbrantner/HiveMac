import SwiftUI
import HiveMacCore

/// Which of the six hive spots in the Bee Swarm lobby is yours. The walk to and from every field
/// starts at this slot, so a wrong choice sends the character the wrong way.
struct HiveSlotPicker: View {
    @EnvironmentObject var model: AppModel

    private var slot: Int { _ = model.settingsVersion; return model.store.int("game.hive_slot", 1) }

    var body: some View {
        HStack(spacing: Theme.s2) {
            Text("Hive").font(Theme.caption).foregroundStyle(Theme.resin)
            HStack(spacing: 2) {
                ForEach(1...6, id: \.self) { n in
                    Button { model.set("game.hive_slot", n) } label: {
                        Text("\(n)")
                            .font(Theme.bodyStrong).monospacedDigit()
                            .frame(width: 26, height: 24)
                            .foregroundStyle(slot == n ? Theme.onHoney : Theme.wax)
                            .background(RoundedRectangle(cornerRadius: 6).fill(slot == n ? Theme.honey : Color.clear))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Hive slot \(n)")
                    .accessibilityAddTraits(slot == n ? .isSelected : [])
                }
            }
            .padding(2)
            .background(RoundedRectangle(cornerRadius: Theme.controlRadius).fill(Theme.plank))
            .overlay(RoundedRectangle(cornerRadius: Theme.controlRadius).stroke(Theme.edge, lineWidth: 1))
            .disabled(model.running)
            .opacity(model.running ? 0.5 : 1)
        }
        .help("Your hive in the lobby. Slot 1 is the hive on the right, next to the ramp. The numbers go up toward the left.")
    }
}
