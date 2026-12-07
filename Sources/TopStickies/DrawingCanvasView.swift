import AppKit

/// A small freehand canvas for `.drawing` notes: three brush sizes, seven ink
/// colors (including "follow the note"), an eraser, and undo / redo.
final class DrawingCanvasView: NSView {
    private let brushWidths: [CGFloat] = [2.5, 6, 12]
    private let toolbar = DrawingToolbar()
    private let emptyHint = CanvasHintLabel(labelWithString: L("按住拖动即可绘画", "Drag to draw"))

    private var strokes: [DrawingStroke] = []
    private var redoStrokes: [DrawingStroke] = []
    private var currentStroke: DrawingStroke?
    private var brushWidth: CGFloat = 6
    private var isLocked = false
    private var isErasing = false
    private var selectedInk: DrawingInkColor = .theme
    private var inkColor: NSColor = .black
    private var backgroundColor: NSColor = .clear

    var onChange: (([DrawingStroke]) -> Void)?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setup()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setup() {
        toolbar.translatesAutoresizingMaskIntoConstraints = false
        toolbar.configure(
            brushWidths: brushWidths,
            selected: brushWidth,
            ink: selectedInk,
            themeColor: inkColor,
            isErasing: isErasing
        )
        toolbar.onBrushSelected = { [weak self] width in
            self?.brushWidth = width
        }
        toolbar.onInkSelected = { [weak self] ink in
            self?.selectInk(ink)
        }
        toolbar.onEraseToggled = { [weak self] erasing in
            self?.setErasing(erasing)
        }
        toolbar.onUndo = { [weak self] in self?.undoStroke() }
        toolbar.onRedo = { [weak self] in self?.redoStroke() }
        toolbar.onClear = { [weak self] in self?.clearCanvas() }
        addSubview(toolbar)

        emptyHint.font = NSFont.systemFont(ofSize: 12)
        emptyHint.textColor = .tertiaryLabelColor
        emptyHint.alignment = .center
        emptyHint.translatesAutoresizingMaskIntoConstraints = false
        addSubview(emptyHint)

        NSLayoutConstraint.activate([
            toolbar.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            toolbar.topAnchor.constraint(equalTo: topAnchor, constant: 10),
            toolbar.widthAnchor.constraint(equalToConstant: 218),
            toolbar.heightAnchor.constraint(equalToConstant: 34),

            emptyHint.centerXAnchor.constraint(equalTo: centerXAnchor),
            emptyHint.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
        updateEmptyHint()
        updateToolbarHistory()
    }

    func configure(
        strokes: [DrawingStroke],
        inkColor: NSColor,
        backgroundColor: NSColor,
        isLocked: Bool
    ) {
        if self.strokes != strokes {
            self.strokes = strokes
            redoStrokes.removeAll()
        }
        self.inkColor = inkColor
        self.backgroundColor = backgroundColor
        self.isLocked = isLocked
        toolbar.configure(
            brushWidths: brushWidths,
            selected: brushWidth,
            ink: selectedInk,
            themeColor: inkColor,
            isErasing: isErasing
        )
        toolbar.setLocked(isLocked)
        updateToolbarHistory()
        updateEmptyHint()
        needsDisplay = true
    }

    func setLocked(_ locked: Bool) {
        isLocked = locked
        if locked { currentStroke = nil }
        toolbar.setLocked(locked)
        updateToolbarHistory()
        updateEmptyHint()
        window?.invalidateCursorRects(for: self)
        needsDisplay = true
    }

    func refreshLocalization() {
        emptyHint.stringValue = L("按住拖动即可绘画", "Drag to draw")
        toolbar.refreshLocalization()
    }

    func focusCanvas() {
        window?.makeFirstResponder(self)
    }

    private func updateEmptyHint() {
        emptyHint.isHidden = !strokes.isEmpty || currentStroke != nil || isLocked
    }

    private func updateToolbarHistory() {
        toolbar.setHistoryState(canUndo: !strokes.isEmpty, canRedo: !redoStrokes.isEmpty)
    }

    private func selectInk(_ ink: DrawingInkColor) {
        selectedInk = ink
        if isErasing {
            isErasing = false
            toolbar.setErasing(false)
        }
        toolbar.updateTheme(themeColor: inkColor, selectedInk: selectedInk, isErasing: isErasing)
    }

    private func setErasing(_ erasing: Bool) {
        guard !isLocked || !erasing else { return }
        isErasing = erasing
        toolbar.updateTheme(themeColor: inkColor, selectedInk: selectedInk, isErasing: erasing)
    }

    // MARK: - Drawing

    override var acceptsFirstResponder: Bool { true }

    override var mouseDownCanMoveWindow: Bool { false }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: isLocked ? .arrow : .crosshair)
    }

