import AppKit

private enum CaptureError: Error { case message(String) }

private func bitmap(size: NSSize, draw: () -> Void) -> NSBitmapImageRep {
    let result = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(ceil(size.width * 2)),
        pixelsHigh: Int(ceil(size.height * 2)), bitsPerSample: 8, samplesPerPixel: 4,
        hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    result.size = size
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: result)
    NSGraphicsContext.current?.imageInterpolation = .high
    NSColor.clear.setFill()
    NSRect(origin: .zero, size: size).fill(using: .copy)
    draw()
    NSGraphicsContext.restoreGraphicsState()
    return result
}

private func image(from bitmap: NSBitmapImageRep) -> NSImage {
    let image = NSImage(size: bitmap.size)
    image.addRepresentation(bitmap)
    return image
}

private func capture(_ view: NSView) -> NSImage {
    view.layoutSubtreeIfNeeded()
    view.displayIfNeeded()
    let rep = bitmap(size: view.bounds.size) {}
    view.cacheDisplay(in: view.bounds, to: rep)
    return image(from: rep)
}

private func capture(_ window: NSWindow) -> NSImage {
    let wasVisible = window.isVisible
    if !wasVisible {
        window.setFrameOrigin(NSPoint(x: -10000, y: -10000))
        window.orderFrontRegardless()
    }
    defer { if !wasVisible { window.orderOut(nil) } }
    window.contentView?.layoutSubtreeIfNeeded()
    // AppKit initializes the tab bezel asynchronously on its first layout pass.
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.1))
    return capture(window.contentView!.superview!)
}

private func write(_ image: NSImage, to url: URL) throws {
    let rep = bitmap(size: image.size) { image.draw(at: .zero, from: .zero, operation: .sourceOver, fraction: 1) }
    guard let data = rep.representation(using: .png, properties: [:]) else {
        throw CaptureError.message("Could not encode \(url.lastPathComponent)")
    }
    try data.write(to: url)
    print(url.path)
}

private func compose(_ images: [NSImage], labels: [String]) -> NSImage {
    let gap: CGFloat = 24, padding: CGFloat = 32, caption: CGFloat = 30
    let size = NSSize(width: images.reduce(0) { $0 + $1.size.width } + gap * CGFloat(images.count - 1) + padding * 2,
                      height: images.map { $0.size.height }.max()! + padding * 2 + caption)
    let rep = bitmap(size: size) {
        NSColor(calibratedWhite: 0.95, alpha: 1).setFill()
        NSRect(origin: .zero, size: size).fill()
        var x = padding
        for (image, label) in zip(images, labels) {
            (label as NSString).draw(at: NSPoint(x: x, y: size.height - padding - 17), withAttributes: [
                .font: NSFont.systemFont(ofSize: 14, weight: .semibold), .foregroundColor: NSColor.labelColor])
            image.draw(at: NSPoint(x: x, y: size.height - padding - caption - image.size.height),
                       from: .zero, operation: .sourceOver, fraction: 1)
            x += image.size.width + gap
        }
    }
    return image(from: rep)
}

private func scenario(panel: NSImage, preview: NSView, selection: GridSelection) -> NSImage {
    let size = NSSize(width: 1600, height: 900)
    let desktop = NSRect(x: 40, y: 50, width: 900, height: 760)
    let unit = selection.unitRect
    let selected = NSRect(x: 0, y: 0, width: desktop.width * unit.width, height: desktop.height * unit.height)
    preview.frame = selected
    let overlay = capture(preview)
    let rep = bitmap(size: size) {
        NSColor(calibratedRed: 0.91, green: 0.94, blue: 0.98, alpha: 1).setFill()
        NSRect(origin: .zero, size: size).fill()
        ("Select cells. Preview the space." as NSString).draw(at: NSPoint(x: 40, y: 846), withAttributes: [
            .font: NSFont.systemFont(ofSize: 28, weight: .semibold), .foregroundColor: NSColor.labelColor])
        NSColor.white.setFill()
        NSBezierPath(roundedRect: desktop, xRadius: 14, yRadius: 14).fill()
        ("Example display" as NSString).draw(at: NSPoint(x: 700, y: 775), withAttributes: [
            .font: NSFont.systemFont(ofSize: 14), .foregroundColor: NSColor.secondaryLabelColor])
        overlay.draw(at: NSPoint(x: desktop.minX + desktop.width * unit.minX,
                                 y: desktop.minY + desktop.height * (1 - unit.maxY)),
                     from: .zero, operation: .sourceOver, fraction: 1)
        panel.draw(at: NSPoint(x: 1000, y: desktop.maxY - panel.size.height),
                   from: .zero, operation: .sourceOver, fraction: 1)
        ("Drag across cells, then release to arrange the window." as NSString).draw(at: NSPoint(x: 40, y: 20),
            withAttributes: [.font: NSFont.systemFont(ofSize: 15), .foregroundColor: NSColor.secondaryLabelColor])
    }
    return image(from: rep)
}

