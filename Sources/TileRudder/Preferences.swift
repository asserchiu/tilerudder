import AppKit
import Carbon
import ServiceManagement

final class PreferencesController: NSObject, NSWindowDelegate, NSTabViewDelegate, NSTableViewDataSource, NSTableViewDelegate {
    private typealias Metrics = InterfaceStyle.Preferences
    private let settings: Settings
    private let manager: WindowManager
    private let window: NSWindow
    private let tabs = NSTabView()
    private let launchAtLogin = NSButton(checkboxWithTitle: "Launch at Login", target: nil, action: nil)
    private let loginStatus = NSTextField(wrappingLabelWithString: "")
    private let widthField = NSTextField(string: "")
    private let heightField = NSTextField(string: "")
    private let units = NSSegmentedControl()
    private let presetList = NSTableView()
    private let presetSort = NSButton()
    private var refreshingPresets = false
    private let presetUp = NSButton()
    private let presetDown = NSButton()
    private let presetRemove = NSButton()
    private let currentSize = NSTextField(labelWithString: "")
    private let accessStatus = NSTextField(labelWithString: "")
    private let message = NSTextField(wrappingLabelWithString: "")
    private var recordMonitor: Any?
    private var shortcutButtons: [Action: NSButton] = [:]
    var onChange: (() -> Void)?
    var onRecording: ((Bool) -> Void)?