    private func normalizedPoint(for event: NSEvent) -> CGPoint? {
        guard bounds.width > 0, bounds.height > 0 else { return nil }
        let point = convert(event.locationInWindow, from: nil)
        guard bounds.contains(point) else { return nil }
        return CGPoint(
            x: max(0, min(1, point.x / bounds.width)),
            y: max(0, min(1, point.y / bounds.height))
        )
    }

    override func mouseDown(with event: NSEvent) {
        guard !isLocked, let point = normalizedPoint(for: event) else { return }
        window?.makeFirstResponder(self)
        currentStroke = DrawingStroke(
            points: [point],
            width: brushWidth,
            colorRaw: isErasing ? nil : selectedInk.rawValue,
            isEraser: isErasing
        )
        updateEmptyHint()
        needsDisplay = true
    }

    override func mouseDragged(with event: NSEvent) {
        guard !isLocked, var stroke = currentStroke else { return }
        guard let point = normalizedPoint(for: event) else { return }
        if let last = stroke.points.last {
            let dx = point.x - last.x
            let dy = point.y - last.y
            if dx * dx + dy * dy < 0.000002 { return }
        }
        stroke.points.append(point)
        currentStroke = stroke
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        guard !isLocked, let stroke = currentStroke else {
            currentStroke = nil
            return
        }
        currentStroke = nil
        if !stroke.points.isEmpty {
            strokes.append(stroke)
            redoStrokes.removeAll()
            notifyChange()
        }
        updateToolbarHistory()
        updateEmptyHint()
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        for stroke in strokes {
            draw(stroke)
        }
        if let currentStroke {
            draw(currentStroke)
        }
    }

    private func draw(_ stroke: DrawingStroke) {
        guard !stroke.points.isEmpty else { return }
        let points = stroke.points.map {
            NSPoint(x: $0.x * bounds.width, y: $0.y * bounds.height)
        }
        let width = max(1, stroke.width)

        let color = stroke.erases
            ? backgroundColor
            : (stroke.ink?.color(theme: inkColor) ?? inkColor)
        color.setStroke()
        color.setFill()

        if points.count == 1 {
            let rect = NSRect(
                x: points[0].x - width / 2,
                y: points[0].y - width / 2,
                width: width,
                height: width
            )
            NSBezierPath(ovalIn: rect).fill()
            return
        }

        let path = NSBezierPath()
        path.lineWidth = width
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        path.move(to: points[0])
        for point in points.dropFirst() {
            path.line(to: point)
        }
        path.stroke()
    }

    // MARK: - Undo / redo / clear

    override func keyDown(with event: NSEvent) {
        if event.modifierFlags.contains(.command),
           event.charactersIgnoringModifiers?.lowercased() == "z" {
            if event.modifierFlags.contains(.shift) {
                redoStroke()
            } else {
                undoStroke()
            }
            return
        }
        super.keyDown(with: event)
    }

    @objc func undo(_ sender: Any?) {
        undoStroke()
    }

    @objc func redo(_ sender: Any?) {
        redoStroke()
    }

    private func undoStroke() {
        guard !isLocked, let stroke = strokes.popLast() else { return }
        redoStrokes.append(stroke)
        notifyChange()
        updateToolbarHistory()
        updateEmptyHint()
        needsDisplay = true
    }

    private func redoStroke() {
        guard !isLocked, let stroke = redoStrokes.popLast() else { return }
        strokes.append(stroke)
        notifyChange()
        updateToolbarHistory()
        updateEmptyHint()
        needsDisplay = true
    }

