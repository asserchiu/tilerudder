import Foundation

enum Action: String, CaseIterable, Codable {
    case left, right, up, down, upperLeft, upperRight, lowerLeft, lowerRight
    case maximize, center, previousMonitor, nextMonitor, undo, panel

    var title: String {
        switch self {
        case .left: return "Left Half"
        case .right: return "Right Half"
        case .up: return "Top Half"
        case .down: return "Bottom Half"
        case .upperLeft: return "Top Left"
        case .upperRight: return "Top Right"
        case .lowerLeft: return "Bottom Left"
        case .lowerRight: return "Bottom Right"
        case .maximize: return "Maximize"
        case .center: return "Center"
        case .previousMonitor: return "Previous Display"
        case .nextMonitor: return "Next Display"
        case .undo: return "Undo"
        case .panel: return "Layout Panel"
        }
    }

    // Unit rectangles use Accessibility's top-left coordinate system.
    var unitRect: CGRect? {
        switch self {
        case .left: return CGRect(x: 0, y: 0, width: 0.5, height: 1)
        case .right: return CGRect(x: 0.5, y: 0, width: 0.5, height: 1)
        case .up: return CGRect(x: 0, y: 0, width: 1, height: 0.5)
        case .down: return CGRect(x: 0, y: 0.5, width: 1, height: 0.5)
        case .upperLeft: return CGRect(x: 0, y: 0, width: 0.5, height: 0.5)
        case .upperRight: return CGRect(x: 0.5, y: 0, width: 0.5, height: 0.5)
        case .lowerLeft: return CGRect(x: 0, y: 0.5, width: 0.5, height: 0.5)
        case .lowerRight: return CGRect(x: 0.5, y: 0.5, width: 0.5, height: 0.5)
        case .maximize: return CGRect(x: 0, y: 0, width: 1, height: 1)
        default: return nil
        }
    }
}

struct CenterPreset: Codable, Equatable {
    static func sortedForDisplay(_ presets: [CenterPreset]) -> [CenterPreset] {
        presets.enumerated().sorted { a, b in
            if a.element.relative != b.element.relative { return !a.element.relative }
            if a.element.width != b.element.width { return a.element.width < b.element.width }
            if a.element.height != b.element.height { return a.element.height < b.element.height }
            return a.offset < b.offset
        }.map(\.element)
    }

    var name: String
    var width: Double
    var height: Double
    var relative: Bool

    static let standard = CenterPreset(name: "1280 × 800", width: 1280, height: 800, relative: false)
    static let defaults: [CenterPreset] = [standard,
        CenterPreset(name: "75% of display", width: 75, height: 75, relative: true),
        CenterPreset(name: "90% of display", width: 90, height: 90, relative: true)]

    var isValid: Bool {
        width.isFinite && height.isFinite && width > 0 && height > 0 &&
            (!relative || (width <= 100 && height <= 100))
    }
}

struct GridSelection: Equatable {
    let divisions: Int
    let rows: ClosedRange<Int>
    let columns: ClosedRange<Int>

    init?(divisions: Int, startRow: Int, startColumn: Int, endRow: Int, endColumn: Int) {
        guard [3, 4].contains(divisions),
              [startRow, startColumn, endRow, endColumn].allSatisfy({ (0..<divisions).contains($0) }) else { return nil }
        self.divisions = divisions
        rows = min(startRow, endRow)...max(startRow, endRow)
        columns = min(startColumn, endColumn)...max(startColumn, endColumn)
    }

    var unitRect: CGRect {
        // Derive the far edge from its index, rather than accumulating cell widths.
        // Both sides of a shared boundary must round to the same display coordinate.
        let x = CGFloat(columns.lowerBound) / CGFloat(divisions)
        let y = CGFloat(rows.lowerBound) / CGFloat(divisions)
        return CGRect(x: x, y: y,
                      width: CGFloat(columns.upperBound + 1) / CGFloat(divisions) - x,
                      height: CGFloat(rows.upperBound + 1) / CGFloat(divisions) - y)
    }

    var summary: String { "\(columns.count)/\(divisions) width × \(rows.count)/\(divisions) height" }
}

enum Layout {
    static func matches(_ actual: CGRect, _ desired: CGRect, tolerance: CGFloat = 2) -> Bool {
        abs(actual.minX - desired.minX) <= tolerance && abs(actual.minY - desired.minY) <= tolerance &&
        abs(actual.width - desired.width) <= tolerance && abs(actual.height - desired.height) <= tolerance
    }

    static func frame(for action: Action, in bounds: CGRect, preset: CenterPreset) -> CGRect? {
        if let unit = action.unitRect {
            return frame(forUnitRect: unit, in: bounds)
        }
        guard action == .center, preset.isValid else { return nil }
        let width = min(bounds.width, preset.relative ? bounds.width * preset.width / 100 : preset.width)
        let height = min(bounds.height, preset.relative ? bounds.height * preset.height / 100 : preset.height)
        return constrain(CGRect(x: (bounds.midX - width / 2).rounded(), y: (bounds.midY - height / 2).rounded(),
                                width: width.rounded(), height: height.rounded()), to: bounds)
    }

    static func frame(forUnitRect unit: CGRect, in bounds: CGRect) -> CGRect {
        let x = (bounds.width * unit.minX).rounded()
        let y = (bounds.height * unit.minY).rounded()
        let endX = (bounds.width * unit.maxX).rounded()
        let endY = (bounds.height * unit.maxY).rounded()
        return CGRect(x: bounds.minX + x, y: bounds.minY + y, width: endX - x, height: endY - y)
    }

    static func transfer(_ frame: CGRect, from source: CGRect, to destination: CGRect) -> CGRect {
        guard source.width > 0, source.height > 0 else { return destination }
        let transferred = CGRect(
            x: destination.minX + (frame.minX - source.minX) / source.width * destination.width,
            y: destination.minY + (frame.minY - source.minY) / source.height * destination.height,
            width: frame.width / source.width * destination.width,
            height: frame.height / source.height * destination.height)
        return constrain(transferred, to: destination)
    }

    static func constrain(_ frame: CGRect, to bounds: CGRect) -> CGRect {
        let width = min(frame.width, bounds.width)
        let height = min(frame.height, bounds.height)
        return CGRect(x: min(max(frame.minX, bounds.minX), bounds.maxX - width),
                      y: min(max(frame.minY, bounds.minY), bounds.maxY - height),
                      width: width, height: height)
    }

    static func cocoaToAX(_ rect: CGRect, primaryTop: CGFloat) -> CGRect {
        CGRect(x: rect.minX, y: primaryTop - rect.maxY, width: rect.width, height: rect.height)
    }

    static func closestScreen(to frame: CGRect, screens: [CGRect]) -> Int? {
        guard !screens.isEmpty else { return nil }
        let areas = screens.map { screen -> CGFloat in
            let intersection = screen.intersection(frame)
            return intersection.isNull ? 0 : intersection.width * intersection.height
        }
        if let best = areas.indices.max(by: { areas[$0] < areas[$1] }), areas[best] > 0 { return best }
        return screens.indices.min {
            hypot(screens[$0].midX - frame.midX, screens[$0].midY - frame.midY) <
            hypot(screens[$1].midX - frame.midX, screens[$1].midY - frame.midY)
        }
    }
}
