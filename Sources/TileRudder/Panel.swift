import AppKit
#if SCREENSHOTS
import ApplicationServices
#endif

// Labels and diagrams inside a tile must let the parent button handle the click.
final class TileContent: NSStackView {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

final class FloatingPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    var cancel: (() -> Void)?
    override func cancelOperation(_ sender: Any?) { cancel?() }
}

final class LayoutButton: HoverButton {
    var actionKind: Action = .center
}

final class DiagramView: NSView {
    let action: Action
    init(action: Action) {
        self.action = action
        super.init(frame: NSRect(origin: .zero, size: InterfaceStyle.Panel.diagramSize))
        translatesAutoresizingMaskIntoConstraints = false
        widthAnchor.constraint(equalToConstant: InterfaceStyle.Panel.diagramSize.width).isActive = true
        heightAnchor.constraint(equalToConstant: InterfaceStyle.Panel.diagramSize.height).isActive = true
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    override func draw(_ dirtyRect: NSRect) {
        let screen = bounds.insetBy(dx: 2, dy: 2)
        NSColor.tertiaryLabelColor.setStroke()
        let outline = NSBezierPath(roundedRect: screen, xRadius: 4, yRadius: 4)
        outline.lineWidth = 1.5
        outline.stroke()
        let unit = action.unitRect ?? CGRect(x: 0.2, y: 0.2, width: 0.6, height: 0.6)
        let selected = CGRect(x: screen.minX + unit.minX * screen.width,
                              y: screen.minY + (1 - unit.maxY) * screen.height,
                              width: unit.width * screen.width, height: unit.height * screen.height).insetBy(dx: 2, dy: 2)
        NSColor.controlAccentColor.withAlphaComponent(0.8).setFill()
        NSBezierPath(roundedRect: selected, xRadius: 2, yRadius: 2).fill()
    }
}

final class ConfigurationPanel: NSObject, NSWindowDelegate, NSMenuDelegate {
    private let panel: FloatingPanel
    private let preview: NSPanel
    private let manager: WindowManager
    private let settings: Settings
    private var targetWindow: WindowTarget?
    private var monitor: Any?
    private weak var presetMenu: NSMenu?
    private var mode = 0
    private var gridPicker: GridPicker?
    private weak var selectionHint: NSTextField?
    var onSelect: ((Action, WindowTarget, CenterPreset) -> Void)?
    var onSelectGrid: ((GridSelection, WindowTarget) -> Void)?
    var onSettings: (() -> Void)?

    init(manager: WindowManager, settings: Settings) {
        self.manager = manager
        self.settings = settings
        panel = FloatingPanel(contentRect: NSRect(origin: .zero, size: InterfaceStyle.Panel.size),
                              styleMask: [.titled, .closable, .nonactivatingPanel], backing: .buffered, defer: false)
        preview = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        super.init()
        panel.title = "Arrange Window"
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        panel.delegate = self
        panel.cancel = { [weak self] in self?.hide() }
        preview.level = NSWindow.Level(rawValue: NSWindow.Level.floating.rawValue - 1)
        preview.isOpaque = false
        preview.backgroundColor = .clear
        preview.ignoresMouseEvents = true
        preview.hasShadow = false
        preview.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        let view = NSView()
        view.wantsLayer = true
        view.layer?.backgroundColor = NSColor.controlAccentColor.withAlphaComponent(0.18).cgColor
        view.layer?.borderColor = NSColor.controlAccentColor.cgColor
        view.layer?.borderWidth = 3
        view.layer?.cornerRadius = 12
        preview.contentView = view
    }

    var isVisible: Bool { panel.isVisible }

