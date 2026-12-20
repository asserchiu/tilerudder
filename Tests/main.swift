import Foundation

struct CheckFailure: Error { let message: String }
func XCTAssertEqual<T: Equatable>(_ actual: T, _ expected: T, file: StaticString = #file, line: UInt = #line) {
    precondition(actual == expected, "Expected \(expected), got \(actual)", file: file, line: line)
}
func XCTAssertFalse(_ value: Bool) { precondition(!value) }
func XCTAssertNil<T>(_ value: T?) { precondition(value == nil) }
func XCTUnwrap<T>(_ value: T?) throws -> T {
    guard let value = value else { throw CheckFailure(message: "Unexpected nil") }; return value
}

// Keep writes in memory because a failed precondition skips deferred cleanup.
final class MemoryDefaults: UserDefaults {
    private var values: [String: Any] = [:]
    override func set(_ value: Any?, forKey key: String) { values[key] = value }
    override func data(forKey key: String) -> Data? { values[key] as? Data }
}

final class LayoutTests {
    func testGridSelectionNormalizesReverseDrag() throws {
        let forward = try XCTUnwrap(GridSelection(divisions: 3, startRow: 0, startColumn: 1, endRow: 2, endColumn: 2))
        let reverse = try XCTUnwrap(GridSelection(divisions: 3, startRow: 2, startColumn: 2, endRow: 0, endColumn: 1))
        XCTAssertEqual(forward, reverse)
        XCTAssertEqual(forward.rows, 0...2)
        XCTAssertEqual(forward.columns, 1...2)
        XCTAssertEqual(Layout.frame(forUnitRect: reverse.unitRect, in: CGRect(x: -900, y: -300, width: 900, height: 600)),
                       CGRect(x: -600, y: -300, width: 600, height: 600))
    }

    func testGridCellsTileOddDisplayWithoutGaps() throws {
        let bounds = CGRect(x: -1511, y: -977, width: 1511, height: 977)
        for divisions in [3, 4] {
            var totalArea: CGFloat = 0
            var previousRowEnd = bounds.minY
            for row in 0..<divisions {
                var previousColumnEnd = bounds.minX
                for column in 0..<divisions {
                    let cell = try XCTUnwrap(GridSelection(divisions: divisions, startRow: row, startColumn: column,
                                                          endRow: row, endColumn: column))
                    let frame = Layout.frame(forUnitRect: cell.unitRect, in: bounds)
                    XCTAssertEqual(frame.minX, previousColumnEnd)
                    XCTAssertEqual(frame.minY, previousRowEnd)
                    previousColumnEnd = frame.maxX
                    totalArea += frame.width * frame.height
                    if column == divisions - 1 {
                        XCTAssertEqual(frame.maxX, bounds.maxX)
                        previousRowEnd = frame.maxY
                    }
                }
            }
            XCTAssertEqual(previousRowEnd, bounds.maxY)
            XCTAssertEqual(totalArea, bounds.width * bounds.height)
            let full = try XCTUnwrap(GridSelection(divisions: divisions, startRow: 0, startColumn: 0,
                                                  endRow: divisions - 1, endColumn: divisions - 1))
            XCTAssertEqual(Layout.frame(forUnitRect: full.unitRect, in: bounds), bounds)
        }
    }

    func testGridRowsColumnsAndRectangleMatchCellUnion() throws {
        let bounds = CGRect(x: -1511, y: 25, width: 1511, height: 977)
        for divisions in [3, 4] {
            // Exhaust every rectangular selection, including single cells, rows and columns.
            for top in 0..<divisions { for left in 0..<divisions {
                for bottom in top..<divisions { for right in left..<divisions {
                    let selection = try XCTUnwrap(GridSelection(divisions: divisions, startRow: top, startColumn: left,
                                                               endRow: bottom, endColumn: right))
                    var union = CGRect.null
                    for row in top...bottom { for column in left...right {
                        let cell = try XCTUnwrap(GridSelection(divisions: divisions, startRow: row, startColumn: column,
                                                              endRow: row, endColumn: column))
                        union = union.union(Layout.frame(forUnitRect: cell.unitRect, in: bounds))
                    } }
                    XCTAssertEqual(Layout.frame(forUnitRect: selection.unitRect, in: bounds), union)
                } }
            } }
        }
    }

