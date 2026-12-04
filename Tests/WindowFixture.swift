import AppKit

// A disposable, data-free window for Accessibility integration checks. The app
// reports only its own geometry; it never inspects or changes other apps.
final class FixtureDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    var window: NSWindow!
    let output = ProcessInfo.processInfo.arguments.last!
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        window = NSWindow(contentRect: NSRect(x: 100, y: 150, width: 900, height: 600),
                          styleMask: [.titled, .closable, .resizable, .miniaturizable], backing: .buffered, defer: false)
        window.title = "TileRudder Test Window"
        window.delegate = self
        window.minSize = NSSize(width: 200, height: 150)
        let title = NSTextField(labelWithString: "TileRudder integration test\nThis window contains no user data.")
        title.alignment = .center
        title.font = .systemFont(ofSize: 24)
        title.translatesAutoresizingMaskIntoConstraints = false
        window.contentView!.addSubview(title)
        NSLayoutConstraint.activate([
            title.centerXAnchor.constraint(equalTo: window.contentView!.centerXAnchor),
            title.centerYAnchor.constraint(equalTo: window.contentView!.centerYAnchor)
        ])
        let main = NSMenu()
        let item = NSMenuItem()
        let menu = NSMenu()
        menu.addItem(withTitle: "Quit Test Window", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        item.submenu = menu
        main.addItem(item)
        NSApp.mainMenu = main
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        report()
    }
    func windowDidMove(_ notification: Notification) { report() }
    func windowDidResize(_ notification: Notification) { report() }
    func windowWillClose(_ notification: Notification) { NSApp.terminate(nil) }
    func report() {
        guard let window = window else { return }
        func rectangle(_ rect: CGRect) -> [String: CGFloat] {
            ["x": rect.minX, "y": rect.minY, "width": rect.width, "height": rect.height]
        }
        let data: [String: Any] = ["frame": rectangle(window.frame),
            "screens": NSScreen.screens.map { ["frame": rectangle($0.frame), "visible": rectangle($0.visibleFrame)] }]
        if let json = try? JSONSerialization.data(withJSONObject: data, options: [.prettyPrinted, .sortedKeys]) {
            try? json.write(to: URL(fileURLWithPath: output), options: .atomic)
        }
    }
}

let app = NSApplication.shared
let delegate = FixtureDelegate()
app.delegate = delegate
app.run()