    init(settings: Settings, manager: WindowManager) {
        self.settings = settings
        self.manager = manager
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: Metrics.windowWidth, height: Metrics.windowWidth),
                          styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
        super.init()
        window.title = "TileRudder Settings"
        window.isReleasedWhenClosed = false
        window.delegate = self
        build()
    }

    func show() {
        populate(settings.center)
        refreshPresets()
        refreshShortcuts()
        refreshAccess()
        refreshLoginStatus()
        message.stringValue = ""
        if !manager.trusted { tabs.selectTabViewItem(withIdentifier: "System") }
        fitSelectedPage()
        window.center()
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    func windowDidBecomeKey(_ notification: Notification) {
        refreshLoginStatus()
        refreshAccess()
    }

    func windowWillClose(_ notification: Notification) { stopRecording() }
    func windowDidResignKey(_ notification: Notification) { stopRecording() }
    func tabView(_ tabView: NSTabView, didSelect tabViewItem: NSTabViewItem?) {
        stopRecording()
        message.stringValue = ""
        refreshAccess()
        refreshLoginStatus()
        fitSelectedPage()
    }

    private func fitSelectedPage() {
        guard let content = tabs.selectedTabViewItem?.view?.subviews.first as? NSStackView else { return }
        window.contentView?.layoutSubtreeIfNeeded()
        // Include the tab bezel, page padding, and footer; preserve the top edge.
        let bezel = tabs.bounds.height - tabs.contentRect.height
        let height = Metrics.windowHeight(content: content.fittingSize.height, tabBezel: bezel)
        let size = window.frameRect(forContentRect: NSRect(x: 0, y: 0, width: Metrics.windowWidth, height: height)).size
        let frame = NSRect(x: window.frame.minX, y: window.frame.maxY - size.height, width: size.width, height: size.height)
        window.setFrame(frame, display: true, animate: false)
    }

    private func build() {
        let container = NSView()
        tabs.translatesAutoresizingMaskIntoConstraints = false
        tabs.tabViewType = .topTabsBezelBorder
        for (title, content) in [("Layout", layoutPage()), ("Shortcuts", shortcutsPage()), ("System", systemPage())] {
            let tab = NSTabViewItem(identifier: title)
            tab.label = title
            tab.view = content
            tabs.addTabViewItem(tab)
        }
        tabs.delegate = self
        message.translatesAutoresizingMaskIntoConstraints = false
        message.font = InterfaceStyle.detailFont
        message.textColor = .secondaryLabelColor
        message.maximumNumberOfLines = 2
        container.addSubview(tabs)
        container.addSubview(message)
        NSLayoutConstraint.activate([
            tabs.topAnchor.constraint(equalTo: container.topAnchor, constant: Metrics.outerTop),
            tabs.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: Metrics.outerHorizontal),
            tabs.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -Metrics.outerHorizontal),
            tabs.bottomAnchor.constraint(equalTo: message.topAnchor, constant: -Metrics.footerGap),
            message.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: Metrics.footerHorizontal),
            message.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -Metrics.footerHorizontal),
            message.heightAnchor.constraint(equalToConstant: Metrics.footerHeight),
            message.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -Metrics.footerBottom)
        ])
        window.contentView = container
    }

    private func addLoginSection(to content: NSStackView) {
        content.addArrangedSubview(heading("Login", size: InterfaceStyle.sectionHeadingSize))
        content.addArrangedSubview(detail("Automatically open TileRudder in the menu bar when you sign in to your Mac."))
        launchAtLogin.target = self
        launchAtLogin.action = #selector(changeLaunchAtLogin)
        launchAtLogin.allowsMixedState = true
        content.addArrangedSubview(launchAtLogin)
        loginStatus.font = InterfaceStyle.detailFont
        loginStatus.textColor = .secondaryLabelColor
        loginStatus.widthAnchor.constraint(equalToConstant: Metrics.contentWidth).isActive = true
        content.addArrangedSubview(loginStatus)
        content.addArrangedSubview(button("Open Login Items Settings…", #selector(openLoginItems)))
        refreshLoginStatus()
    }

    private func refreshLoginStatus() {
        // Read macOS directly: users can change login items outside this app.
        launchAtLogin.isEnabled = true
        switch SMAppService.mainApp.status {
        case .enabled:
            launchAtLogin.state = .on
            loginStatus.stringValue = "Enabled. TileRudder will open automatically when you log in."
        case .requiresApproval:
            launchAtLogin.state = .mixed
            loginStatus.stringValue = "Approval required. Allow TileRudder in Login Items Settings to finish enabling it."
        case .notRegistered:
            launchAtLogin.state = .off
            loginStatus.stringValue = "Off. Open TileRudder manually when you need it."
        case .notFound:
            launchAtLogin.state = .off
            loginStatus.stringValue = "macOS could not locate TileRudder. Move the app to a fixed location and reopen it."
            launchAtLogin.isEnabled = false
        @unknown default:
            launchAtLogin.state = .off
            loginStatus.stringValue = "Check Login Items Settings for the current status."
            launchAtLogin.isEnabled = false
        }
    }

    @objc private func changeLaunchAtLogin() {
        let service = SMAppService.mainApp
        do {
            if launchAtLogin.state == .off {
                if service.status != .notRegistered { try service.unregister() }
            } else if service.status == .requiresApproval {
                SMAppService.openSystemSettingsLoginItems()
            } else if service.status != .enabled {
                try service.register()
            }
            message.stringValue = ""
        } catch {
            message.stringValue = "Could not update Launch at Login: \(error.localizedDescription)"
        }
        refreshLoginStatus()
        fitSelectedPage()
    }

    @objc private func openLoginItems() { SMAppService.openSystemSettingsLoginItems() }

    private func layoutPage() -> NSView {
        let content = column(spacing: InterfaceStyle.compactGap)
        content.addArrangedSubview(heading("Center your window"))
        content.addArrangedSubview(detail("Choose the size used by the Center shortcut. Windows are centered within the usable display area."))
        content.addArrangedSubview(separator())
        currentSize.font = .monospacedDigitSystemFont(ofSize: 18, weight: .medium)
        let defaultRow = NSStackView(views: [NSTextField(labelWithString: "Current default:"), currentSize])
        defaultRow.spacing = InterfaceStyle.controlGap
        content.addArrangedSubview(defaultRow)
        let dimensions = NSStackView(views: [fieldGroup("Width", widthField), fieldGroup("Height", heightField)])
        dimensions.spacing = InterfaceStyle.sectionGap
        content.addArrangedSubview(dimensions)
        units.segmentCount = 2
        units.setLabel("Points", forSegment: 0)
        units.setLabel("Percent of Display", forSegment: 1)
        units.trackingMode = .selectOne
        units.segmentStyle = .rounded
        units.selectedSegment = 0
        units.setAccessibilityLabel("Size units")
        dimensions.alignment = .bottom
        dimensions.addArrangedSubview(units)
        let actions = NSStackView(views: [button("Set as Default", #selector(saveCenter)), button("Save Preset", #selector(savePreset))])
        actions.spacing = InterfaceStyle.controlGap
        content.addArrangedSubview(actions)
        content.addArrangedSubview(separator())
        content.addArrangedSubview(heading("Saved sizes", size: InterfaceStyle.sectionHeadingSize))
        content.addArrangedSubview(detail("Select a size to edit. This list also sets the order in the layout panel."))
        let sizeColumn = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("size"))
        sizeColumn.title = "Size"
        sizeColumn.width = Metrics.presetSizeColumn
        let unitColumn = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("unit"))
        unitColumn.title = "Unit"
        unitColumn.width = Metrics.presetUnitColumn
        presetList.addTableColumn(sizeColumn)
        presetList.addTableColumn(unitColumn)
        presetList.dataSource = self
        presetList.delegate = self
        presetList.rowHeight = Metrics.rowHeight
        presetList.intercellSpacing = Metrics.tableCellSpacing
        presetList.usesAlternatingRowBackgroundColors = true
        presetList.allowsMultipleSelection = false
        presetList.allowsColumnReordering = false
        presetList.columnAutoresizingStyle = .lastColumnOnlyAutoresizingStyle
        presetList.setAccessibilityLabel("Saved sizes")
        let scroll = NSScrollView()
        scroll.documentView = presetList
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.borderType = .bezelBorder
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.widthAnchor.constraint(equalToConstant: Metrics.contentWidth).isActive = true
        // Keep five rows visible; additional presets scroll inside this area.
        scroll.heightAnchor.constraint(equalToConstant: Metrics.presetListHeight).isActive = true
        content.addArrangedSubview(scroll)
        for (control, title, selector) in [(presetUp, "↑", #selector(movePresetUp)),
                                            (presetDown, "↓", #selector(movePresetDown)),
                                            (presetRemove, "Remove", #selector(removePreset)),
                                            (presetSort, "Auto Sort", #selector(sortPresets))] {
            control.title = title
            control.target = self
            control.action = selector
            control.bezelStyle = .rounded
        }
        presetUp.toolTip = "Move preset up"
        presetDown.toolTip = "Move preset down"
        presetUp.setAccessibilityLabel("Move preset up")
        presetDown.setAccessibilityLabel("Move preset down")
        presetSort.toolTip = "Points first, then Percent of Display; width first, then height (ascending)."
        let presetRow = NSStackView(views: [presetUp, presetDown, presetRemove, presetSort])
        presetRow.spacing = InterfaceStyle.controlGap
        content.addArrangedSubview(presetRow)
        content.addArrangedSubview(detail("Auto Sort: Points first, then Percent of Display. Width, then height, ascending."))
        return page(content)
    }

    private func shortcutsPage() -> NSView {
        let content = column(spacing: InterfaceStyle.compactGap)
        content.addArrangedSubview(heading("Keyboard shortcuts"))
        content.addArrangedSubview(detail("Click a shortcut and press a new combination. Esc cancels. Key labels follow US keyboard positions."))
        let groups: [(String, [Action])] = [
            ("HALVES", [.left, .right, .up, .down]),
            ("CORNERS", [.upperLeft, .upperRight, .lowerLeft, .lowerRight]),
            ("WINDOW & DISPLAYS", [.maximize, .center, .previousMonitor, .nextMonitor, .undo, .panel])
        ]
        for (title, actions) in groups {
            let section = NSTextField(labelWithString: title)
            section.font = .systemFont(ofSize: 10, weight: .semibold)
            section.textColor = .secondaryLabelColor
            content.addArrangedSubview(section)
            var rows: [[NSView]] = []
            for start in stride(from: 0, to: actions.count, by: 2) {
                var cells: [NSView] = []
                for action in actions[start..<min(start + 2, actions.count)] {
                    let title = NSTextField(labelWithString: action.title)
                    title.font = InterfaceStyle.detailFont
                    let record = button(settings.shortcut(for: action).display, #selector(beginRecording(_:)))
                    record.identifier = NSUserInterfaceItemIdentifier(action.rawValue)
                    record.font = InterfaceStyle.detailFont
                    record.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
                    record.setAccessibilityLabel("Shortcut for \(action.title)")
                    shortcutButtons[action] = record
                    cells.append(contentsOf: [title, record])
                }
                rows.append(cells)
            }
            // Shared column geometry prevents independent stack rows from
            // distributing their spare width differently after title changes.
            let grid = NSGridView(views: rows)
            grid.columnSpacing = Metrics.shortcutColumnGap
            grid.rowSpacing = InterfaceStyle.compactGap
            grid.xPlacement = .fill
            grid.yPlacement = .center
            for index in 0..<4 { grid.column(at: index).width = index.isMultiple(of: 2) ? Metrics.shortcutLabelWidth : Metrics.shortcutButtonWidth }
            for index in 0..<grid.numberOfRows { grid.row(at: index).height = Metrics.rowHeight }
            content.addArrangedSubview(grid)
            content.addArrangedSubview(separator())
        }
        content.addArrangedSubview(button("Restore Default Shortcuts", #selector(resetShortcuts)))
        content.addArrangedSubview(detail("Quit the original SizeUp or disable its shortcuts first. Then choose Re-register Shortcuts from the menu bar if a combination is unavailable."))
        return page(content)
    }

    private func systemPage() -> NSView {
        let content = column(spacing: InterfaceStyle.sectionGap)
        content.addArrangedSubview(heading("System integration"))
        content.addArrangedSubview(heading("Accessibility", size: InterfaceStyle.sectionHeadingSize))
        content.addArrangedSubview(detail("TileRudder needs Accessibility access to move and resize windows in other apps. This permission is managed by macOS."))
        content.addArrangedSubview(separator())
        accessStatus.font = .systemFont(ofSize: 15, weight: .semibold)
        content.addArrangedSubview(accessStatus)
        content.addArrangedSubview(detail("1. Open Accessibility Settings below.\n2. Enable TileRudder in the list.\n3. Return here and check access."))
        let actions = NSStackView(views: [button("Open Accessibility Settings…", #selector(permission)), button("Check Access", #selector(checkPermission))])
        actions.spacing = InterfaceStyle.controlGap
        content.addArrangedSubview(actions)
        content.addArrangedSubview(separator())
        addLoginSection(to: content)
        content.addArrangedSubview(separator())
        content.addArrangedSubview(detail("Keep this app in a fixed location. Moving or rebuilding a locally signed app may require granting access again."))
        return page(content)
    }

    private func page(_ content: NSStackView) -> NSView {
        let view = NSView()
        view.addSubview(content)
        NSLayoutConstraint.activate([
            content.topAnchor.constraint(equalTo: view.topAnchor, constant: Metrics.pageTop),
            content.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: Metrics.pageHorizontal),
            content.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -Metrics.pageHorizontal),
            content.bottomAnchor.constraint(lessThanOrEqualTo: view.bottomAnchor, constant: -Metrics.pageBottom)
        ])
        return view
    }

    private func column(spacing: CGFloat = 12) -> NSStackView {
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = spacing
        stack.translatesAutoresizingMaskIntoConstraints = false
        return stack
    }

    private func heading(_ text: String, size: CGFloat = InterfaceStyle.headingSize) -> NSTextField {
        let field = NSTextField(labelWithString: text)
        field.font = .systemFont(ofSize: size, weight: .semibold)
        return field
    }

    private func detail(_ text: String) -> NSTextField {
        let field = NSTextField(wrappingLabelWithString: text)
        field.font = InterfaceStyle.detailFont
        field.textColor = .secondaryLabelColor
        field.preferredMaxLayoutWidth = Metrics.contentWidth
        field.widthAnchor.constraint(equalToConstant: Metrics.contentWidth).isActive = true
        return field
    }

    private func separator() -> NSBox {
        let line = NSBox()
        line.boxType = .separator
        line.widthAnchor.constraint(equalToConstant: Metrics.contentWidth).isActive = true
        return line
    }

    private func fieldGroup(_ title: String, _ field: NSTextField) -> NSView {
        field.widthAnchor.constraint(equalToConstant: Metrics.fieldWidth).isActive = true
        field.font = .monospacedDigitSystemFont(ofSize: 15, weight: .regular)
        field.setAccessibilityLabel(title)
        let group = column(spacing: Metrics.fieldGap)
        group.addArrangedSubview(NSTextField(labelWithString: title))
        group.addArrangedSubview(field)
        return group
    }

    private func button(_ title: String, _ action: Selector) -> NSButton {
        let button = NSButton(title: title, target: self, action: action)
        button.bezelStyle = .rounded
        return button
    }

    private func populate(_ preset: CenterPreset) {
        // Use ungrouped numbers so displayed values round-trip through Double.
        widthField.stringValue = Self.number(preset.width)
        heightField.stringValue = Self.number(preset.height)
        units.selectedSegment = preset.relative ? 1 : 0
        currentSize.stringValue = settings.center.name
    }

    private static func number(_ value: Double) -> String {
        value == value.rounded() ? String(format: "%.0f", value) : String(value)
    }

    private func enteredPreset() -> CenterPreset? {
        guard let width = Double(widthField.stringValue), let height = Double(heightField.stringValue) else {
            message.stringValue = "Enter a valid width and height."
            return nil
        }
        let relative = units.selectedSegment == 1
        let name = "\(Self.number(width)) × \(Self.number(height))\(relative ? "%" : "")"
        let preset = CenterPreset(name: name, width: width, height: height, relative: relative)
        guard preset.isValid, relative || (width >= 100 && height >= 100 && width <= 20000 && height <= 20000) else {
            message.stringValue = "Use 100–20000 points, or a percentage greater than 0 and at most 100."
            return nil
        }
        return preset
    }

    @objc private func saveCenter() {
        guard let preset = enteredPreset() else { return }
        settings.center = preset
        currentSize.stringValue = preset.name
        onChange?()
        message.stringValue = "Default center size saved: \(preset.name)."
    }

    @objc private func savePreset() {
        guard let preset = enteredPreset() else { return }
        guard !settings.presets.contains(where: { $0.width == preset.width && $0.height == preset.height && $0.relative == preset.relative }) else {
            message.stringValue = "This size is already in your presets."
            return
        }
        settings.presets.append(preset)
        refreshPresets(selecting: settings.presets.count - 1)
        message.stringValue = "Saved to the layout panel: \(preset.name)."
    }

    private func refreshPresets(selecting selection: Int? = nil) {
        let selected = selection ?? presetList.selectedRow
        refreshingPresets = true
        presetList.reloadData()
        if !settings.presets.isEmpty {
            let index = min(max(0, selected), settings.presets.count - 1)
            presetList.selectRowIndexes(IndexSet(integer: index), byExtendingSelection: false)
            presetList.scrollRowToVisible(index)
        } else { presetList.deselectAll(nil) }
        refreshingPresets = false
        updatePresetControls()
    }

    func numberOfRows(in tableView: NSTableView) -> Int { settings.presets.count }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard settings.presets.indices.contains(row) else { return nil }
        let preset = settings.presets[row]
        let text = tableColumn?.identifier.rawValue == "unit"
            ? (preset.relative ? "Percent of Display" : "Points") : preset.name
        return NSTextField(labelWithString: text)
    }

    func tableViewSelectionDidChange(_ notification: Notification) {
        guard !refreshingPresets else { return }
        updatePresetControls()
        loadPreset()
    }

    @objc private func sortPresets() {
        let selected = settings.presets.indices.contains(presetList.selectedRow) ? settings.presets[presetList.selectedRow] : nil
        settings.presets = CenterPreset.sortedForDisplay(settings.presets)
        refreshPresets(selecting: selected.flatMap { settings.presets.firstIndex(of: $0) })
        message.stringValue = "Sorted by unit, width, then height. Order saved to the layout panel."
    }

    private func updatePresetControls() {
        let index = presetList.selectedRow
        presetSort.isEnabled = settings.presets.count > 1
        presetRemove.isEnabled = settings.presets.indices.contains(index)
        presetUp.isEnabled = index > 0
        presetDown.isEnabled = index >= 0 && index < settings.presets.count - 1
    }

    @objc private func movePresetUp() { movePreset(by: -1) }
    @objc private func movePresetDown() { movePreset(by: 1) }

    private func movePreset(by offset: Int) {
        let index = presetList.selectedRow
        let destination = index + offset
        guard settings.presets.indices.contains(index), settings.presets.indices.contains(destination) else { return }
        settings.presets.swapAt(index, destination)
        refreshPresets(selecting: destination)
        message.stringValue = "Preset order saved. The layout panel uses this order."
    }

    @objc private func loadPreset() {
        guard settings.presets.indices.contains(presetList.selectedRow) else { return }
        populate(settings.presets[presetList.selectedRow])
        updatePresetControls()
        message.stringValue = "Preset loaded. Set as Default to use it with the Center shortcut."
    }

    @objc private func removePreset() {
        guard settings.presets.indices.contains(presetList.selectedRow) else { return }
        settings.presets.remove(at: presetList.selectedRow)
        refreshPresets()
        message.stringValue = "Preset removed. Your default center size is unchanged."
    }

    @objc private func beginRecording(_ sender: NSButton) {
        stopRecording()
        guard let raw = sender.identifier?.rawValue, let action = Action(rawValue: raw) else { return }
        sender.title = "Press keys…"
        onRecording?(true)
        recordMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self = self else { return event }
            if event.keyCode == 53 { self.stopRecording(); return nil }
            let shortcut = Shortcut(event: event)
            guard shortcut.modifiers & UInt32(controlKey | optionKey | cmdKey) != 0 else {
                self.message.stringValue = "Include Control, Option, or Command."
                return nil
            }
            if let other = Action.allCases.first(where: { $0 != action && self.settings.shortcut(for: $0) == shortcut }) {
                self.message.stringValue = "Already used by \(other.title). Choose another combination."
                return nil
            }
            self.settings.shortcuts[action.rawValue] = shortcut
            self.stopRecording()
            self.message.stringValue = "Shortcut saved for \(action.title)."
            return nil
        }
    }

    private func stopRecording() {
        let wasRecording = recordMonitor != nil
        if let recordMonitor = recordMonitor { NSEvent.removeMonitor(recordMonitor) }
        recordMonitor = nil
        refreshShortcuts()
        if wasRecording { onRecording?(false) }
    }

    private func refreshShortcuts() {
        for (action, button) in shortcutButtons { button.title = settings.shortcut(for: action).display }
    }

    private func refreshAccess() {
        accessStatus.stringValue = manager.trusted ? "● Accessibility access is enabled" : "● Accessibility access is required"
        accessStatus.textColor = manager.trusted ? .systemGreen : .systemOrange
    }

    @objc private func resetShortcuts() {
        stopRecording()
        settings.shortcuts = [:]
        refreshShortcuts()
        onChange?()
        message.stringValue = "Default shortcuts restored."
    }

    @objc private func permission() {
        manager.requestPermission()
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func checkPermission() {
        refreshAccess()
        message.stringValue = manager.trusted ? "Ready. Select a window in another app to arrange it." : "Enable TileRudder in System Settings, then check again."
        onChange?()
    }
}

#if SCREENSHOTS
extension PreferencesController {
    func screenshotWindow(page: Int) -> NSWindow {
        populate(settings.center)
        refreshPresets()
        refreshShortcuts()
        tabs.selectTabViewItem(at: page)
        // Showcase a configured installation, independent of the capture helper's permissions.
        accessStatus.stringValue = "● Accessibility access is enabled"
        accessStatus.textColor = .systemGreen
        launchAtLogin.state = .off
        launchAtLogin.isEnabled = true
        loginStatus.stringValue = "Off. Open TileRudder manually when you need it."
        message.stringValue = ""
        fitSelectedPage()
        return window
    }
}
#endif
