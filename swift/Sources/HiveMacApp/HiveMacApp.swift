import SwiftUI
import AppKit

@main
struct HiveMacApp: App {
    @StateObject private var model = AppModel()
    @StateObject private var updates = UpdateChecker()

    init() {
        if ProcessInfo.processInfo.environment["HIVEMAC_APPEARANCE"] == "light" { NSApp?.appearance = NSAppearance(named: .aqua) }
    }

    var body: some Scene {
        WindowGroup("HiveMac") {
            MainView()
                .environmentObject(model)
                .environmentObject(updates)
                .task { if ProcessInfo.processInfo.environment["HIVEMAC_DEMO"] == nil { updates.checkOnLaunch() } }
                .frame(minWidth: 720, idealWidth: 740, minHeight: 700, idealHeight: 760)
                .background(WindowChrome())
        }
        .defaultSize(width: 740, height: 780)
        .windowResizability(.contentMinSize)
        .commands { CommandGroup(replacing: .newItem) {} }
    }
}

/// Lets the content run up under a transparent title bar, so the header is the top of the window.
struct WindowChrome: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let v = NSView()
        DispatchQueue.main.async {
            guard let w = v.window else { return }
            w.titlebarAppearsTransparent = true
            w.titleVisibility = .visible
            w.title = "HiveMac"
            w.styleMask.insert(.fullSizeContentView)
            w.isMovableByWindowBackground = true
            w.backgroundColor = Theme.shedNS
        }
        return v
    }
    func updateNSView(_ nsView: NSView, context: Context) {}
}