    func clearCanvas() {
        guard !isLocked, !strokes.isEmpty else { return }
        let alert = NSAlert()
        alert.messageText = L("清空画板？", "Clear Drawing?")
        alert.informativeText = L("当前画板上的笔迹将被清除，清除后仍可继续绘制。", "All strokes will be removed. You can keep drawing afterwards.")
        alert.addButton(withTitle: L("清空", "Clear"))
        alert.addButton(withTitle: L("取消", "Cancel"))
        if alert.runModal() == .alertFirstButtonReturn {
            strokes.removeAll()
            redoStrokes.removeAll()
            notifyChange()
            updateToolbarHistory()
            updateEmptyHint()
            needsDisplay = true
        }
    }

    private func notifyChange() {
        onChange?(strokes)
    }
}

// MARK: - Toolbar

final class DrawingToolbar: NSView {
    private var sizeButtons: [BrushSizeButton] = []
    private var brushWidths: [CGFloat] = []
    private let colorButton = NSButton()
    private let eraserButton = DrawingModeButton()
    private let undoButton = NSButton()
    private let redoButton = NSButton()
    private let clearButton = NSButton()

    private var selectedInk: DrawingInkColor = .theme
    private var themeColor: NSColor = .black
    private var isErasing = false
    private var isLocked = false
    private var canUndo = false
    private var canRedo = false
    private var didBuild = false

    var onBrushSelected: ((CGFloat) -> Void)?
    var onInkSelected: ((DrawingInkColor) -> Void)?
    var onEraseToggled: ((Bool) -> Void)?
    var onUndo: (() -> Void)?
    var onRedo: (() -> Void)?
    var onClear: (() -> Void)?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = NSColor.controlBackgroundColor.withAlphaComponent(0.93).cgColor
        layer?.cornerRadius = 9
        layer?.borderWidth = 0.5
        layer?.borderColor = NSColor.separatorColor.withAlphaComponent(0.7).cgColor
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(
        brushWidths: [CGFloat],
        selected: CGFloat,
        ink: DrawingInkColor,
        themeColor: NSColor,
        isErasing: Bool
    ) {
        if !didBuild {
            build(brushWidths: brushWidths, selected: selected)
            didBuild = true
        }
        updateTheme(themeColor: themeColor, selectedInk: ink, isErasing: isErasing)
    }

