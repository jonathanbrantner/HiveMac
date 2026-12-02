import SwiftUI
import HiveMacCore
import HiveMacPlatform

/// Calibrate: find the Roblox window and show what HiveMac reads from it right now.
struct CalibratePane: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            RobloxSection()
            SettingCell(label: "Roblox window") {
                Choice(options: [("windowed", "Windowed"), ("fullscreen", "Full screen")], selection: model.strBinding("game.window_mode", "windowed"), width: 112)
            }
            .padding(.top, Theme.s2)
        }
    }
}

/// Detect Roblox on one line; what it reads from the window in a second line and a fold for the bar picture.
struct RobloxSection: View {
    @EnvironmentObject var model: AppModel
    @State private var showBar = ProcessInfo.processInfo.environment["HIVEMAC_OPEN"] != nil

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionTitle("Roblox")
            HStack(spacing: Theme.s3) {
                HexDot(color: model.live.windowFound ? Theme.leaf : Theme.ember)
                Text(model.live.windowText).font(Theme.body).foregroundStyle(Theme.wax)
                Spacer(minLength: Theme.s2)
                Button("Detect Roblox") { model.detectRoblox() }.buttonStyle(QuietButtonStyle())
                    .help("Open Roblox, stand in your hive, then press Detect")
            }
            .frame(minHeight: Theme.rowHeight)
            if !model.live.windowFound {
                Text("Open Roblox, stand in your hive, press Detect.")
                    .font(Theme.caption).foregroundStyle(Theme.dust).fixedSize(horizontal: false, vertical: true)
            }
            if model.live.calibrated {
                Flow(spacing: Theme.s4, lineSpacing: Theme.s1) {
                    HStack(spacing: Theme.s2) {
                        Text("Backpack").font(Theme.body).foregroundStyle(Theme.resin)
                        Text(model.live.backpack.map { "\($0) percent" } ?? "not readable").font(Theme.figure).foregroundStyle(Theme.wax)
                    }.help("Should follow the bar")
                    HStack(spacing: Theme.s2) {
                        Text("At the hive").font(Theme.body).foregroundStyle(Theme.resin)
                        Text(model.live.hivePrompt.map { $0 ? "yes" : "no" } ?? "unknown").font(Theme.figure).foregroundStyle(Theme.wax)
                        if let t = model.live.hiveText, !t.isEmpty { Text("reads: \(t)").font(Theme.caption).foregroundStyle(Theme.dust).lineLimit(1) }
                    }
                }
                .padding(.vertical, Theme.s1)
                if let data = model.live.barPNG, let img = NSImage(data: data) {
                    Fold(title: "What it reads from the bar", tint: Theme.resin, isOpen: $showBar) {
                        VStack(alignment: .leading, spacing: Theme.s1) {
                            Text(model.live.barText.map { "It reads: \($0)" } ?? "It could not read numbers here, so it falls back to the fill colour. The whole Pollen bar should be in this picture.").font(Theme.caption).foregroundStyle(Theme.dust)
                            Image(nsImage: img).interpolation(.none).resizable().scaledToFit()
                                .accessibilityLabel("The Pollen bar as HiveMac sees it")
                                .frame(maxWidth: 360, maxHeight: 60, alignment: .leading)
                                .overlay(RoundedRectangle(cornerRadius: 2).stroke(Theme.grain, lineWidth: 1))
                        }
                    }
                }
            }
        }
        .onAppear { model.refreshLive() }
    }
}

/// Recording walks and picking pictures ship ready in HiveMac. Changing them can break reading the screen or walking.
struct DangerPane: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: Theme.s2) {
                Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 11))
                Text("Not recommended to change").font(Theme.serif(15))
            }
            .foregroundStyle(Theme.ember).padding(.top, Theme.s4 + Theme.s1)
            Text("Walks and pictures come with HiveMac and work for most people. Only change them if something does not work, and take a snapshot first.")
                .font(Theme.caption).foregroundStyle(Theme.dust).fixedSize(horizontal: false, vertical: true)
                .padding(.top, Theme.s1)
            RecordWalkSection()
            PicturesSection()
        }
    }
}

