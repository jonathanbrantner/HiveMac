import SwiftUI
import HiveMacCore

struct FieldRow: View {
    @Binding var field: FieldConfig
    var key: String
    /// Names of all fields in this run, so the same field is not picked twice.
    @EnvironmentObject var model: AppModel
    var taken: [String] = []
    var remove: () -> Void
    @State private var open = ProcessInfo.processInfo.environment["HIVEMAC_OPEN"] != nil

    private static let locations = ["center", "upper left", "upper", "upper right", "left", "right", "lower left", "lower", "lower right"]

    var body: some View {
        content.onChange(of: model.collapseTick) { _ in open = false }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: Theme.s2) {
                DragHandle(key: key)
                if model.profile.isSpecialMode {
                    // One idle field and no Add button: the name is a menu to pick which field it is.
                    Choice(options: FieldDefaults.order.map { ($0, $0.capitalized) }, selection: fieldName, width: 130)
                        .disabled(model.running)
                } else {
                    Button { open.toggle() } label: {
                        HStack(spacing: Theme.s1) {
                            Image(systemName: open ? "chevron.down" : "chevron.right").font(.system(size: 9, weight: .bold)).frame(width: 10)
                            Text(field.name.capitalized).font(Theme.body)
                                .foregroundStyle(field.enabled ? Theme.wax : Theme.dust)
                        }
                        .frame(width: 100, alignment: .leading)
                    }
                    .buttonStyle(.plain).help("Show every option for this field")
                }
                FieldSwitch(isOn: $field.enabled)
                TextField("", value: $field.minutes, format: .number).fieldStyle(width: 56, label: "Minutes")
                TextField("", value: $field.backpackPercent, format: .number).fieldStyle(width: 56, label: "Backpack percent")
                Choice(options: Patterns.names.map { ($0, Self.pretty($0)) }, selection: $field.pattern, width: 140)
                Spacer(minLength: 0)
                if !field.enabled { Text("Off").font(Theme.caption).foregroundStyle(Theme.dust) }
                Button(action: remove) { Image(systemName: "minus.circle").frame(width: 24, height: 24).contentShape(Rectangle()) }
                    .accessibilityLabel("Remove this field")
                    .buttonStyle(.plain).foregroundStyle(Theme.ember).help("Remove this field")
            }
            .frame(height: Theme.rowHeight + 4)