    func testInvalidGridSelectionIsRejected() {
        XCTAssertNil(GridSelection(divisions: 0, startRow: 0, startColumn: 0, endRow: 1, endColumn: 1))
        XCTAssertNil(GridSelection(divisions: 2, startRow: 0, startColumn: 0, endRow: 1, endColumn: 1))
        XCTAssertNil(GridSelection(divisions: 3, startRow: -1, startColumn: 0, endRow: 0, endColumn: 0))
        XCTAssertNil(GridSelection(divisions: 4, startRow: 0, startColumn: 0, endRow: 4, endColumn: 0))
        XCTAssertNil(GridSelection(divisions: 3, startRow: 0, startColumn: -1, endRow: 0, endColumn: 0))
        XCTAssertNil(GridSelection(divisions: 4, startRow: 0, startColumn: 0, endRow: 0, endColumn: 4))
    }

    func testPresetSortGroupsUnitsThenNumericWidthAndHeight() {
        let inputs = [
            CenterPreset(name: "percent90", width: 90, height: 90, relative: true),
            CenterPreset(name: "wide", width: 1280, height: 720, relative: false),
            CenterPreset(name: "tall", width: 1000, height: 900, relative: false),
            CenterPreset(name: "percent75tall", width: 75, height: 90, relative: true),
            CenterPreset(name: "short", width: 1000, height: 700, relative: false),
            CenterPreset(name: "percent75", width: 75, height: 75, relative: true),
            CenterPreset(name: "same-size", width: 1000, height: 700, relative: false)
        ]
        XCTAssertEqual(CenterPreset.sortedForDisplay(inputs).map(\.name),
                       ["short", "same-size", "tall", "wide", "percent75", "percent75tall", "percent90"])
        XCTAssertEqual(CenterPreset.sortedForDisplay([]), [])
    }
    func testReturnAndKeypadEnterLabelsMatchMenuBindings() {
        let modifiers = Shortcut.defaults(for: .maximize).modifiers
        let mainReturn = Shortcut(keyCode: 36, modifiers: modifiers)
        XCTAssertEqual(mainReturn.display, "⌃⌥⌘Return")
        XCTAssertEqual(mainReturn.menuKeyEquivalent, "\r")
        let keypadEnter = Shortcut(keyCode: 76, modifiers: modifiers)
        XCTAssertEqual(keypadEnter.display, "⌃⌥⌘Enter")
        XCTAssertEqual(keypadEnter.menuKeyEquivalent, "\u{3}")
    }
    func testCompletionRequiresBothPositionAndSize() {
        let desired = CGRect(x: 260, y: 165, width: 1280, height: 800)
        XCTAssertEqual(Layout.matches(desired, desired), true)
        for axis in [\CGRect.origin.x, \.origin.y, \.size.width, \.size.height] {
            for (offset, expected) in [(-3, false), (-2, true), (2, true), (3, false)] {
                var actual = desired
                actual[keyPath: axis] += CGFloat(offset)
                precondition(Layout.matches(actual, desired) == expected,
                             "Unexpected match result for \(actual) against \(desired)")
            }
        }
    }
    func testHalvesCoverOddWidthWithoutGapOrOverlap() throws {
        let screen = CGRect(x: -1511, y: 25, width: 1511, height: 977)
        let left = try XCTUnwrap(Layout.frame(for: .left, in: screen, preset: .standard))
        let right = try XCTUnwrap(Layout.frame(for: .right, in: screen, preset: .standard))
        XCTAssertEqual(left.maxX, right.minX)
        XCTAssertEqual(left.union(right), screen)
        XCTAssertEqual(left.height, screen.height)
    }