struct PermissionRow: View {
    var title: String
    var ok: Bool
    var why: String
    var pane: Permissions.Pane

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.s3) {
            HexDot(color: ok ? Theme.leaf : Theme.ember)
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: Theme.s2) {
                    Text(title).font(Theme.bodyStrong).foregroundStyle(Theme.wax)
                    if ok { Text("On").font(Theme.caption).foregroundStyle(Theme.dust) }
                }
                if !ok { Text(why).font(Theme.caption).foregroundStyle(Theme.resin).fixedSize(horizontal: false, vertical: true) }
            }
            Spacer()
            Button(ok ? "Open" : "Turn on") { if !ok { Permissions.request(pane) }; Permissions.openSettings(pane) }
                .buttonStyle(QuietButtonStyle()).help("Open this page in System Settings")
        }
        .frame(minHeight: Theme.rowHeight)
    }
}


struct RecordWalkSection: View {
    @EnvironmentObject var model: AppModel
    @State private var kind = "to_field"
    @State private var field = "sunflower"

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionTitle("Record a walk")
            Text("Only if Natro's walk is wrong for you. Your walk replaces it for that field.").font(Theme.caption).foregroundStyle(Theme.dust)
                .padding(.bottom, Theme.s2)
            Flow(spacing: Theme.s2, lineSpacing: Theme.s2) {
                Choice(options: [("to_field", "To the field"), ("to_hive", "Back to the hive")], selection: $kind, width: 140).disabled(model.recording)
                Choice(options: FieldDefaults.order.map { ($0, $0.capitalized) }, selection: $field, width: 140).disabled(model.recording)
                if model.recording {
                    Button("Stop") { model.toggleRecording(kind: kind, field: field) }.buttonStyle(QuietButtonStyle(tint: Theme.ember))
                } else {
                    Button("Record") { model.toggleRecording(kind: kind, field: field) }.buttonStyle(QuietButtonStyle())
                }
                Button("Remove mine") { model.removeUserWalk(kind: kind, field: field) }.buttonStyle(QuietButtonStyle()).disabled(model.recording)
            }
            if let m = model.calibMessage { Text(m).font(Theme.caption).foregroundStyle(Theme.resin).padding(.top, Theme.s2).fixedSize(horizontal: false, vertical: true) }
        }
    }
}

struct PicturesSection: View {
    @EnvironmentObject var model: AppModel
    @State private var sheet: PictureKind?

    /// "84 by 21" when the picture is saved, nil when it is not.
    private func size(_ k: PictureKind) -> String? {
        _ = model.settingsVersion
        if k == .backpack { return model.store.get("hud.backpack_bar") != nil ? "bar set" : nil }
        guard let img = ScreenCapture.loadPNG(model.dirs.templates.appendingPathComponent("\(k.rawValue).png"))
                ?? ScreenCapture.loadPNG(AppModel.builtInHud.appendingPathComponent("\(k.rawValue).png")) else { return nil }
        return "\(img.width) by \(img.height)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionTitle("Pictures")
            Text("Pictures HiveMac looks for on screen. Stand where the picture is visible, then pick it out.").font(Theme.caption).foregroundStyle(Theme.dust)
                .padding(.bottom, Theme.s2)
            ForEach(PictureKind.allCases) { k in
                HStack(spacing: Theme.s3) {
                    Text(k.title).font(Theme.body).foregroundStyle(Theme.wax).frame(width: 150, alignment: .leading).lineLimit(1)
                    if let s = size(k) {
                        HexDot(color: Theme.leaf); Text("Saved, \(s)").font(Theme.caption).foregroundStyle(Theme.leaf)
                    } else {
                        HexDot(color: Theme.dust); Text("Not set").font(Theme.caption).foregroundStyle(Theme.dust)
                    }
                    Spacer()
                    if k != .backpack, size(k) != nil {
                        Button("Remove") { model.removePicture(k.rawValue) }.buttonStyle(QuietButtonStyle(tint: Theme.ember))
                    }
                    Button(size(k) == nil ? "Pick" : "Pick again") { sheet = k }.buttonStyle(QuietButtonStyle())
                }
                .frame(minHeight: 32)
            }
            if let m = model.calibMessage {
                Text(m).font(Theme.caption).foregroundStyle(Theme.resin).padding(.top, Theme.s2)
            }
        }
        .sheet(item: $sheet) { PictureSheet(kind: $0) }
    }
}

