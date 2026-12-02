import SwiftUI

/// The one primary action: honey fill, dark text.
struct HoneyButtonStyle: ButtonStyle {
    var width: CGFloat? = nil
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.bodyStrong)
            .foregroundStyle(enabled ? Theme.onHoney : Theme.dust)
            .padding(.horizontal, Theme.s4)
            .frame(width: width, height: 32)
            .background(RoundedRectangle(cornerRadius: Theme.controlRadius).fill(enabled ? Theme.honey.opacity(configuration.isPressed ? 0.8 : 1) : Theme.plank))
    }
}

/// Everything else: a raised plank with a hairline.
struct QuietButtonStyle: ButtonStyle {
    var tint: Color = Theme.wax
    var width: CGFloat? = nil
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.bodyStrong)
            .foregroundStyle(tint)
            .padding(.horizontal, Theme.s3)
            .frame(width: width, height: 32)
            .background(RoundedRectangle(cornerRadius: Theme.controlRadius).fill(Theme.plank.opacity(configuration.isPressed ? 0.7 : 1)))
            .overlay(RoundedRectangle(cornerRadius: Theme.controlRadius).stroke(Theme.edge, lineWidth: 1))
            .opacity(enabled ? 1 : 0.4)
    }
}

/// A small square icon button for toolbars: a raised plank, 28 pt, same outline as the other controls.
struct IconButtonStyle: ButtonStyle {
    var tint: Color = Theme.wax
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(tint)
            .frame(width: 28, height: 28)
            .background(RoundedRectangle(cornerRadius: Theme.controlRadius).fill(Theme.plank.opacity(configuration.isPressed ? 0.7 : 1)))
            .overlay(RoundedRectangle(cornerRadius: Theme.controlRadius).stroke(Theme.edge, lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: Theme.controlRadius))
            .opacity(enabled ? 1 : 0.4)
    }
}

/// A key as it is drawn on the keyboard, for the stop key.
/// A label and its control on one aligned row.
struct SettingRow<Content: View>: View {
    var label: String
    var hint: String? = nil
    @ViewBuilder var content: Content
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.s4) {
            VStack(alignment: .leading, spacing: Theme.s1) {
                Text(label).font(Theme.body).foregroundStyle(Theme.wax)
                if let hint { Text(hint).font(Theme.caption).foregroundStyle(Theme.dust).fixedSize(horizontal: false, vertical: true) }
            }
            .frame(width: 140, alignment: .leading)
            content
            Spacer(minLength: 0)
        }
        .frame(minHeight: Theme.rowHeight)
    }
}

struct SectionTitle: View {
    var text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text).font(Theme.serif(15)).foregroundStyle(Theme.wax).padding(.top, Theme.s4 + Theme.s1).padding(.bottom, Theme.s1)
            .accessibilityAddTraits(.isHeader)
    }
}

extension View {
    /// Text field styled like the rest of the controls.
    func fieldStyle(width: CGFloat, label: String = "") -> some View {
        self.textFieldStyle(.plain)
            .accessibilityLabel(label)
            .font(Theme.figure)
            .foregroundStyle(Theme.wax)
            .multilineTextAlignment(.trailing)
            .padding(.horizontal, Theme.s2)
            .frame(width: width, height: 28)
            .background(RoundedRectangle(cornerRadius: Theme.controlRadius).fill(Theme.plank))
            .overlay(RoundedRectangle(cornerRadius: Theme.controlRadius).stroke(Theme.edge, lineWidth: 1))
    }
}

/// A compact drop-down in the app's own look (the system Picker draws a blue stepper).
struct Choice<T: Hashable>: View {
    var options: [(value: T, label: String)]
    @Binding var selection: T
    var width: CGFloat = 110
    @Environment(\.isEnabled) private var enabled

    var body: some View {
        Menu {
            ForEach(options.indices, id: \.self) { i in
                Button(options[i].label) { selection = options[i].value }
            }
        } label: {
            HStack(spacing: Theme.s1) {
                Text(options.first { $0.value == selection }?.label ?? "").font(Theme.body).foregroundStyle(Theme.wax).lineLimit(1)
                Spacer(minLength: 0)
                Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold)).foregroundStyle(Theme.dust)
            }
            .padding(.horizontal, Theme.s2)
            .frame(width: width, height: 28)
            .background(RoundedRectangle(cornerRadius: Theme.controlRadius).fill(Theme.plank))
            .overlay(RoundedRectangle(cornerRadius: Theme.controlRadius).stroke(Theme.edge, lineWidth: 1))
            .opacity(enabled ? 1 : 0.5)
        }
        .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
    }
}


