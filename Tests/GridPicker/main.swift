import AppKit

// Deliver local events directly to an off-screen view. No global input, target
// app, Accessibility permission, or user preference changes are involved.
let app = NSApplication.shared
let window = NSWindow(contentRect: NSRect(origin: .zero, size: InterfaceStyle.Panel.pickerSize),
                      styleMask: .borderless, backing: .buffered, defer: false)
var checks = 0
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
    precondition(cells.count == divisions * divisions)
    func event(_ type: NSEvent.EventType, at point: NSPoint) -> NSEvent {
        NSEvent.mouseEvent(with: type, location: picker.convert(point, to: nil), modifierFlags: [], timestamp: 0,
                          windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
    }
    func midpoint(_ view: NSView) -> NSPoint { NSPoint(x: view.frame.midX, y: view.frame.midY) }
    let first = cells[0], last = cells[cells.count - 1]
    func hoverEvent(_ type: NSEvent.EventType) -> NSEvent {
        NSEvent.enterExitEvent(with: type, location: .zero, modifierFlags: [], timestamp: 0,
                              windowNumber: window.windowNumber, context: nil, eventNumber: 0,
                              trackingNumber: 0, userData: nil)!
    }
    first.mouseEntered(with: hoverEvent(.mouseEntered))
    precondition(previews.last!?.rows == 0...0 && previews.last!?.columns == 0...0)
    first.mouseExited(with: hoverEvent(.mouseExited))
    precondition(previews.last! == nil && applied.isEmpty)
    let rowButton = buttons.first { $0.title == "Row 2" }!
    rowButton.mouseEntered(with: hoverEvent(.mouseEntered))
    precondition(previews.last!?.rows == 1...1 && previews.last!?.columns == 0...(divisions - 1))
    rowButton.mouseExited(with: hoverEvent(.mouseExited))
    precondition(previews.last! == nil && applied.isEmpty)
    checks += 1

    last.mouseDown(with: event(.leftMouseDown, at: midpoint(last)))
    last.mouseDragged(with: event(.leftMouseDragged, at: midpoint(first)))
    precondition(applied.isEmpty)
    precondition(previews.last!?.unitRect == CGRect(x: 0, y: 0, width: 1, height: 1))
    last.mouseUp(with: event(.leftMouseUp, at: midpoint(first)))
    precondition(applied.count == 1 && applied[0].unitRect == CGRect(x: 0, y: 0, width: 1, height: 1))
    checks += 1

    first.mouseDown(with: event(.leftMouseDown, at: midpoint(first)))
    first.mouseDragged(with: event(.leftMouseDragged, at: NSPoint(x: -10, y: -10)))
    precondition(previews.last! == nil)
    first.mouseUp(with: event(.leftMouseUp, at: NSPoint(x: -10, y: -10)))
    precondition(applied.count == 1)
    checks += 1

    first.mouseDown(with: event(.leftMouseDown, at: midpoint(first)))
    picker.cancelSelection()
    first.mouseUp(with: event(.leftMouseUp, at: midpoint(last)))
    precondition(applied.count == 1 && previews.last! == nil)
    checks += 1

    first.mouseDown(with: event(.leftMouseDown, at: midpoint(first)))
    first.mouseUp(with: event(.leftMouseUp, at: midpoint(first)))
    precondition(applied.count == 2 && applied.last!.rows == 0...0 && applied.last!.columns == 0...0)
    checks += 1

    buttons.first { $0.title == "Row 2" }!.performClick(nil)
    precondition(applied.last!.rows == 1...1 && applied.last!.columns == 0...(divisions - 1))
    buttons.first { $0.title == "Col 2" }!.performClick(nil)
    precondition(applied.last!.rows == 0...(divisions - 1) && applied.last!.columns == 1...1)
    last.performClick(nil)
    precondition(applied.last!.rows == (divisions - 1)...(divisions - 1))
    precondition(applied.last!.columns == (divisions - 1)...(divisions - 1))
    checks += 1
    print("PASS \(divisions)×\(divisions): hover, drag preview/release, outside release, cancellation, click, row/column/keyboard activation")
}
let disabled = GridPicker(divisions: 3, enabled: false)
precondition(disabled.subviews.compactMap { $0 as? NSButton }.allSatisfy { !$0.isEnabled })
print("Passed \(checks + 1) grid interaction checks")