    func testEveryActionHasExpectedFrame() {
        let screen = CGRect(x: 100, y: 200, width: 1000, height: 800)
        let expected: [(Action, CGRect?)] = [
            (.left, CGRect(x: 100, y: 200, width: 500, height: 800)),
            (.right, CGRect(x: 600, y: 200, width: 500, height: 800)),
            (.up, CGRect(x: 100, y: 200, width: 1000, height: 400)),
            (.down, CGRect(x: 100, y: 600, width: 1000, height: 400)),
            (.upperLeft, CGRect(x: 100, y: 200, width: 500, height: 400)),
            (.upperRight, CGRect(x: 600, y: 200, width: 500, height: 400)),
            (.lowerLeft, CGRect(x: 100, y: 600, width: 500, height: 400)),
            (.lowerRight, CGRect(x: 600, y: 600, width: 500, height: 400)),
            (.maximize, CGRect(x: 100, y: 200, width: 1000, height: 800)),
            (.center, CGRect(x: 100, y: 200, width: 1000, height: 800)),
            (.previousMonitor, nil), (.nextMonitor, nil), (.undo, nil), (.panel, nil)
        ]
        XCTAssertEqual(expected.map(\.0), Action.allCases)
        for (action, frame) in expected {
            XCTAssertEqual(Layout.frame(for: action, in: screen, preset: .standard), frame)
        }
    }

    func testCenterDefaultsAndSmallDisplayClamp() {
        XCTAssertEqual(Layout.frame(for: .center, in: CGRect(x: 0, y: 25, width: 1920, height: 1055), preset: .standard),
                       CGRect(x: 320, y: 153, width: 1280, height: 800))
        let small = CGRect(x: 100, y: 50, width: 1024, height: 700)
        XCTAssertEqual(Layout.frame(for: .center, in: small, preset: .standard), small)
    }

    func testRelativeCenter() {
        let preset = CenterPreset(name: "50% × 90%", width: 50, height: 90, relative: true)
        XCTAssertEqual(Layout.frame(for: .center, in: CGRect(x: 0, y: 0, width: 1600, height: 1000), preset: preset),
                       CGRect(x: 400, y: 50, width: 800, height: 900))
    }

    func testMonitorTransferPreservesNormalizedGeometry() {
        let source = CGRect(x: 100, y: 200, width: 1000, height: 800)
        let target = CGRect(x: -500, y: -300, width: 2000, height: 1200)
        let frame = CGRect(x: 350, y: 400, width: 200, height: 200)
        XCTAssertEqual(Layout.transfer(frame, from: source, to: target),
                       CGRect(x: 0, y: 0, width: 400, height: 300))
    }

    func testTransferClampsOffScreenWindow() {
        let source = CGRect(x: 0, y: 0, width: 1920, height: 1080)
        let target = CGRect(x: 1920, y: 0, width: 1280, height: 720)
        let actual = Layout.transfer(CGRect(x: -500, y: -500, width: 3000, height: 2000), from: source, to: target)
        XCTAssertEqual(actual, target)
        let bounds = CGRect(x: 0, y: 0, width: 1000, height: 1000)
        XCTAssertEqual(Layout.constrain(CGRect(x: 900, y: 900, width: 500, height: 500), to: bounds),
                       CGRect(x: 500, y: 500, width: 500, height: 500))
    }

    func testCoordinateConversionIsReversibleForUpperMonitor() {
        let cocoa = CGRect(x: -500, y: 1100, width: 1200, height: 800)
        let ax = Layout.cocoaToAX(cocoa, primaryTop: 1080)
        XCTAssertEqual(ax, CGRect(x: -500, y: -820, width: 1200, height: 800))
        XCTAssertEqual(Layout.cocoaToAX(ax, primaryTop: 1080), cocoa)
    }