    private func build(brushWidths: [CGFloat], selected: CGFloat) {
        self.brushWidths = brushWidths
        for width in brushWidths {
            let button = BrushSizeButton(dotDiameter: width)
            button.isSelected = abs(width - selected) < 0.01
            button.toolTip = L("\(Int(width)) pt 画笔", "\(Int(width)) pt brush")
            button.target = self
            button.action = #selector(brushTapped(_:))
            button.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                button.widthAnchor.constraint(equalToConstant: 24),
                button.heightAnchor.constraint(equalToConstant: 24)
            ])
            sizeButtons.append(button)
        }

        colorButton.imagePosition = .imageOnly
        colorButton.isBordered = false
        colorButton.bezelStyle = .regularSquare
        colorButton.setButtonType(.momentaryChange)
        colorButton.refusesFirstResponder = true
        colorButton.imageScaling = .scaleProportionallyDown
        colorButton.target = self
        colorButton.action = #selector(colorTapped)
        colorButton.translatesAutoresizingMaskIntoConstraints = false
        // A fixed light backing keeps dark ink colors legible when the system is
        // in dark mode and the toolbar itself turns dark.
        colorButton.wantsLayer = true
        colorButton.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.92).cgColor
        colorButton.layer?.cornerRadius = 6
        colorButton.layer?.borderWidth = 0.5
        colorButton.layer?.borderColor = NSColor.black.withAlphaComponent(0.10).cgColor

        let eraserConfig = NSImage.SymbolConfiguration(pointSize: 11, weight: .medium)
        eraserButton.image = NSImage(systemSymbolName: "eraser", accessibilityDescription: L("橡皮擦", "Eraser"))?
            .withSymbolConfiguration(eraserConfig)
        eraserButton.imagePosition = .imageOnly
        eraserButton.imageScaling = .scaleProportionallyDown
        eraserButton.isBordered = false
        eraserButton.setButtonType(.toggle)
        eraserButton.refusesFirstResponder = true
        eraserButton.contentTintColor = .secondaryLabelColor
        eraserButton.toolTip = L("橡皮擦", "Eraser")
        eraserButton.target = self
        eraserButton.action = #selector(eraserTapped)
        eraserButton.translatesAutoresizingMaskIntoConstraints = false

        configureIcon(undoButton, symbol: "arrow.uturn.backward", tooltip: L("撤销上一笔 ⌘Z", "Undo ⌘Z"), action: #selector(undoTapped))
        configureIcon(redoButton, symbol: "arrow.uturn.forward", tooltip: L("重做 ⌘⇧Z", "Redo ⌘⇧Z"), action: #selector(redoTapped))
        configureIcon(clearButton, symbol: "trash", tooltip: L("清空画板", "Clear Drawing"), action: #selector(clearTapped))

        for button in [colorButton, eraserButton] {
            button.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                button.widthAnchor.constraint(equalToConstant: 24),
                button.heightAnchor.constraint(equalToConstant: 24)
            ])
        }

        let stack = NSStackView(views: sizeButtons + [colorButton, eraserButton, undoButton, redoButton, clearButton])
        stack.orientation = .horizontal
        stack.spacing = 2
        stack.alignment = .centerY
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])

        setHistoryState(canUndo: false, canRedo: false)
        setLocked(false)
        updateTheme(themeColor: themeColor, selectedInk: selectedInk, isErasing: isErasing)
    }

    private func configureIcon(_ button: NSButton, symbol: String, tooltip: String, action: Selector) {
        let config = NSImage.SymbolConfiguration(pointSize: 11, weight: .medium)
        button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: tooltip)?
            .withSymbolConfiguration(config)
        button.imagePosition = .imageOnly
        button.isBordered = false
        button.contentTintColor = .secondaryLabelColor
        button.toolTip = tooltip
        button.target = self
        button.action = action
        button.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            button.widthAnchor.constraint(equalToConstant: 20),
            button.heightAnchor.constraint(equalToConstant: 20)
        ])
    }

    func updateTheme(themeColor: NSColor, selectedInk: DrawingInkColor, isErasing: Bool) {
        self.themeColor = themeColor
        self.selectedInk = selectedInk
        self.isErasing = isErasing
        let color = selectedInk.color(theme: themeColor)
        let config = NSImage.SymbolConfiguration(pointSize: 12, weight: .medium)
        colorButton.image = NSImage(systemSymbolName: "paintpalette.fill", accessibilityDescription: L("画笔颜色", "Brush color"))?
            .withSymbolConfiguration(config)
        colorButton.image?.isTemplate = true
        colorButton.contentTintColor = color
        colorButton.toolTip = "\(L("画笔颜色", "Brush color")): \(selectedInk.displayName)"
        eraserButton.state = isErasing ? .on : .off
        eraserButton.needsDisplay = true
    }

    func setErasing(_ erasing: Bool) {
        isErasing = erasing
        eraserButton.state = erasing ? .on : .off
        eraserButton.needsDisplay = true
    }

    func setHistoryState(canUndo: Bool, canRedo: Bool) {
        self.canUndo = canUndo
        self.canRedo = canRedo
        applyEnabledState()
    }

    private func applyEnabledState() {
        let undoEnabled = !isLocked && canUndo
        let redoEnabled = !isLocked && canRedo
        let hasHistory = canUndo || canRedo
        undoButton.isEnabled = undoEnabled
        redoButton.isEnabled = redoEnabled
        undoButton.alphaValue = undoEnabled ? 1 : 0.35
        redoButton.alphaValue = redoEnabled ? 1 : 0.35
        let clearEnabled = !isLocked && canUndo
        clearButton.isEnabled = clearEnabled
        clearButton.alphaValue = clearEnabled ? 1 : 0.35
        if isLocked {
            alphaValue = 0.45
        } else {
            alphaValue = 1
        }
        sizeButtons.forEach { $0.isEnabled = !isLocked }
        colorButton.isEnabled = !isLocked
        eraserButton.isEnabled = !isLocked
        if !hasHistory {
            undoButton.alphaValue = 0.35
            redoButton.alphaValue = 0.35
        }
    }

    func setLocked(_ locked: Bool) {
        isLocked = locked
        applyEnabledState()
    }

    func refreshLocalization() {
        for (index, button) in sizeButtons.enumerated() where index < brushWidths.count {
            button.toolTip = L("\(Int(brushWidths[index])) pt 画笔", "\(Int(brushWidths[index])) pt brush")
            button.setAccessibilityLabel(L("\(Int(brushWidths[index])) pt 画笔", "\(Int(brushWidths[index])) pt brush"))
        }
        eraserButton.toolTip = L("橡皮擦", "Eraser")
        undoButton.toolTip = L("撤销上一笔 ⌘Z", "Undo ⌘Z")
        redoButton.toolTip = L("重做 ⌘⇧Z", "Redo ⌘⇧Z")
        clearButton.toolTip = L("清空画板", "Clear Drawing")
        colorButton.toolTip = "\(L("画笔颜色", "Brush color")): \(selectedInk.displayName)"
        updateTheme(themeColor: themeColor, selectedInk: selectedInk, isErasing: isErasing)
    }

    @objc private func brushTapped(_ sender: BrushSizeButton) {
        for button in sizeButtons {
            button.isSelected = button === sender
        }
        onBrushSelected?(sender.dotDiameter)
    }

    @objc private func colorTapped() {
        let menu = NSMenu()
        menu.autoenablesItems = false
        for ink in DrawingInkColor.allCases {
            let item = NSMenuItem(title: ink.displayName, action: #selector(inkChosen(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = ink.rawValue
            item.image = AppImages.swatch(
                ink.color(theme: themeColor),
                diameter: 10,
                withWhiteRing: true
            )
            item.state = ink == selectedInk ? .on : .off
            menu.addItem(item)
        }
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: colorButton.bounds.minY - 4), in: colorButton)
    }

    @objc private func inkChosen(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let ink = DrawingInkColor(rawValue: raw) else { return }
        selectedInk = ink
        updateTheme(themeColor: themeColor, selectedInk: ink, isErasing: false)
        onInkSelected?(ink)
    }

    @objc private func eraserTapped() {
        isErasing = eraserButton.state == .on
        eraserButton.needsDisplay = true
        onEraseToggled?(isErasing)
    }

    @objc private func undoTapped() {
        onUndo?()
    }

    @objc private func redoTapped() {
        onRedo?()
    }

    @objc private func clearTapped() {
        onClear?()
    }
}

