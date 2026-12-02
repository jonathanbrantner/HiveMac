import SwiftUI
import HiveMacCore

struct FieldsView: View {
    @EnvironmentObject var model: AppModel
    @State private var renaming = false
    @State private var confirmDelete = false
    @State private var nameDraft = ""
    @StateObject private var reorder = Reorder()
    @State private var showBoosts = ProcessInfo.processInfo.environment["HIVEMAC_OPEN"] != nil

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: Theme.s2) {
                RunPicker().disabled(model.running)
                Menu {
                    Button("New run") { model.addRun(named: nextName(), copying: nil); begin() }
                    Button("Duplicate this run") { model.addRun(named: model.profile.name + " copy", copying: model.profile); begin() }
                    Button("Rename") { begin() }
                    Divider()
                    Button("Delete this run") { confirmDelete = true }.disabled(!model.canDeleteRun)
                } label: { Image(systemName: "ellipsis") }
                .menuStyle(.button).menuIndicator(.hidden).buttonStyle(IconButtonStyle()).fixedSize().disabled(model.running)
                .help("Manage runs: new, duplicate, rename, delete").accessibilityLabel("Manage runs")
                Spacer(minLength: Theme.s3)
                HiveSlotPicker()
                if !model.profile.isSpecialMode {
                    Button { model.collapseTick += 1 } label: { Image(systemName: "rectangle.compress.vertical") }
                        .buttonStyle(IconButtonStyle()).help("Fold every step shut").accessibilityLabel("Fold every step shut")
                }
                AllFieldsButton().disabled(model.running)
            }
            .padding(.horizontal, Theme.s6).padding(.top, Theme.s4)
            .confirmationDialog("Delete \"\(model.profile.name)\"?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete this run", role: .destructive) { model.deleteRun() }
                Button("Keep", role: .cancel) {}
            } message: { Text("Its fields and settings are removed. This cannot be undone.") }
            .alert("Name this run", isPresented: $renaming) {
                TextField("Name", text: $nameDraft)
                Button("Save") { model.renameRun(nameDraft) }
                Button("Cancel", role: .cancel) {}
            }

            Fold(title: "Run mode" + boostSummary, isOpen: $showBoosts) { ModeRow().padding(.leading, 14) }
                .padding(.horizontal, Theme.s6).padding(.top, Theme.s2)

            if model.profile.isSpecialMode {
                Text("When there is nothing else to do").font(Theme.caption).foregroundStyle(Theme.dust)
                    .padding(.horizontal, Theme.s6).padding(.top, Theme.s4)
            }
            HStack(spacing: Theme.s2) {
                Color.clear.frame(width: 24, height: 1)
                Text("Field").frame(width: 100, alignment: .leading)
                Text("Minutes").frame(width: 56, alignment: .leading).help("The most time to spend here")
                Text("Stop at %").frame(width: 56, alignment: .leading).help("Leave the field when the backpack is this full")
                Text("Pattern").frame(width: 140, alignment: .leading)
            }
            .font(Theme.caption).foregroundStyle(Theme.dust)
            .padding(.horizontal, Theme.s6).padding(.top, Theme.s4).padding(.bottom, Theme.s1)

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if model.profile.orderKeys.isEmpty && !model.profile.isSpecialMode {
                        VStack(spacing: Theme.s2) {
                            Text("No fields in this run").font(Theme.serif(17)).foregroundStyle(Theme.wax)
                            Text("Press Add to pick the first field to gather.").font(Theme.caption).foregroundStyle(Theme.dust)
                        }.frame(maxWidth: .infinity).padding(.vertical, Theme.s6 * 2)
                    }
                    ForEach(model.profile.isSpecialMode ? Array(model.profile.orderKeys.filter { $0.hasPrefix("f:") }.prefix(1)) : model.profile.orderKeys, id: \.self) { key in
                        VStack(spacing: 0) {
                            rowView(key)
                            Divider().overlay(Theme.grain.opacity(0.6))
                        }
                        .background(GeometryReader { g in
                            Color.clear.preference(key: RowFrames.self, value: [key: g.frame(in: .named("rows"))])
                        })
                        .background(reorder.dragging == key ? Theme.plank.opacity(0.9) : Color.clear)
                        .offset(y: reorder.offset(for: key))
                        .contextMenu {
                            Button("Move up") { reorder.step(key, by: -1) }
                            Button("Move down") { reorder.step(key, by: 1) }
                        }
                        .zIndex(reorder.dragging == key ? 1 : 0)
                        .shadow(color: .black.opacity(reorder.dragging == key ? 0.35 : 0), radius: 8, y: 2)
                    }
                }
                .padding(.horizontal, Theme.s6)
                .coordinateSpace(name: "rows")
                .onPreferenceChange(RowFrames.self) { reorder.frames = $0 }
            }
            .environmentObject(reorder)

            Divider().overlay(Theme.grain)
            HStack(spacing: Theme.s4) {
                if !model.profile.isSpecialMode { AddButton() }
                Spacer()
                Text("Round").font(Theme.caption).foregroundStyle(Theme.dust)
                Text(roundMinutes).font(Theme.caption).foregroundStyle(Theme.resin).lineLimit(2).multilineTextAlignment(.trailing)
            }
            .padding(.horizontal, Theme.s6).padding(.vertical, Theme.s3)
        }
        .onChange(of: model.profile) { _, _ in model.saveProfile() }
        .onAppear { reorder.move = { k, t in model.profile.move(k, before: t) }; reorder.keys = { model.profile.orderKeys } }
    }
}

extension FieldsView {
    @ViewBuilder func rowView(_ key: String) -> some View {
        if key.hasPrefix("f:"), let i = model.profile.fields.firstIndex(where: { "f:" + $0.id.uuidString == key }) {
            FieldRow(field: $model.profile.fields[i], key: key, taken: model.profile.fields.map(\.name)) { model.profile.fields.remove(at: i) }
        } else if let i = model.profile.extras.firstIndex(where: { "e:" + $0.id.uuidString == key }) {
            ExtraRow(step: $model.profile.extras[i], key: key) { model.profile.extras.remove(at: i) }

        }
    }
    var roundMinutes: String {
        func text(_ m: Double) -> String { m >= 120 ? String(format: "%.1f h", m / 60) : "\(Int(m.rounded())) min" }
        let fields = model.profile.fields.filter(\.enabled).reduce(0) { $0 + $1.minutes }
        let steps = model.profile.extras.filter(\.enabled)
        let extra = steps.reduce(0) { $0 + $1.estimatedMinutes }
        if steps.isEmpty { return text(fields) }
        return "about \(text(fields + extra)): \(text(fields)) in fields, up to \(text(extra)) in \(steps.count) step\(steps.count == 1 ? "" : "s")"
    }
    var boostSummary: String {
        switch model.profile.mode {
        case "booster": return ": booster mode"
        case "quests": return ": \(model.profile.questGiver)"
        default: return model.profile.autoBoost.enabled ? ": auto boost" : ""
        }
    }
    func begin() { nameDraft = model.profile.name; renaming = true }
    func nextName() -> String { "Run \(model.runs.count + 1)" }
}