enum PictureKind: String, CaseIterable, Identifiable {
    case backpack = "backpack_bar", hivePrompt = "hive_prompt", hivePromptStop = "hive_prompt_stop", hivePromptEmpty = "hive_prompt_empty", hiveView = "hive_view", cannonPrompt = "cannon_prompt", balloonBlessing = "balloon_blessing"
    var id: String { rawValue }
    var title: String {
        switch self { case .backpack: "Backpack bar"; case .hivePrompt: "Hive prompt"; case .hivePromptStop: "Hive prompt, honey on"; case .hivePromptEmpty: "Hive prompt, bag empty"; case .hiveView: "Hive view"; case .cannonPrompt: "Cannon prompt"; case .balloonBlessing: "Balloon blessing" }
    }
    var help: String {
        switch self {
        case .backpack: "Drag a box around the whole Pollen bar at the top (the grey bar with the numbers). HiveMac reads how far it is filled."
        case .hivePrompt: "Stand at your hive when it says Make Honey (honey making off), then drag a box around the whole prompt, the E square and the words."
        case .hivePromptEmpty: "Stand at your hive with an empty bag until it says To Make Honey, Collect Pollen From Flower Fields, then drag a box around that message."
        case .hivePromptStop: "Press E at your hive so it says Stop Making Honey, then drag a box around the whole prompt. Press E again afterwards to turn it back off. HiveMac never presses E while it says this."
        case .hiveView: "Face the hive from the ramp and drag a box around something that only shows there, like the hive's front."
        case .cannonPrompt: "Stand on the cannon button until its prompt shows, then drag a box around it."
        case .balloonBlessing: "Convert at your hive so the Balloon Blessing icon shows in the buff bar at the top left, then drag a box around just that icon."
        }
    }
}

/// Takes a picture of the Roblox window and lets you drag a box around the part to save.
struct PictureSheet: View {
    var kind: PictureKind
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var snapshot: RGBImage?
    @State private var image: NSImage?
    @State private var drag: (CGPoint, CGPoint)?

    private let shown: CGFloat = 560

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.s3) {
            Text(kind.title).font(Theme.serif(18, .semibold)).foregroundStyle(Theme.wax)
            Text(kind.help).font(Theme.caption).foregroundStyle(Theme.resin)
            if let image, let snapshot {
                let scale = shown / CGFloat(snapshot.width)
                Image(nsImage: image).resizable().frame(width: shown, height: CGFloat(snapshot.height) * scale)
                    .overlay {
                        if let d = drag {
                            Rectangle().stroke(Theme.honey, lineWidth: 2)
                                .frame(width: abs(d.1.x - d.0.x), height: abs(d.1.y - d.0.y))
                                .position(x: (d.0.x + d.1.x) / 2, y: (d.0.y + d.1.y) / 2)
                        }
                    }
                    .gesture(DragGesture(minimumDistance: 2).onChanged { v in drag = (v.startLocation, v.location) })
                    .clipped()
                HStack {
                    Button("Take a new picture") { take() }.buttonStyle(QuietButtonStyle())
                    Spacer()
                    Button("Cancel") { dismiss() }.buttonStyle(QuietButtonStyle())
                    Button("Save") {
                        guard let d = drag else { return }
                        let x = min(d.0.x, d.1.x) / scale, y = min(d.0.y, d.1.y) / scale
                        model.saveTemplate(key: kind.rawValue, from: snapshot, x: Int(x), y: Int(y),
                                           w: Int(abs(d.1.x - d.0.x) / scale), h: Int(abs(d.1.y - d.0.y) / scale))
                        dismiss()
                    }.buttonStyle(HoneyButtonStyle()).disabled(drag == nil)
                }
            } else {
                Text("Roblox was not found. Open it, then try again.").font(Theme.body).foregroundStyle(Theme.ember)
                HStack { Spacer(); Button("Close") { dismiss() }.buttonStyle(QuietButtonStyle()) }
            }
        }
        .padding(Theme.s6).frame(width: shown + 2 * Theme.s6).background(Theme.shed).tint(Theme.honey)
        .onAppear { take() }
    }

    private func take() {
        drag = nil
        guard let s = model.snapshotRoblox() else { snapshot = nil; image = nil; return }
        snapshot = s
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: s.width, pixelsHigh: s.height, bitsPerSample: 8, samplesPerPixel: 3,
                                   hasAlpha: false, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: s.width * 3, bitsPerPixel: 24)!
        s.pixels.withUnsafeBufferPointer { rep.bitmapData!.update(from: $0.baseAddress!, count: s.pixels.count) }
        let img = NSImage(size: NSSize(width: s.width, height: s.height)); img.addRepresentation(rep)
        image = img
    }
}
