import SwiftUI
import HiveMacCore

/// Add: every field is one click in a grid (no pop-out menu), the extra steps are below it.
struct AddButton: View {
    @EnvironmentObject var model: AppModel
    @State private var open = false

    /// Fields by flower colour, the same groups the field boosters use (Red HQ, Blue HQ, Mountain Top for white).
    private static let groups: [(title: String, color: Color, fields: [String])] = [
        ("White", Theme.flowerWhite, ["sunflower", "dandelion", "clover", "spider", "pineapple", "cactus", "pumpkin", "coconut", "mountain top"]),
        ("Red", Theme.flowerRed, ["mushroom", "strawberry", "rose", "pepper"]),
        ("Blue", Theme.flowerBlue, ["blue flower", "bamboo", "pine tree", "stump"]),
    ]

    private let columns = Array(repeating: GridItem(.fixed(104), spacing: Theme.s2), count: 3)

    var body: some View {
        Button("Add") { open.toggle() }
            .buttonStyle(QuietButtonStyle())
            .popover(isPresented: $open, arrowEdge: .top) {
                VStack(alignment: .leading, spacing: Theme.s3) {
                    HStack(alignment: .top, spacing: Theme.s4) {
                        ForEach(Self.groups, id: \.title) { g in
                            VStack(alignment: .leading, spacing: Theme.s2) {
                                HStack(spacing: Theme.s2) {
                                    Circle().fill(g.color).frame(width: 9, height: 9)
                                    Text(g.title).font(Theme.caption).foregroundStyle(Theme.resin)
                                }
                                ForEach(g.fields, id: \.self) { name in
                                    Button(name.capitalized) {
                                        var f = FieldConfig(name: name)
                                        model.applyFieldDefaults(to: &f)
                                        model.profile.fields.append(f)
                                    }
                                    .buttonStyle(QuietButtonStyle(tint: g.color))
                                    .frame(width: 112)
                                }
                            }
                        }
                    }
                    Divider().overlay(Theme.grain)
                    HStack(spacing: Theme.s2) {
                        step("Bug run", "bug_run"); step("Clock and dispensers", "pickups")
                        step("Memory match", "memory"); step("Planters", "planters")
                    }
                }
                .padding(Theme.s4).background(Theme.shed)
            }
    }

    private func step(_ title: String, _ kind: String) -> some View {
        Button(title) { model.profile.extras.append(ExtraStep(kind: kind)); open = false }.buttonStyle(QuietButtonStyle())
    }
}