func runScreenshots() {
    do {
        guard CommandLine.arguments.count == 2 else { throw CaptureError.message("Expected output directory") }
        let output = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        let raw = output.appendingPathComponent("raw", isDirectory: true)
        try FileManager.default.createDirectory(at: raw, withIntermediateDirectories: true)
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        app.appearance = NSAppearance(named: .aqua)
        let settings = Settings(), manager = WindowManager()
        let panel = ConfigurationPanel(manager: manager, settings: settings)
        let preferences = PreferencesController(settings: settings, manager: manager)
        let panelNames = ["quick", "3x3", "4x4"]
        var panels: [NSImage] = []
        for mode in 0..<3 {
            let image = capture(panel.screenshotWindow(mode: mode))
            try write(image, to: raw.appendingPathComponent("panel-\(panelNames[mode]).png"))
            panels.append(image)
        }
        let pageNames = ["layout", "shortcuts", "system"]
        var pages: [NSImage] = []
        // Prime AppKit's lazily created tab layers before exporting any page.
        for page in 0..<3 { _ = capture(preferences.screenshotWindow(page: page)) }
        for page in 0..<3 {
            let image = capture(preferences.screenshotWindow(page: page))
            try write(image, to: raw.appendingPathComponent("settings-\(pageNames[page]).png"))
            pages.append(image)
        }
        try write(compose(panels, labels: ["Quick layouts", "3 × 3", "4 × 4"]), to: output.appendingPathComponent("panel.png"))
        try write(compose(pages, labels: ["Layout", "Shortcuts", "System"]), to: output.appendingPathComponent("settings.png"))
        let selection = GridSelection(divisions: 4, startRow: 0, startColumn: 0, endRow: 2, endColumn: 1)!
        let selectedPanel = capture(panel.screenshotWindow(mode: 2, selection: selection))
        try write(scenario(panel: selectedPanel, preview: panel.screenshotPreviewView, selection: selection),
                  to: output.appendingPathComponent("grid-preview.png"))
        // Native menus own their layout. Capture their AppKit window while tracking,
        // then cancel directly; no synthetic global mouse or keyboard events.
        let delegate = AppDelegate()
        let menu = delegate.screenshotMenu()
        let previous = Set(app.windows.map { $0.windowNumber })
        var menuImage: NSImage?
        let timer = Timer(timeInterval: 0.3, repeats: false) { _ in
            if let window = app.windows.first(where: { !previous.contains($0.windowNumber) && $0.isVisible }) {
                menuImage = capture(window)
            }
            menu.cancelTracking()
        }
        RunLoop.main.add(timer, forMode: .common)
        menu.popUp(positioning: nil, at: NSPoint(x: 80, y: 800), in: nil)
        guard let image = menuImage else { throw CaptureError.message("Native menu window was unavailable; run in a logged-in macOS GUI session") }
        try write(image, to: raw.appendingPathComponent("menu.png"))
        try write(compose([image], labels: ["TileRudder menu"]), to: output.appendingPathComponent("menu.png"))
    } catch {
        fputs("Screenshot error: \(error)\n", stderr)
        exit(1)
    }
}
