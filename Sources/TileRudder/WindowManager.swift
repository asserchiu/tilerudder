import AppKit
import ApplicationServices

struct WindowFailure: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

struct WindowTarget {
    let element: AXUIElement
    let pid: pid_t
}

struct DisplayArea {
    let frame: CGRect
    let visible: CGRect
}

final class WindowManager {
    struct UndoEntry {
        let target: WindowTarget
        let frame: CGRect
    }
    private var history: [UndoEntry] = []
    private var adjustmentRevision = 0

    var primaryTop: CGFloat { NSScreen.screens.first?.frame.maxY ?? 0 }

    var displays: [DisplayArea] {
        NSScreen.screens.map {
            DisplayArea(frame: Layout.cocoaToAX($0.frame, primaryTop: primaryTop),
                        visible: Layout.cocoaToAX($0.visibleFrame, primaryTop: primaryTop))
        }.sorted {
            $0.frame.minX == $1.frame.minX ? $0.frame.minY < $1.frame.minY : $0.frame.minX < $1.frame.minX
        }
    }

    var trusted: Bool { AXIsProcessTrusted() }

    func requestPermission() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }

    func capture() throws -> WindowTarget {
        guard trusted else { throw WindowFailure(message: "Enable Accessibility access for TileRudder in System Settings.") }
        guard let app = NSWorkspace.shared.frontmostApplication,
              app.processIdentifier != ProcessInfo.processInfo.processIdentifier else {
            throw WindowFailure(message: "Select a window in another app, then use a shortcut or the menu bar.")
        }
        let application = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(application, 0.3)
        guard let value = attribute(application, kAXFocusedWindowAttribute),
              CFGetTypeID(value) == AXUIElementGetTypeID() else {
            throw WindowFailure(message: "The active app has no manageable window.")
        }
        let window = value as! AXUIElement
        AXUIElementSetMessagingTimeout(window, 0.3)
        let target = WindowTarget(element: window, pid: app.processIdentifier)
        try validate(target)
        return target
    }

    func frame(of target: WindowTarget) throws -> CGRect {
        guard let position = attribute(target.element, kAXPositionAttribute),
              let size = attribute(target.element, kAXSizeAttribute),
              CFGetTypeID(position) == AXValueGetTypeID(), CFGetTypeID(size) == AXValueGetTypeID() else {
            throw WindowFailure(message: "Cannot read the window position or size.")
        }
        var point = CGPoint.zero
        var dimensions = CGSize.zero
        guard AXValueGetValue(position as! AXValue, .cgPoint, &point),
              AXValueGetValue(size as! AXValue, .cgSize, &dimensions),
              dimensions.width > 0, dimensions.height > 0 else {
            throw WindowFailure(message: "The window reported an invalid size.")
        }
        return CGRect(origin: point, size: dimensions)
    }

    func destination(for action: Action, target: WindowTarget, preset: CenterPreset) throws -> CGRect {
        let (current, screens, index) = try layoutContext(for: target)
        if action == .previousMonitor || action == .nextMonitor {
            guard screens.count > 1 else { throw WindowFailure(message: "Only one display is connected.") }
            let next = (index + (action == .nextMonitor ? 1 : screens.count - 1)) % screens.count
            return Layout.transfer(current, from: screens[index].visible, to: screens[next].visible)
        }
        guard let result = Layout.frame(for: action, in: screens[index].visible, preset: preset) else {
            throw WindowFailure(message: "This action has no layout preview.")
        }
        return result
    }

    func perform(_ action: Action, target: WindowTarget, preset: CenterPreset,
                 completion: @escaping (Result<String?, Error>) -> Void) throws {
        let desired = try destination(for: action, target: target, preset: preset)
        try perform(desired, target: target, label: action.rawValue, completion: completion)
    }

    func destination(for selection: GridSelection, target: WindowTarget) throws -> CGRect {
        let (_, screens, index) = try layoutContext(for: target)
        return Layout.frame(forUnitRect: selection.unitRect, in: screens[index].visible)
    }

    func perform(_ selection: GridSelection, target: WindowTarget,
                 completion: @escaping (Result<String?, Error>) -> Void) throws {
        let desired = try destination(for: selection, target: target)
        try perform(desired, target: target, label: "grid \(selection.divisions)×\(selection.divisions) \(selection.summary)",
                    completion: completion)
    }

    private func layoutContext(for target: WindowTarget) throws -> (CGRect, [DisplayArea], Int) {
        try validate(target)
        let current = try frame(of: target)
        let screens = displays
        guard let index = Layout.closestScreen(to: current, screens: screens.map(\.frame)) else {
            throw WindowFailure(message: "No display is available.")
        }
        return (current, screens, index)
    }

    private func perform(_ desired: CGRect, target: WindowTarget, label: String,
                         completion: @escaping (Result<String?, Error>) -> Void) throws {
        let previous = try frame(of: target)
        trace("action=\(label) pid=\(target.pid) from=\(previous) desired=\(desired)")
        // Keep history before writing: some apps move successfully but reject resizing.
        history.append(UndoEntry(target: target, frame: previous))
        if history.count > 30 { history.removeFirst() }
        apply(desired, to: target, completion: completion)
    }

    func undo(completion: @escaping (Result<String?, Error>) -> Void) throws {
        while let entry = history.last {
            guard NSRunningApplication(processIdentifier: entry.target.pid) != nil,
                  (try? frame(of: entry.target)) != nil else {
                history.removeLast()
                continue
            }
            try validate(entry.target)
            let screens = displays
            guard let index = Layout.closestScreen(to: entry.frame, screens: screens.map(\.frame)) else {
                throw WindowFailure(message: "No display is available.")
            }
            history.removeLast()
            apply(Layout.constrain(entry.frame, to: screens[index].visible), to: entry.target, completion: completion)
            return
        }
        throw WindowFailure(message: "No window operation to undo.")
    }

    private func validate(_ target: WindowTarget) throws {
        guard trusted else { throw WindowFailure(message: "Accessibility access is not enabled.") }
        if let fullScreen = attribute(target.element, "AXFullScreen") as? Bool, fullScreen {
            throw WindowFailure(message: "Exit macOS full screen before arranging this window.")
        }
        var movable = DarwinBoolean(false)
        guard AXUIElementIsAttributeSettable(target.element, kAXPositionAttribute as CFString, &movable) == .success,
              movable.boolValue else {
            throw WindowFailure(message: "This window cannot be moved or has been closed.")
        }
    }

    private func apply(_ desired: CGRect, to target: WindowTarget,
                       completion: @escaping (Result<String?, Error>) -> Void) {
        adjustmentRevision += 1
        adjust(desired, target: target, revision: adjustmentRevision, attempt: 0, completion: completion)
    }

    private func adjust(_ desired: CGRect, target: WindowTarget, revision: Int, attempt: Int,
                        completion: @escaping (Result<String?, Error>) -> Void) {
        guard revision == adjustmentRevision else { return }
        var size = desired.size
        var origin = desired.origin
        guard let sizeValue = AXValueCreate(.cgSize, &size), let positionValue = AXValueCreate(.cgPoint, &origin) else {
            completion(.failure(WindowFailure(message: "Cannot create window coordinates.")))
            return
        }
        // Cross-display moves can initially clamp size to the old display. More
        // importantly, AX success acknowledges a request, not its completion.
        // Re-read after yielding to the target app instead of treating its old
        // dimensions as a minimum-size restriction and centering those dimensions.
        _ = AXUIElementSetAttributeValue(target.element, kAXSizeAttribute as CFString, sizeValue)
        let move = AXUIElementSetAttributeValue(target.element, kAXPositionAttribute as CFString, positionValue)
        _ = AXUIElementSetAttributeValue(target.element, kAXSizeAttribute as CFString, sizeValue)
        guard move == .success else {
            completion(.failure(WindowFailure(message: "The app refused to move the window (\(move.rawValue)).")))
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { [weak self] in
            guard let self = self, revision == self.adjustmentRevision else { return }
            do {
                let actual = try self.frame(of: target)
                self.trace("attempt=\(attempt + 1) pid=\(target.pid) actual=\(actual) desired=\(desired)")
                if Layout.matches(actual, desired) {
                    completion(.success(nil))
                } else if attempt < 7 {
                    self.adjust(desired, target: target, revision: revision, attempt: attempt + 1, completion: completion)
                } else {
                    self.finishRestrictedWindow(actual: actual, desired: desired, target: target, completion: completion)
                }
            } catch {
                self.trace("error=\(error.localizedDescription)")
                completion(.failure(error))
            }
        }
    }

    private func finishRestrictedWindow(actual: CGRect, desired: CGRect, target: WindowTarget,
                                        completion: @escaping (Result<String?, Error>) -> Void) {
        let differs = abs(actual.width - desired.width) > 2 || abs(actual.height - desired.height) > 2
        if differs {
            // Fixed/minimum-sized windows are centered in the requested region, then kept on-screen.
            var adjusted = CGRect(x: desired.midX - actual.width / 2, y: desired.midY - actual.height / 2,
                                  width: actual.width, height: actual.height)
            let screens = displays
            if let index = Layout.closestScreen(to: desired, screens: screens.map(\.frame)) {
                let bounds = screens[index].visible
                adjusted.origin.x = max(bounds.minX, min(adjusted.minX, bounds.maxX - actual.width))
                adjusted.origin.y = max(bounds.minY, min(adjusted.minY, bounds.maxY - actual.height))
            }
            var point = adjusted.origin
            if let value = AXValueCreate(.cgPoint, &point) {
                _ = AXUIElementSetAttributeValue(target.element, kAXPositionAttribute as CFString, value)
            }
        }
        completion(.success("This app limits the requested size or position; the closest available layout was used."))
    }

    private func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        return value
    }

    private func trace(_ message: String) {
        if ProcessInfo.processInfo.arguments.contains("--diagnostics") {
            NSLog("TileRudder geometry: %@", message)
        }
    }
}