    func show(target: WindowTarget?) {
        targetWindow = target
        rebuild()
        let screen = NSScreen.screens.first { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) } ?? NSScreen.main
        let area = screen?.visibleFrame ?? CGRect(x: 0, y: 0, width: 900, height: 700)
        panel.setFrameOrigin(CGPoint(x: area.midX - panel.frame.width / 2, y: area.midY - panel.frame.height / 2))
        panel.makeKeyAndOrderFront(nil)
        if monitor == nil {
            monitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in self?.hide() }
        }
    }

    func hide() {
        gridPicker?.cancelSelection()
        preview.orderOut(nil)
        panel.orderOut(nil)
        targetWindow = nil
        if let monitor = monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }

    func windowWillClose(_ notification: Notification) { hide() }

    private func rebuild() {
        gridPicker?.cancelSelection()
        gridPicker = nil
        let root = NSStackView()
        root.orientation = .vertical
        root.spacing = InterfaceStyle.Panel.sectionGap
        root.edgeInsets = InterfaceStyle.Panel.insets
        let modes = NSSegmentedControl(labels: ["Quick layouts", "3 × 3", "4 × 4"], trackingMode: .selectOne,
                                       target: self, action: #selector(selectMode(_:)))
        modes.selectedSegment = mode
        modes.setAccessibilityLabel("Layout mode")
        root.addArrangedSubview(modes)
        let instruction = targetWindow != nil ? (mode == 0 ? "Hover to preview. Click to apply. Esc to cancel."
            : "Select a row or column, or drag across cells. Release to apply.")
            : "Enable Accessibility access and select another app window first."
        let hint = NSTextField(wrappingLabelWithString: instruction)
        hint.preferredMaxLayoutWidth = InterfaceStyle.Panel.hintWidth
        root.addArrangedSubview(hint)
        if mode == 0 {
            let rows: [[Action]] = [[.upperLeft, .up, .upperRight], [.left, .maximize, .right], [.lowerLeft, .down, .lowerRight]]
            for actions in rows {
                let row = NSStackView()
                row.spacing = InterfaceStyle.controlGap
                for action in actions { row.addArrangedSubview(tile(action)) }
                root.addArrangedSubview(row)
            }
        } else {
            let picker = GridPicker(divisions: mode == 1 ? 3 : 4, enabled: targetWindow != nil)
            picker.onPreview = { [weak self] selection in self?.showGridPreview(selection) }
            picker.onSelect = { [weak self] selection in
                guard let self = self, let target = self.targetWindow else { return }
                self.hide()
                self.onSelectGrid?(selection, target)
            }
            gridPicker = picker
            root.addArrangedSubview(picker)
        }
        let selectionLabel = NSTextField(labelWithString: "Esc to cancel")
        selectionLabel.font = InterfaceStyle.detailFont
        selectionHint = selectionLabel
        root.addArrangedSubview(selectionLabel)
        let centerRow = NSStackView()
        centerRow.spacing = InterfaceStyle.controlGap
        centerRow.addArrangedSubview(smallButton("Center: \(settings.center.name)", action: .center))
        let presets = NSPopUpButton()
        presets.addItem(withTitle: "Center presets…")
        presets.lastItem?.tag = -1
        for (index, preset) in settings.presets.enumerated() {
            presets.addItem(withTitle: preset.name)
            presets.lastItem?.tag = index
        }
        presets.target = self
        presets.action = #selector(selectPreset(_:))
        presetMenu = presets.menu
        presets.menu?.delegate = self
        presets.isEnabled = targetWindow != nil
        centerRow.addArrangedSubview(presets)
        root.addArrangedSubview(centerRow)
        let displayRow = NSStackView()
        displayRow.spacing = InterfaceStyle.controlGap
        displayRow.addArrangedSubview(smallButton("← Previous Display", action: .previousMonitor))
        displayRow.addArrangedSubview(smallButton("Next Display →", action: .nextMonitor))
        displayRow.addArrangedSubview(smallButton("Undo", action: .undo))
        root.addArrangedSubview(displayRow)
        let settingsButton = NSButton(title: "Settings…", target: self, action: #selector(openSettings))
        settingsButton.bezelStyle = .rounded
        root.addArrangedSubview(settingsButton)
        panel.contentView = root
        panel.setContentSize(InterfaceStyle.Panel.size)
    }

    @objc private func selectMode(_ sender: NSSegmentedControl) {
        mode = sender.selectedSegment
        preview.orderOut(nil)
        rebuild()
    }

    private func showGridPreview(_ selection: GridSelection?) {
        selectionHint?.stringValue = selection?.summary ?? "Esc to cancel"
        guard let selection = selection, let target = targetWindow else {
            displayPreview(nil)
            return
        }
        displayPreview(try? manager.destination(for: selection, target: target))
    }

    private func tile(_ action: Action) -> NSView {
        let button = LayoutButton(title: "", target: self, action: #selector(selectAction(_:)))
        button.actionKind = action
        button.isEnabled = targetWindow != nil
        button.bezelStyle = .regularSquare
        button.setAccessibilityLabel(action.title)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.widthAnchor.constraint(equalToConstant: InterfaceStyle.Panel.tileSize.width).isActive = true
        button.heightAnchor.constraint(equalToConstant: InterfaceStyle.Panel.tileSize.height).isActive = true
        let stack = TileContent(views: [DiagramView(action: action), NSTextField(labelWithString: action.title)])
        stack.orientation = .vertical
        stack.spacing = 4
        stack.translatesAutoresizingMaskIntoConstraints = false
        button.addSubview(stack)
        NSLayoutConstraint.activate([stack.centerXAnchor.constraint(equalTo: button.centerXAnchor),
                                     stack.centerYAnchor.constraint(equalTo: button.centerYAnchor)])
        button.hover = { [weak self] entered in self?.showPreview(entered ? action : nil) }
        button.toolTip = settings.shortcut(for: action).display
        return button
    }

    private func smallButton(_ title: String, action: Action) -> NSButton {
        let button = LayoutButton(title: title, target: self, action: #selector(selectAction(_:)))
        button.actionKind = action
        button.isEnabled = targetWindow != nil
        button.bezelStyle = .rounded
        button.hover = { [weak self] entered in self?.showPreview(entered ? action : nil) }
        return button
    }

    private func showPreview(_ action: Action?, preset: CenterPreset? = nil) {
        guard let action = action, let target = targetWindow else {
            displayPreview(nil)
            return
        }
        displayPreview(try? manager.destination(for: action, target: target, preset: preset ?? settings.center))
    }

    private func displayPreview(_ rect: CGRect?) {
        guard let rect = rect else {
            preview.orderOut(nil)
            return
        }
        preview.setFrame(Layout.cocoaToAX(rect, primaryTop: manager.primaryTop), display: true)
        preview.orderFrontRegardless()
    }

    func menuWillOpen(_ menu: NSMenu) {
        guard menu === presetMenu else { return }
        preview.orderOut(nil)
    }

    func menu(_ menu: NSMenu, willHighlight item: NSMenuItem?) {
        guard menu === presetMenu else { return }
        // Menu highlights cover both pointer hover and keyboard navigation.
        // Only the popup's selection action commits a window change.
        guard let item = item, settings.presets.indices.contains(item.tag) else {
            preview.orderOut(nil)
            return
        }
        showPreview(.center, preset: settings.presets[item.tag])
    }

    func menuDidClose(_ menu: NSMenu) {
        guard menu === presetMenu else { return }
        preview.orderOut(nil)
    }

    @objc private func selectAction(_ sender: LayoutButton) {
        guard let target = targetWindow else { return }
        let action = sender.actionKind
        hide()
        onSelect?(action, target, settings.center)
    }

    @objc private func selectPreset(_ sender: NSPopUpButton) {
        guard sender.indexOfSelectedItem > 0, let index = sender.selectedItem?.tag,
              settings.presets.indices.contains(index), let target = targetWindow else { return }
        let preset = settings.presets[index]
        hide()
        onSelect?(.center, target, preset)
    }

    @objc private func openSettings() { hide(); onSettings?() }
}

#if SCREENSHOTS
extension ConfigurationPanel {
    // A placeholder enables the real controls without capturing or moving another app.
    func screenshotWindow(mode: Int, selection: GridSelection? = nil) -> NSWindow {
        self.mode = mode
        targetWindow = WindowTarget(element: AXUIElementCreateApplication(getpid()), pid: getpid())
        rebuild()
        gridPicker?.onPreview = nil
        gridPicker?.screenshotSelection(selection)
        selectionHint?.stringValue = selection?.summary ?? "Esc to cancel"
        return panel
    }

    var screenshotPreviewView: NSView { preview.contentView! }
}
#endif