    func testSourceDisplayUsesLargestIntersectionAndNearestFallback() {
        let screens = [CGRect(x: 0, y: 0, width: 1000, height: 1000),
                       CGRect(x: 1000, y: 0, width: 3000, height: 1000)]
        // The window center is nearer display 0, but most of its area is on display 1.
        XCTAssertEqual(Layout.closestScreen(to: CGRect(x: 900, y: 100, width: 1000, height: 500), screens: screens), 1)
        XCTAssertEqual(Layout.closestScreen(to: CGRect(x: 5000, y: 100, width: 300, height: 300), screens: screens), 1)
        XCTAssertEqual(Layout.closestScreen(to: CGRect(x: 300, y: 100, width: 900, height: 500), screens: screens), 0)
        XCTAssertEqual(Layout.closestScreen(to: CGRect(x: -500, y: 100, width: 300, height: 300), screens: screens), 0)
        XCTAssertNil(Layout.closestScreen(to: .zero, screens: []))
    }

    func testInvalidPresetIsRejected() {
        XCTAssertFalse(CenterPreset(name: "infinite width", width: .infinity, height: 800, relative: false).isValid)
        XCTAssertFalse(CenterPreset(name: "infinite height", width: 1280, height: .infinity, relative: false).isValid)
        XCTAssertFalse(CenterPreset(name: "zero width", width: 0, height: 800, relative: false).isValid)
        XCTAssertFalse(CenterPreset(name: "zero height", width: 1280, height: 0, relative: false).isValid)
        XCTAssertFalse(CenterPreset(name: "wide percent", width: 101, height: 75, relative: true).isValid)
        XCTAssertFalse(CenterPreset(name: "tall percent", width: 50, height: 101, relative: true).isValid)
        XCTAssertNil(Layout.frame(for: .center, in: CGRect(x: 0, y: 0, width: 1000, height: 1000),
                                  preset: CenterPreset(name: "negative width", width: -1, height: 800, relative: false)))
    }

    func testEveryActionHasExpectedDefaultShortcut() {
        let expected: [(Action, String)] = [
            (.left, "⌃⌥⌘←"), (.right, "⌃⌥⌘→"), (.up, "⌃⌥⌘↑"), (.down, "⌃⌥⌘↓"),
            (.upperLeft, "⌃⌥⌘U"), (.upperRight, "⌃⌥⌘I"),
            (.lowerLeft, "⌃⌥⌘J"), (.lowerRight, "⌃⌥⌘K"),
            (.maximize, "⌃⌥⌘M"), (.center, "⌃⌥⌘C"),
            (.previousMonitor, "⌃⌥←"), (.nextMonitor, "⌃⌥→"),
            (.undo, "⌃⌥⌘/"), (.panel, "⌃⌥⌘Space")
        ]
        XCTAssertEqual(expected.map(\.0), Action.allCases)
        for (action, display) in expected { XCTAssertEqual(Shortcut.defaults(for: action).display, display) }
        let shortcuts = expected.map { Shortcut.defaults(for: $0.0) }
        XCTAssertEqual(Set(shortcuts.map { "\($0.keyCode):\($0.modifiers)" }).count, Action.allCases.count)
    }