/// One "label, control" cell. All cells are the same width so a Flow of them lines up in columns.
struct SettingCell<Content: View>: View {
    var label: String
    var hint: String? = nil
    @ViewBuilder var content: Content
    static var width: CGFloat { 248 }
    var body: some View {
        HStack(spacing: Theme.s2) {
            Text(label).font(Theme.body).foregroundStyle(Theme.wax).lineLimit(1)
                .frame(width: 116, alignment: .leading)
            content
            Spacer(minLength: 0)
        }
        .frame(width: Self.width, height: 32, alignment: .leading)
        .help(hint ?? "")
    }
}

/// Lays children left to right and wraps to the next line when the width runs out, so settings reflow with the window.
struct Flow: Layout {
    var spacing: CGFloat = Theme.s4
    var lineSpacing: CGFloat = 0
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(proposal.width ?? 10_000, subviews).size
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (i, f) in arrange(bounds.width, subviews).frames.enumerated() {
            subviews[i].place(at: CGPoint(x: bounds.minX + f.minX, y: bounds.minY + f.minY), proposal: ProposedViewSize(f.size))
        }
    }
    private func arrange(_ width: CGFloat, _ subviews: Subviews) -> (frames: [CGRect], size: CGSize) {
        var frames: [CGRect] = [], x: CGFloat = 0, y: CGFloat = 0, lineH: CGFloat = 0, maxX: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x > 0 && x + s.width > width { x = 0; y += lineH + lineSpacing; lineH = 0 }
            frames.append(CGRect(origin: CGPoint(x: x, y: y), size: s))
            x += s.width + spacing; lineH = max(lineH, s.height); maxX = max(maxX, x - spacing)
        }
        return (frames, CGSize(width: maxX, height: y + lineH))
    }
}

/// The panes of the Settings tab.
enum SettingsPane: String, CaseIterable, Identifiable {
    case run = "Run", hotbar = "Hotbar", calibrate = "Calibrate", app = "App", danger = "Danger"
    var id: String { rawValue }
}

/// A compact row of panes. The chosen one is a raised plank with a hairline; Danger is red and keeps a word with its colour.
struct PaneBar: View {
    @Binding var pane: SettingsPane
    var body: some View {
        HStack(spacing: Theme.s1) {
            ForEach(SettingsPane.allCases) { p in
                let on = pane == p
                Button { pane = p } label: {
                    HStack(spacing: Theme.s1) {
                        if p == .danger { Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 10)) }
                        Text(p.rawValue).font(on ? Theme.bodyStrong : Theme.body)
                    }
                    .foregroundStyle(p == .danger ? Theme.ember : (on ? Theme.wax : Theme.resin))
                    .padding(.horizontal, Theme.s3).frame(height: 28)
                    .background(RoundedRectangle(cornerRadius: Theme.controlRadius).fill(on ? Theme.plank : Color.clear))
                    .overlay(RoundedRectangle(cornerRadius: Theme.controlRadius).stroke(on ? Theme.edge : Color.clear, lineWidth: 1))
                    .contentShape(RoundedRectangle(cornerRadius: Theme.controlRadius))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }
}


/// A small on/off switch for a row, with a 24 pt tall hit area and a name for VoiceOver.
struct FieldSwitch: View {
    @Binding var isOn: Bool
    var label = "Use this field"
    var body: some View {
        Button { isOn.toggle() } label: {
            ZStack(alignment: isOn ? .trailing : .leading) {
                Capsule().fill(isOn ? Theme.honey : Theme.plank)
                Capsule().strokeBorder(isOn ? Theme.honey : Theme.edge, lineWidth: 1)
                Circle().fill(isOn ? Theme.onHoney : Theme.resin).frame(width: 10, height: 10).padding(.horizontal, 3)
            }
            .frame(width: 28, height: 16)
            .frame(width: 32, height: 24).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label).accessibilityValue(isOn ? "on" : "off").accessibilityAddTraits(.isToggle)
        .help(isOn ? "In this run. Click to leave it out." : "Left out of this run. Click to use it.")
    }
}
