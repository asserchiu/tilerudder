import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let buildInfo = BuildInfo()
    private let settings = Settings()
    private let manager = WindowManager()
    private let hotKeys = HotKeys()
    private var statusItem: NSStatusItem!
    private var menuTarget: WindowTarget?
    private var failures: [String] = []
    private var hud: NSPanel?
    private var hudTimer: Timer?
    private var pauseTimer: Timer?
    private var recordingShortcut = false
    private lazy var preferences = PreferencesController(settings: settings, manager: manager)
    private lazy var panel = ConfigurationPanel(manager: manager, settings: settings)

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        installMainMenu()
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(systemSymbolName: "rectangle.split.2x2", accessibilityDescription: "TileRudder")
        statusItem.button?.toolTip = "TileRudder — Arrange windows"
        hotKeys.onAction = { [weak self] action in
            guard let self = self, self.shortcutsActive else { return }
            self.execute(action)
        }
        panel.onSelect = { [weak self] action, target, preset in self?.execute(action, target: target, preset: preset) }
        panel.onSelectGrid = { [weak self] selection, target in
            guard let self = self else { return }
            do {
                try self.manager.perform(selection, target: target) { [weak self] result in
                    self?.reportWindowOperation(result)
                }
            } catch { self.showHUD(error.localizedDescription) }
        }
        panel.onSettings = { [weak self] in self?.preferences.show() }
        preferences.onChange = { [weak self] in self?.registerHotKeys() }
        preferences.onRecording = { [weak self] recording in
            self?.recordingShortcut = recording
            self?.registerHotKeys()
        }
        registerHotKeys()
        if !manager.trusted { preferences.show() }
    }

    private var shortcutsActive: Bool {
        settings.shortcutAvailability.allowsShortcuts(at: Date(), recording: recordingShortcut)
    }

    private func registerHotKeys() {
        if shortcutsActive {
            failures = hotKeys.register(settings: settings)
        } else {
            hotKeys.unregister()
            failures = []
        }
        updateStatusIcon()
        configurePauseTimer()
        rebuildMenu()
        if !failures.isEmpty {
            NSLog("Shortcut registration failures: %@", failures.joined(separator: "; "))
            showHUD("Some shortcuts are unavailable. Disable the original SizeUp shortcuts, then re-register from the menu bar.")
        }
    }

    private func configurePauseTimer() {
        pauseTimer?.invalidate()
        pauseTimer = nil
        guard settings.shortcutAvailability.remainingSeconds(at: Date()) > 0 else { return }
        let timer = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            if self.settings.shortcutAvailability.remainingSeconds(at: Date()) == 0 {
                self.settings.shortcutAvailability.pauseUntil = nil
                self.registerHotKeys()
            } else { self.updateStatusIcon() }
        }
        // Keep the countdown running while a menu is tracking the pointer.
        RunLoop.main.add(timer, forMode: .common)
        pauseTimer = timer
    }

    private func updateStatusIcon() {
        guard let button = statusItem.button else { return }
        let state = settings.shortcutAvailability
        let seconds = state.remainingSeconds(at: Date())
        let symbol = NSImage(systemSymbolName: "rectangle.split.2x2", accessibilityDescription: nil)!
        button.alphaValue = state.disabled || recordingShortcut ? 0.4 : 1
        if seconds > 0 {
            let image = NSImage(size: NSSize(width: 28, height: 22), flipped: false) { rect in
                symbol.draw(in: NSRect(x: 7, y: 0, width: 14, height: 10), from: .zero,
                            operation: .sourceOver, fraction: 0.4)
                let text = "\(seconds)" as NSString
                let attributes: [NSAttributedString.Key: Any] = [
                    .font: NSFont.monospacedDigitSystemFont(ofSize: 10, weight: .semibold),
                    .foregroundColor: NSColor.black]
                let size = text.size(withAttributes: attributes)
                text.draw(at: NSPoint(x: (rect.width - size.width) / 2, y: 10), withAttributes: attributes)
                return true
            }
            image.isTemplate = true
            statusItem.length = 32
            button.image = image
            button.toolTip = "Shortcuts paused — \(seconds) seconds remaining"
        } else {
            statusItem.length = NSStatusItem.squareLength
            button.image = symbol
            button.toolTip = state.disabled ? "TileRudder — Shortcuts disabled" : "TileRudder — Arrange windows"
        }
        button.setAccessibilityLabel(button.toolTip)
    }

    @objc private func toggleShortcuts() {
        settings.shortcutAvailability.disabled.toggle()
        settings.shortcutAvailability.pauseUntil = nil
        registerHotKeys()
    }

    @objc private func pauseShortcuts(_ sender: NSMenuItem) {
        settings.shortcutAvailability.disabled = false
        settings.shortcutAvailability.pauseUntil = Date().addingTimeInterval(TimeInterval(sender.tag))
        registerHotKeys()
    }

    @objc private func resumeShortcuts() {
        settings.shortcutAvailability = ShortcutAvailability()
        registerHotKeys()
    }

    private func installMainMenu() {
        let main = NSMenu()
        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        let panelItem = NSMenuItem(title: "Layout Panel", action: #selector(menuAction(_:)), keyEquivalent: "")
        panelItem.target = self
        panelItem.representedObject = Action.panel.rawValue
        appMenu.addItem(panelItem)
        let settingsItem = NSMenuItem(title: "Settings…", action: #selector(showSettings), keyEquivalent: ",")
        settingsItem.target = self
        appMenu.addItem(settingsItem)
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Quit TileRudder", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        main.addItem(appItem)
        let editItem = NSMenuItem(title: "Edit", action: nil, keyEquivalent: "")
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = edit
        main.addItem(editItem)
        NSApp.mainMenu = main
    }

    private func rebuildMenu() {
        statusItem.menu = makeMenu()
    }

    private func makeMenu() -> NSMenu {
        let menu = NSMenu()
        menu.delegate = self
        for action in [Action.panel, .left, .right, .up, .down, .upperLeft, .upperRight, .lowerLeft, .lowerRight,
                       .maximize, .center, .previousMonitor, .nextMonitor, .undo] {
            if [.left, .upperLeft, .maximize, .previousMonitor, .undo].contains(action) { menu.addItem(.separator()) }
            let shortcut = settings.shortcut(for: action)
            let item = NSMenuItem(title: action.title, action: #selector(menuAction(_:)),
                                 keyEquivalent: shortcutsActive ? shortcut.menuKeyEquivalent : "")
            item.keyEquivalentModifierMask = shortcut.menuModifierMask
            item.image = action.menuImage
            item.toolTip = shortcut.display
            item.target = self
            item.representedObject = action.rawValue
            menu.addItem(item)
        }
        menu.addItem(.separator())
        let availability = settings.shortcutAvailability
        let toggle = NSMenuItem(title: availability.disabled ? "Enable Shortcuts" : "Disable Shortcuts",
                                action: #selector(toggleShortcuts), keyEquivalent: "")
        toggle.target = self
        menu.addItem(toggle)
        if availability.remainingSeconds(at: Date()) > 0 {
            let resume = NSMenuItem(title: "Resume Shortcuts Now", action: #selector(resumeShortcuts), keyEquivalent: "")
            resume.target = self
            menu.addItem(resume)
        } else if !availability.disabled {
            for (label, seconds) in [("30 Seconds", 30), ("1 Minute", 60), ("5 Minutes", 300)] {
                let item = NSMenuItem(title: "Pause for \(label)", action: #selector(pauseShortcuts(_:)), keyEquivalent: "")
                item.target = self
                item.tag = seconds
                menu.addItem(item)
            }
        }
        menu.addItem(.separator())
        if !failures.isEmpty {
            let warning = NSMenuItem(title: "⚠ \(failures.count) unavailable shortcuts", action: #selector(showConflicts), keyEquivalent: "")
            warning.target = self
            menu.addItem(warning)
        }
        for (title, selector) in [("Re-register Shortcuts", #selector(retryHotKeys)), ("Settings…", #selector(showSettings)), ("Quit TileRudder", #selector(quit))] {
            let item = NSMenuItem(title: title, action: selector, keyEquivalent: "")
            item.target = self
            menu.addItem(item)
        }
        menu.addItem(.separator())
        let versionItem = NSMenuItem(title: buildInfo.menuTitle, action: #selector(copyVersion), keyEquivalent: "")
        versionItem.target = self
        versionItem.toolTip = "Click to copy version, commit, architecture, and macOS version"
        versionItem.setAccessibilityLabel("\(buildInfo.menuTitle), copy version information")
        menu.addItem(versionItem)
        return menu
    }

    func menuWillOpen(_ menu: NSMenu) { menuTarget = try? manager.capture() }

    private func execute(_ action: Action, target: WindowTarget? = nil, preset: CenterPreset? = nil) {
        do {
            if action == .panel {
                if panel.isVisible { panel.hide(); return }
                panel.show(target: target ?? (try? manager.capture()))
                return
            }
            panel.hide()
            let completion: (Result<String?, Error>) -> Void = { [weak self] result in
                self?.reportWindowOperation(result)
            }
            if action == .undo { try manager.undo(completion: completion) }
            else { try manager.perform(action, target: try target ?? manager.capture(),
                                       preset: preset ?? settings.center, completion: completion) }
        } catch {
            showHUD(error.localizedDescription)
        }
    }

    private func reportWindowOperation(_ result: Result<String?, Error>) {
        switch result {
        case .success(let note): if let note = note { showHUD(note) }
        case .failure(let error): showHUD(error.localizedDescription)
        }
    }

    private func showHUD(_ text: String) {
        hudTimer?.invalidate()
        hud?.orderOut(nil)
        let message = NSTextField(wrappingLabelWithString: text)
        message.font = .systemFont(ofSize: 14, weight: .medium)
        message.alignment = .center
        message.frame = NSRect(x: 18, y: 15, width: 444, height: 52)
        let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 480, height: 82),
                            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.backgroundColor = .windowBackgroundColor
        panel.level = .statusBar
        panel.hasShadow = true
        panel.ignoresMouseEvents = true
        panel.contentView?.addSubview(message)
        if let screen = NSScreen.main {
            panel.setFrameOrigin(CGPoint(x: screen.visibleFrame.midX - 240, y: screen.visibleFrame.minY + 48))
        }
        panel.orderFrontRegardless()
        hud = panel
        hudTimer = Timer.scheduledTimer(withTimeInterval: 5, repeats: false) { [weak self] _ in self?.hud?.orderOut(nil) }
    }

    @objc private func menuAction(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let action = Action(rawValue: raw) else { return }
        execute(action, target: menuTarget)
        menuTarget = nil
    }
    @objc private func showSettings() { panel.hide(); preferences.show() }
    @objc private func retryHotKeys() { registerHotKeys() }
    @objc private func showConflicts() {
        let alert = NSAlert()
        alert.messageText = "Unavailable Shortcuts"
        alert.informativeText = failures.joined(separator: "\n") + "\n\nDisable matching shortcuts in other window tools, then re-register."
        alert.runModal()
    }
    @objc private func copyVersion() {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        if pasteboard.setString(buildInfo.copyText, forType: .string) {
            showHUD("Version information copied.")
        } else {
            showHUD("Could not copy version information.")
        }
    }

    @objc private func quit() { NSApp.terminate(nil) }
}

#if SCREENSHOTS
extension AppDelegate {
    func screenshotMenu() -> NSMenu {
        let menu = makeMenu()
        menu.delegate = nil
        menu.autoenablesItems = false
        // The briefly displayed capture menu must never execute app actions.
        for item in menu.items { item.target = nil; item.action = nil }
        return menu
    }
}
runScreenshots()
#else
let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()

#endif
