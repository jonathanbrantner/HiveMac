import SwiftUI
import AppKit

@main
struct HiveMacApp: App {
    @StateObject private var model = AppModel()
    @StateObject private var updates = Updater()

    init() {
        if ProcessInfo.processInfo.environment["HIVEMAC_APPEARANCE"] == "light" { NSApp?.appearance = NSAppearance(named: .aqua) }
    }

    var body: some Scene {
        WindowGroup("HiveMac") {
            MainView()
                .environmentObject(model)
                .environmentObject(updates)
                .task { if ProcessInfo.processInfo.environment["HIVEMAC_DEMO"] == nil { updates.start(isRunActive: { [model] in model.running }) } }
                .frame(minWidth: 560, idealWidth: 740, minHeight: 520, idealHeight: 760)
                .background(WindowChrome())
        }
        .defaultSize(width: 740, height: 760)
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
            WindowChrome.keepOnScreen(w)
            NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { _ in WindowChrome.keepOnScreen(w) }
        }
        return v
    }
    func updateNSView(_ nsView: NSView, context: Context) {}

    /// The window keeps the size and place it had (the system restores them). If that place is no longer on any screen
    /// (a display was unplugged), or the window is bigger than the screen it is on, pull it back into view.
    @MainActor static func keepOnScreen(_ w: NSWindow) {
        guard let area = (w.screen ?? NSScreen.main)?.visibleFrame else { return }
        let onSomeScreen = NSScreen.screens.contains { $0.visibleFrame.intersects(w.frame.insetBy(dx: 40, dy: 40)) }
        var f = w.frame
        f.size.width = min(f.width, area.width); f.size.height = min(f.height, area.height)
        if !onSomeScreen { f.origin = CGPoint(x: area.midX - f.width / 2, y: area.midY - f.height / 2) }
        else {
            f.origin.x = min(max(f.origin.x, area.minX), area.maxX - f.width)
            f.origin.y = min(max(f.origin.y, area.minY), area.maxY - f.height)
        }
        if f != w.frame { w.setFrame(f, display: true) }
    }
}
