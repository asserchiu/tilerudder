import AppKit

// Deliver local events through a hidden test window. No global input, target
// app, Accessibility permission, or user preference changes are involved.
// NSButton checks the application's key window for Space even when the
// window itself reports key status. This harness owns just one test window.
final class TestApp: NSApplication {
    override var keyWindow: NSWindow? { windows.first }
}
let app = TestApp.shared
// A borderless command-line test window cannot normally become key. Reporting
// key status here keeps keyboard dispatch local without activating another app.
final class TestWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
    override var isKeyWindow: Bool { true }
}
let window = TestWindow(contentRect: NSRect(origin: .zero, size: InterfaceStyle.Panel.pickerSize),
                        styleMask: .borderless, backing: .buffered, defer: false)
// With no WindowServer number, mouse tracking treats local points as screen
// coordinates. Keep both origins aligned and the window invisible in that case.
window.alphaValue = 0
if window.windowNumber != 0 { window.setFrameOrigin(NSPoint(x: -10_000, y: -10_000)) }
window.orderFrontRegardless()
window.makeKey()
var checkCount = 0
func check(_ condition: @autoclosure () -> Bool, _ name: String) {
    precondition(condition(), "Failed: \(name)")
    checkCount += 1
}

for divisions in [3, 4] {
    let picker = GridPicker(divisions: divisions, enabled: true)
    window.contentView = picker
    picker.frame = NSRect(origin: .zero, size: InterfaceStyle.Panel.pickerSize)
    picker.layoutSubtreeIfNeeded()
    var previews: [GridSelection?] = []
    var applied: [GridSelection] = []
    picker.onPreview = { previews.append($0) }
    picker.onSelect = { applied.append($0) }
    let buttons = picker.subviews.compactMap { $0 as? NSButton }
    let cells = buttons.filter { $0.title.isEmpty }
    var eventNumber = 0

    func event(_ type: NSEvent.EventType, at point: NSPoint) -> NSEvent {
        eventNumber += 1
        return NSEvent.mouseEvent(with: type, location: picker.convert(point, to: nil), modifierFlags: [],
                          timestamp: TimeInterval(eventNumber), windowNumber: window.windowNumber,
                          context: nil, eventNumber: eventNumber,
                          clickCount: 1, pressure: 1)!
    }
    func midpoint(_ view: NSView) -> NSPoint { NSPoint(x: view.frame.midX, y: view.frame.midY) }
    func sendMouse(_ type: NSEvent.EventType, at point: NSPoint) { window.sendEvent(event(type, at: point)) }
    func click(_ button: NSButton) {
        let point = midpoint(button)
        sendMouse(.leftMouseDown, at: point)
        sendMouse(.leftMouseUp, at: point)
    }
    func exerciseControlMouseDown(_ button: NSButton) {
        let point = midpoint(button)
        // NSButton.mouseDown runs a tracking loop, so its local mouse-up must
        // already be queued before the mouse-down is dispatched.
        let mouseDown = event(.leftMouseDown, at: point)
        let mouseUp = event(.leftMouseUp, at: point)
        check(window.contentView?.hitTest(mouseDown.locationInWindow) === button,
              "mouse event targets \(button.title)")
        app.postEvent(mouseUp, atStart: true)
        window.sendEvent(mouseDown)
        let leftover = app.nextEvent(matching: .leftMouseUp, until: Date(), inMode: .eventTracking, dequeue: false)
        check(leftover == nil, "\(button.title) consumes mouse-up through super.mouseDown")
    }
    func keyEvent(_ type: NSEvent.EventType) -> NSEvent {
        NSEvent.keyEvent(with: type, location: .zero, modifierFlags: [], timestamp: 0,
                         windowNumber: window.windowNumber, context: nil,
                         characters: " ", charactersIgnoringModifiers: " ", isARepeat: false, keyCode: 49)!
    }
    func isSelected(_ button: NSButton) -> Bool {
        // Selection is intentionally an implementation detail; reflection lets
        // this black-box executable verify the visible highlight state as well.
        Mirror(reflecting: button).descendant("selected") as? Bool ?? false
    }

    check(cells.count == divisions * divisions, "cell count")
    check(picker.isFlipped, "top-left grid coordinates")
    buttons.forEach { $0.updateTrackingAreas() }
    check(buttons.allSatisfy { button in
        button.trackingAreas.contains {
            ($0.owner as AnyObject?) === button && $0.options.contains(.mouseEnteredAndExited)
        }
    }, "hover tracking areas")
    check(buttons.allSatisfy(\.acceptsFirstResponder), "keyboard focus")
    for (index, button) in buttons.enumerated() {
        let pointInSuperview = picker.convert(midpoint(button), to: picker.superview)
        check(picker.hitTest(pointInSuperview) === button,
              "button hit testing \(button.title.isEmpty ? "cell \(index)" : button.title) at \(button.frame)")
    }

    let first = cells[0]
    let last = cells[cells.count - 1]
    func hoverEvent(_ type: NSEvent.EventType, for button: NSButton) -> NSEvent {
        NSEvent.enterExitEvent(with: type, location: picker.convert(midpoint(button), to: nil), modifierFlags: [],
                              timestamp: 0, windowNumber: window.windowNumber, context: nil,
                              eventNumber: 0, trackingNumber: 0, userData: nil)!
    }
    first.mouseEntered(with: hoverEvent(.mouseEntered, for: first))
    check(previews.last!?.rows == 0...0 && previews.last!?.columns == 0...0, "cell hover preview")
    check(isSelected(first), "hover highlight")
    first.mouseExited(with: hoverEvent(.mouseExited, for: first))
    check(previews.last! == nil && applied.isEmpty, "cell hover exit")

    let rowButton = buttons.first { $0.title == "Row 2" }!
    rowButton.mouseEntered(with: hoverEvent(.mouseEntered, for: rowButton))
    check(previews.last!?.rows == 1...1 && previews.last!?.columns == 0...(divisions - 1), "row hover preview")
    rowButton.mouseExited(with: hoverEvent(.mouseExited, for: rowButton))
    check(previews.last! == nil && applied.isEmpty, "row hover exit")

    let start = cells[1]
    let end = cells[2]
    sendMouse(.leftMouseDown, at: midpoint(start))
    sendMouse(.leftMouseDragged, at: midpoint(end))
    check(applied.isEmpty, "drag does not apply early")
    check(previews.last!?.rows == 0...0 && previews.last!?.columns == 1...2,
          "non-diagonal drag preview \(String(describing: previews.last!))")
    check(cells.enumerated().allSatisfy { isSelected($0.element) == ($0.offset == 1 || $0.offset == 2) },
          "non-diagonal drag highlights")
    sendMouse(.leftMouseUp, at: midpoint(end))
    check(applied.count == 1 && applied[0].rows == 0...0 && applied[0].columns == 1...2,
          "non-diagonal drag applies")

    sendMouse(.leftMouseDown, at: midpoint(last))
    sendMouse(.leftMouseDragged, at: midpoint(first))
    check(previews.last!?.unitRect == CGRect(x: 0, y: 0, width: 1, height: 1), "reverse full-grid preview")
    sendMouse(.leftMouseUp, at: midpoint(first))
    check(applied.count == 2 && applied.last!.unitRect == CGRect(x: 0, y: 0, width: 1, height: 1),
          "reverse full-grid drag applies")
    applied.removeLast()

    sendMouse(.leftMouseDown, at: midpoint(first))
    sendMouse(.leftMouseDragged, at: NSPoint(x: -10, y: -10))
    check(previews.last! == nil, "outside drag clears preview")
    sendMouse(.leftMouseUp, at: NSPoint(x: -10, y: -10))
    check(applied.count == 1, "outside release cancels")

    sendMouse(.leftMouseDown, at: midpoint(first))
    picker.cancelSelection()
    sendMouse(.leftMouseUp, at: midpoint(last))
    check(applied.count == 1 && previews.last! == nil, "explicit cancellation")

    click(first)
    check(applied.count == 2 && applied.last!.rows == 0...0 && applied.last!.columns == 0...0,
          "cell click")

    let columnButton = buttons.first { $0.title == "Col 2" }!
    let all = 0...(divisions - 1)
    let edge = (divisions - 1)...(divisions - 1)
    func checkSelection(_ rows: ClosedRange<Int>, _ columns: ClosedRange<Int>, _ name: String) {
        check(applied.count == 1 && applied[0].rows == rows && applied[0].columns == columns, name)
    }

    applied.removeAll()
    exerciseControlMouseDown(rowButton)
    checkSelection(1...1, all, "Row 2 mouse click")
    applied.removeAll()
    exerciseControlMouseDown(columnButton)
    checkSelection(all, 1...1, "Col 2 mouse click")

    applied.removeAll()
    check(window.makeFirstResponder(rowButton) && window.firstResponder === rowButton, "focus row")
    window.sendEvent(keyEvent(.keyDown))
    window.sendEvent(keyEvent(.keyUp))
    checkSelection(1...1, all, "row keyboard activation")

    applied.removeAll()
    check(window.makeFirstResponder(columnButton) && window.firstResponder === columnButton, "focus column")
    window.sendEvent(keyEvent(.keyDown))
    window.sendEvent(keyEvent(.keyUp))
    checkSelection(all, 1...1, "column keyboard activation")

    applied.removeAll()
    check(window.makeFirstResponder(last) && window.firstResponder === last, "focus cell")
    window.sendEvent(keyEvent(.keyDown))
    window.sendEvent(keyEvent(.keyUp))
    checkSelection(edge, edge, "cell keyboard activation")

    print("PASS \(divisions)×\(divisions): tracking, hit testing, hover/highlight, non-diagonal drag, clicks, keyboard")
}

let disabled = GridPicker(divisions: 3, enabled: false)
check(disabled.subviews.compactMap { $0 as? NSButton }.allSatisfy { !$0.isEnabled }, "disabled picker")
print("Passed \(checkCount) grid interaction checks")