    func testShortcutPauseAndSettingsPersistence() throws {
        let now = Date(timeIntervalSince1970: 1000)
        var availability = ShortcutAvailability()
        XCTAssertEqual(availability.allowsShortcuts(at: now), true)
        availability.pauseUntil = now.addingTimeInterval(30)
        XCTAssertEqual(availability.remainingSeconds(at: now.addingTimeInterval(0.1)), 30)
        XCTAssertFalse(availability.allowsShortcuts(at: now.addingTimeInterval(29.9)))
        XCTAssertEqual(availability.allowsShortcuts(at: now.addingTimeInterval(30)), true)
        XCTAssertEqual(availability.allowsShortcuts(at: now.addingTimeInterval(60)), true)
        XCTAssertEqual(availability.remainingSeconds(at: now.addingTimeInterval(60)), 0)
        XCTAssertFalse(availability.allowsShortcuts(at: now.addingTimeInterval(60), recording: true))
        availability.disabled = true
        XCTAssertFalse(availability.allowsShortcuts(at: now.addingTimeInterval(60)))
        let decoded = try JSONDecoder().decode(ShortcutAvailability.self, from: JSONEncoder().encode(availability))
        XCTAssertEqual(decoded.disabled, availability.disabled)
        XCTAssertEqual(decoded.pauseUntil, availability.pauseUntil)

        let defaults = MemoryDefaults()
        let written = Settings(defaults: defaults)
        written.shortcutAvailability.disabled = true
        written.shortcutAvailability.pauseUntil = now.addingTimeInterval(123)
        written.center = CenterPreset(name: "Custom center", width: 640, height: 480, relative: false)
        written.presets = [CenterPreset(name: "Half wide", width: 50, height: 90, relative: true),
                           CenterPreset(name: "Fixed", width: 900, height: 700, relative: false)]
        written.shortcuts = [Action.up.rawValue: Shortcut(keyCode: 12, modifiers: 345),
                             Action.panel.rawValue: Shortcut(keyCode: 13, modifiers: 678)]

        let restored = Settings(defaults: defaults)
        XCTAssertEqual(restored.shortcutAvailability.disabled, true)
        XCTAssertEqual(restored.shortcutAvailability.pauseUntil, now.addingTimeInterval(123))
        XCTAssertEqual(restored.center, written.center)
        XCTAssertEqual(restored.presets, written.presets)
        XCTAssertEqual(restored.shortcuts, written.shortcuts)
    }
}

let tests = LayoutTests()
let testCases: [(String, () throws -> Void)] = [
    ("testGridSelectionNormalizesReverseDrag", tests.testGridSelectionNormalizesReverseDrag),
    ("testGridCellsTileOddDisplayWithoutGaps", tests.testGridCellsTileOddDisplayWithoutGaps),
    ("testGridRowsColumnsAndRectangleMatchCellUnion", tests.testGridRowsColumnsAndRectangleMatchCellUnion),
    ("testInvalidGridSelectionIsRejected", tests.testInvalidGridSelectionIsRejected),
    ("testPresetSortGroupsUnitsThenNumericWidthAndHeight", tests.testPresetSortGroupsUnitsThenNumericWidthAndHeight),
    ("testReturnAndKeypadEnterLabelsMatchMenuBindings", tests.testReturnAndKeypadEnterLabelsMatchMenuBindings),
    ("testCompletionRequiresBothPositionAndSize", tests.testCompletionRequiresBothPositionAndSize),
    ("testHalvesCoverOddWidthWithoutGapOrOverlap", tests.testHalvesCoverOddWidthWithoutGapOrOverlap),
    ("testEveryActionHasExpectedFrame", tests.testEveryActionHasExpectedFrame),
    ("testCenterDefaultsAndSmallDisplayClamp", tests.testCenterDefaultsAndSmallDisplayClamp),
    ("testRelativeCenter", tests.testRelativeCenter),
    ("testMonitorTransferPreservesNormalizedGeometry", tests.testMonitorTransferPreservesNormalizedGeometry),
    ("testTransferClampsOffScreenWindow", tests.testTransferClampsOffScreenWindow),
    ("testCoordinateConversionIsReversibleForUpperMonitor", tests.testCoordinateConversionIsReversibleForUpperMonitor),
    ("testSourceDisplayUsesLargestIntersectionAndNearestFallback", tests.testSourceDisplayUsesLargestIntersectionAndNearestFallback),
    ("testInvalidPresetIsRejected", tests.testInvalidPresetIsRejected),
    ("testEveryActionHasExpectedDefaultShortcut", tests.testEveryActionHasExpectedDefaultShortcut),
    ("testShortcutPauseAndSettingsPersistence", tests.testShortcutPauseAndSettingsPersistence)
]
for (name, test) in testCases {
    try test()
    print("PASS \(name)")
}
print("Passed \(testCases.count) logic checks")
