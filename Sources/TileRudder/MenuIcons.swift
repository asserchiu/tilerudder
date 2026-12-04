import AppKit

extension Action {
    var menuImage: NSImage? {
        if let unit = unitRect ?? (self == .center ? CGRect(x: 0.2, y: 0.2, width: 0.6, height: 0.6) : nil) {
            let image = NSImage(size: NSSize(width: 20, height: 16), flipped: false) { bounds in
                let screen = bounds.insetBy(dx: 1.5, dy: 2.5)
                NSColor.black.setStroke()
                let outline = NSBezierPath(roundedRect: screen, xRadius: 2, yRadius: 2)
                outline.lineWidth = 1
                outline.stroke()
                let fill = CGRect(x: screen.minX + unit.minX * screen.width,
                                  y: screen.minY + (1 - unit.maxY) * screen.height,
                                  width: unit.width * screen.width, height: unit.height * screen.height).insetBy(dx: 1, dy: 1)
                NSColor.black.setFill()
                NSBezierPath(roundedRect: fill, xRadius: 0.5, yRadius: 0.5).fill()
                return true
            }
            image.isTemplate = true
            return image
        }
        let symbol: String
        switch self {
        case .panel: symbol = "rectangle.split.2x2"
        case .previousMonitor: symbol = "arrow.left.to.line"
        case .nextMonitor: symbol = "arrow.right.to.line"
        case .undo: symbol = "arrow.uturn.backward"
        default: return nil
        }
        return NSImage(systemSymbolName: symbol, accessibilityDescription: title)
    }
}
