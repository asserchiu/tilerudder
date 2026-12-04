import AppKit

// Shared layout values live here; drawing-specific geometry stays with its view.
enum InterfaceStyle {
    static let compactGap: CGFloat = 8
    static let controlGap: CGFloat = 10
    static let sectionGap: CGFloat = 16
    static let detailFont = NSFont.systemFont(ofSize: 12)
    static let headingSize: CGFloat = 20
    static let sectionHeadingSize: CGFloat = 14

    enum Preferences {
        static let windowWidth: CGFloat = 640
        static let contentWidth: CGFloat = 530
        static let outerHorizontal: CGFloat = 20
        static let outerTop: CGFloat = 18
        static let pageHorizontal: CGFloat = 24
        static let pageTop: CGFloat = 24
        static let pageBottom: CGFloat = 20
        static let footerGap: CGFloat = 12
        static let footerHeight: CGFloat = 34
        static let footerBottom: CGFloat = 12
        static let footerHorizontal: CGFloat = 30
        static let fieldWidth: CGFloat = 130
        static let fieldGap: CGFloat = 5
        static let rowHeight: CGFloat = 26
        static let tableCellSpacing = NSSize(width: 6, height: 2)
        static let visiblePresetRows: CGFloat = 5
        static let tableHeaderAndBorder: CGFloat = 24
        static let presetSizeColumn: CGFloat = 320
        static let presetUnitColumn: CGFloat = 180
        static let shortcutColumnGap: CGFloat = 12
        static let shortcutLabelWidth: CGFloat = 116
        static let shortcutButtonWidth: CGFloat = 124

        static var presetListHeight: CGFloat {
            visiblePresetRows * (rowHeight + tableCellSpacing.height) + tableHeaderAndBorder
        }

        static func windowHeight(content: CGFloat, tabBezel: CGFloat) -> CGFloat {
            ceil(content + pageTop + pageBottom + tabBezel + outerTop + footerGap + footerHeight + footerBottom)
        }
    }

    enum Panel {
        static let size = NSSize(width: 540, height: 550)
        static let pickerSize = NSSize(width: 482, height: 278)
        static let tileSize = NSSize(width: 154, height: 86)
        static let diagramSize = NSSize(width: 64, height: 40)
        static let insets = NSEdgeInsets(top: 18, left: 20, bottom: 18, right: 20)
        static let sectionGap: CGFloat = 14
        static let hintWidth: CGFloat = 490
    }
}