            if open { more.padding(.leading, 34).padding(.bottom, Theme.s3) }
        }
        .background(RoundedRectangle(cornerRadius: Theme.controlRadius).fill(Theme.plank.opacity(open ? 0.45 : 0)).padding(.horizontal, -Theme.s2))
    }

    /// Picking another field keeps this row's minutes and stop percent and takes that field's own pattern defaults.
    private var fieldName: Binding<String> {
        Binding(get: { field.name },
                set: { new in
                    guard new != field.name else { return }
                    var f = FieldConfig(name: new)
                    f.id = field.id; f.minutes = field.minutes; f.backpackPercent = field.backpackPercent
                    f.enabled = field.enabled; f.returnMethod = field.returnMethod; f.travel = field.travel
                    field = f
                })
    }

    private static func pretty(_ s: String) -> String { s.replacingOccurrences(of: "_", with: " ").capitalized }

    /// Changing the size scales the sprinkler distance with it, so the sprinkler stays in the same
    /// place relative to the pattern.
    private var sizeBinding: Binding<String> {
        Binding(get: { field.size }, set: { new in
            let ratio = Patterns.sizeFactor(new) / Patterns.sizeFactor(field.size)
            field.sprinklerDistance = max(1, Int((Double(field.sprinklerDistance) * ratio).rounded()))
            field.size = new
        })
    }

    @State private var showMore = false

    /// One setting: a name and the control. No explanations; the names say it. Cells share one width so a Flow lines up in columns.
    private func setting<Control: View>(_ name: String, wide: Bool = false, @ViewBuilder _ control: () -> Control) -> some View {
        HStack(alignment: .center, spacing: Theme.s2) {
            Text(name).font(Theme.body).foregroundStyle(Theme.resin).lineLimit(1).frame(width: wide ? 150 : 90, alignment: .leading)
            control()
            Spacer(minLength: 0)
        }
        .frame(width: wide ? 300 : 230, height: 28, alignment: .leading)
    }

    /// The expanded row: the common choices on one wrapping line, the rarely used ones behind More in a wrapping grid.
    private var more: some View {
        VStack(alignment: .leading, spacing: Theme.s1) {
            Flow(spacing: Theme.s4, lineSpacing: Theme.s1) {
                setting("Pattern size") {
                    Choice(options: [("xs", "Tiny"), ("s", "Small"), ("m", "Medium"), ("l", "Large"), ("xl", "Huge")], selection: sizeBinding, width: 120)
                }
                spotPicker
                Button { withAnimation(.snappy(duration: 0.15)) { showMore.toggle() } } label: {
                    HStack(spacing: Theme.s1) {
                        Image(systemName: showMore ? "chevron.down" : "chevron.right").font(.system(size: 9, weight: .bold)).frame(width: 10)
                        Text("More").font(Theme.bodyStrong)
                    }.foregroundStyle(Theme.honeyText).frame(minHeight: 28).contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityValue(showMore ? "expanded" : "collapsed")
            }
            if showMore {
                Flow(spacing: Theme.s4, lineSpacing: Theme.s1) {
                    setting("Sprinkler distance", wide: true) { TextField("", value: $field.sprinklerDistance, format: .number).fieldStyle(width: 56, label: "Sprinkler distance") }
                    setting("Pattern repeats", wide: true) { TextField("", value: $field.width, format: .number).fieldStyle(width: 56, label: "Pattern repeats") }
                    setting("Shift lock", wide: true) { Toggle("", isOn: $field.shiftLock).toggleStyle(.checkbox).labelsHidden().accessibilityLabel("Shift lock") }
                    setting("Mirror forward and back", wide: true) { Toggle("", isOn: $field.invertFB).toggleStyle(.checkbox).labelsHidden().accessibilityLabel("Mirror forward and back") }
                    setting("Mirror left and right", wide: true) { Toggle("", isOn: $field.invertLR).toggleStyle(.checkbox).labelsHidden().accessibilityLabel("Mirror left and right") }
                    Button("Reset to Natro's values") {
                        var d = FieldConfig(name: field.name)
                        d.enabled = field.enabled; d.minutes = field.minutes; d.backpackPercent = field.backpackPercent
                        d.returnMethod = field.returnMethod; d.travel = field.travel
                        field = d
                    }
                    .buttonStyle(QuietButtonStyle())
                }
            }
        }
    }

    private static let spotGrid: [[String]] = [["upper left", "upper", "upper right"], ["left", "center", "right"], ["lower left", "lower", "lower right"]]

    /// Natro's pick for this field: the spot its route and camera turn were tuned for.
    private var bestSpot: String { FieldDefaults.table[field.name.lowercased()]?.sprinkler ?? "center" }

    /// A 3 by 3 picture of the field as it looks when you arrive. Tap where the sprinkler goes; the star marks the best
    /// spot for this field (Natro's own pick for its route).
    private var spotPicker: some View {
        HStack(alignment: .center, spacing: Theme.s2) {
            Text("Sprinkler spot").font(Theme.body).foregroundStyle(Theme.resin).lineLimit(1)
            VStack(spacing: 2) {
                ForEach(Self.spotGrid, id: \.self) { row in
                    HStack(spacing: 2) {
                        ForEach(row, id: \.self) { spot in
                            let chosen = field.sprinklerLocation == spot
                            Button { field.sprinklerLocation = spot } label: {
                                RoundedRectangle(cornerRadius: 4).fill(chosen ? Theme.honeyText : Theme.plank)
                                    .frame(width: 24, height: 24)
                                    .overlay {
                                        // Resizable so the drawn star, not the font's line box, is what gets centred.
                                        if spot == bestSpot {
                                            Image(systemName: "star.fill").resizable().scaledToFit().frame(width: 10, height: 10)
                                                .foregroundStyle(chosen ? Theme.shed : Theme.honeyText)
                                        }
                                    }
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain).accessibilityLabel("Sprinkler " + spot).help(spot.capitalized + (spot == bestSpot ? " (best for this field)" : ""))
                        }
                    }
                }
            }
            .padding(2).background(RoundedRectangle(cornerRadius: 6).stroke(Theme.edge))
            VStack(alignment: .leading, spacing: Theme.s1) {
                Text(field.sprinklerLocation.capitalized).font(Theme.body).foregroundStyle(Theme.wax)
                if field.sprinklerLocation != bestSpot {
                    Button("Use the best spot") {
                        field.sprinklerLocation = bestSpot
                        if let d = FieldDefaults.table[field.name.lowercased()] {
                            field.sprinklerDistance = max(1, Int((Double(d.distance) * Patterns.sizeFactor(field.size) / Patterns.sizeFactor(d.size)).rounded()))
                        }
                    }.buttonStyle(QuietButtonStyle())
                } else {
                    Text("Best for this field").font(Theme.caption).foregroundStyle(Theme.leaf)
                }
            }
        }
    }

    private func label(_ t: String) -> some View { Text(t).font(Theme.caption).foregroundStyle(Theme.dust) }
}