// MARK: - Small controls

final class CanvasHintLabel: NSTextField {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

final class BrushSizeButton: NSButton {
    let dotDiameter: CGFloat
    var isSelected = false {
        didSet { needsDisplay = true }
    }

    init(dotDiameter: CGFloat) {
        self.dotDiameter = dotDiameter
        super.init(frame: .zero)
        isBordered = false
        bezelStyle = .regularSquare
        setButtonType(.momentaryChange)
        refusesFirstResponder = true
        setAccessibilityLabel(L("\(Int(dotDiameter)) pt 画笔", "\(Int(dotDiameter)) pt brush"))
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var alignmentRectInsets: NSEdgeInsets {
        NSEdgeInsets(top: 0, left: 0, bottom: 0, right: 0)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func draw(_ dirtyRect: NSRect) {
        let background = NSBezierPath(roundedRect: bounds.insetBy(dx: 1, dy: 1), xRadius: 6, yRadius: 6)
        if isSelected {
            NSColor.controlAccentColor.withAlphaComponent(0.18).setFill()
            background.fill()
            NSColor.controlAccentColor.setStroke()
            background.lineWidth = 1.2
            background.stroke()
        }
        let diameter = min(dotDiameter, min(bounds.width, bounds.height) - 8)
        let dot = NSBezierPath(ovalIn: NSRect(
            x: bounds.midX - diameter / 2,
            y: bounds.midY - diameter / 2,
            width: diameter,
            height: diameter
        ))
        NSColor.labelColor.setFill()
        dot.fill()
    }
}

/// A borderless toggle that highlights in the accent color while the eraser is active.
final class DrawingModeButton: NSButton {
    override var alignmentRectInsets: NSEdgeInsets {
        NSEdgeInsets(top: 0, left: 0, bottom: 0, right: 0)
    }

    override func draw(_ dirtyRect: NSRect) {
        if state == .on {
            let background = NSBezierPath(roundedRect: bounds.insetBy(dx: 1, dy: 1), xRadius: 6, yRadius: 6)
            NSColor.controlAccentColor.withAlphaComponent(0.18).setFill()
            background.fill()
            NSColor.controlAccentColor.setStroke()
            background.lineWidth = 1.2
            background.stroke()
        }
        super.draw(dirtyRect)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }
}
