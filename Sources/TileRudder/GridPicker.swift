import AppKit

private final class GridButton: HoverButton {
    var activate: (() -> Void)?
    var drag: ((NSEvent) -> Void)?
    var begin: ((NSEvent) -> Void)?
    var end: ((NSEvent) -> Void)?
    var isGridCell = false
    var selected = false { didSet { needsDisplay = true } }

    init(title: String) {
        super.init(frame: .zero)
        self.title = title
        // Rounded push buttons reserve cap insets that clip short row labels.
        // A scalable bezel also makes the full row/column target visibly clickable.
        bezelStyle = .regularSquare
        target = self
        action = #selector(pressed)
        font = .systemFont(ofSize: 11)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func mouseEntered(with event: NSEvent) {
        if isEnabled { super.mouseEntered(with: event) }
    }
    override func mouseDown(with event: NSEvent) {
        guard isEnabled else { return }
        if isGridCell { begin?(event) } else { super.mouseDown(with: event) }
    }
    override func mouseDragged(with event: NSEvent) {
        if isGridCell { drag?(event) } else { super.mouseDragged(with: event) }
    }
    override func mouseUp(with event: NSEvent) {
        if isGridCell { end?(event) } else { super.mouseUp(with: event) }
    }
    @objc private func pressed() { if isEnabled { activate?() } }

    override func draw(_ dirtyRect: NSRect) {
        guard isGridCell else { super.draw(dirtyRect); return }
        let shape = NSBezierPath(roundedRect: bounds.insetBy(dx: 1, dy: 1), xRadius: 4, yRadius: 4)
        (selected ? NSColor.controlAccentColor.withAlphaComponent(0.25) : NSColor.quaternaryLabelColor).setFill()
        shape.fill()
        (selected ? NSColor.controlAccentColor : NSColor.separatorColor).setStroke()
        shape.lineWidth = selected ? 2 : 1
        shape.stroke()
    }
}

final class GridPicker: NSView {
    let divisions: Int
    var onPreview: ((GridSelection?) -> Void)?
    var onSelect: ((GridSelection) -> Void)?
    private var cells: [GridButton] = []
    private var rowButtons: [GridButton] = []
    private var columnButtons: [GridButton] = []
    private var anchor: (row: Int, column: Int)?
    override var isFlipped: Bool { true }

    init(divisions: Int, enabled: Bool) {
        self.divisions = divisions
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        widthAnchor.constraint(equalToConstant: InterfaceStyle.Panel.pickerSize.width).isActive = true
        heightAnchor.constraint(equalToConstant: InterfaceStyle.Panel.pickerSize.height).isActive = true
        setAccessibilityElement(false)
        for index in 0..<divisions {
            let row = makeButton(title: "Row \(index + 1)", enabled: enabled,
                                 selection: selection(index, 0, index, divisions - 1))
            row.setAccessibilityLabel("Select entire row \(index + 1)")
            rowButtons.append(row)
            let column = makeButton(title: "Col \(index + 1)", enabled: enabled,
                                    selection: selection(0, index, divisions - 1, index))
            column.setAccessibilityLabel("Select entire column \(index + 1)")
            columnButtons.append(column)
        }
        for row in 0..<divisions {
            for column in 0..<divisions {
                let cell = makeButton(title: "", enabled: enabled, selection: selection(row, column, row, column))
                cell.isGridCell = true
                cell.setAccessibilityLabel("Row \(row + 1), column \(column + 1)")
                cell.begin = { [weak self] event in self?.beginDrag(event) }
                cell.drag = { [weak self] event in self?.updateDrag(event) }
                cell.end = { [weak self] event in self?.endDrag(event) }
                cells.append(cell)
            }
        }
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private var gridRect: CGRect {
        CGRect(x: 58, y: 36, width: bounds.width - 58, height: bounds.height - 36)
    }

    override func layout() {
        super.layout()
        let grid = gridRect
        let width = grid.width / CGFloat(divisions), height = grid.height / CGFloat(divisions)
        for index in 0..<divisions {
            rowButtons[index].frame = CGRect(x: 0, y: grid.minY + CGFloat(index) * height + 2, width: 52, height: height - 4)
            columnButtons[index].frame = CGRect(x: grid.minX + CGFloat(index) * width + 2, y: 0, width: width - 4, height: 30)
        }
        for (index, cell) in cells.enumerated() {
            cell.frame = CGRect(x: grid.minX + CGFloat(index % divisions) * width,
                                y: grid.minY + CGFloat(index / divisions) * height,
                                width: width, height: height).insetBy(dx: 2, dy: 2)
        }
    }

    func cancelSelection() {
        anchor = nil
        preview(nil)
    }

    private func selection(_ row: Int, _ column: Int, _ endRow: Int, _ endColumn: Int) -> GridSelection {
        // All indices originate from the fixed grid, including whole-row/column controls.
        GridSelection(divisions: divisions, startRow: row, startColumn: column, endRow: endRow, endColumn: endColumn)!
    }

    private func makeButton(title: String, enabled: Bool, selection: GridSelection) -> GridButton {
        let button = GridButton(title: title)
        button.isEnabled = enabled
        button.hover = { [weak self] entered in
            guard let self = self, self.anchor == nil else { return }
            self.preview(entered ? selection : nil)
        }
        button.activate = { [weak self] in self?.onSelect?(selection) }
        addSubview(button)
        return button
    }

    private func cell(at event: NSEvent) -> (row: Int, column: Int)? {
        let point = convert(event.locationInWindow, from: nil)
        let grid = gridRect
        guard point.x >= grid.minX, point.x < grid.maxX, point.y >= grid.minY, point.y < grid.maxY else { return nil }
        return (Int((point.y - grid.minY) / grid.height * CGFloat(divisions)),
                Int((point.x - grid.minX) / grid.width * CGFloat(divisions)))
    }

    private func beginDrag(_ event: NSEvent) {
        anchor = cell(at: event)
        updateDrag(event)
    }

    private func updateDrag(_ event: NSEvent) {
        guard let anchor = anchor else { return }
        guard let cell = cell(at: event) else { preview(nil); return }
        preview(selection(anchor.row, anchor.column, cell.row, cell.column))
    }

    private func endDrag(_ event: NSEvent) {
        guard let anchor = anchor else { return }
        self.anchor = nil
        guard let cell = cell(at: event) else { preview(nil); return }
        onSelect?(selection(anchor.row, anchor.column, cell.row, cell.column))
    }

    private func preview(_ selection: GridSelection?) {
        for (index, cell) in cells.enumerated() {
            cell.selected = selection.map { $0.rows.contains(index / divisions) && $0.columns.contains(index % divisions) } ?? false
        }
        onPreview?(selection)
    }
}

#if SCREENSHOTS
extension GridPicker {
    func screenshotSelection(_ selection: GridSelection?) { preview(selection) }
}
#endif
