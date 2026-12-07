import AppKit

// MARK: - Swatch button

final class SwatchButton: NSButton {
    var fillColor: NSColor {
        didSet { needsDisplay = true }
    }
    var ringColor: NSColor
    var isSelected: Bool = false {
        didSet { needsDisplay = true }
    }

    private let diameter: CGFloat

    init(color: NoteColor, diameter: CGFloat) {
        self.fillColor = color.background
        self.ringColor = color.text
        self.diameter = diameter
        super.init(frame: .zero)
        configure()
    }

    init(color: NSColor, diameter: CGFloat) {
        self.fillColor = color
        self.ringColor = color.isLight ? .black : .white
        self.diameter = diameter
        super.init(frame: .zero)
        configure()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func configure() {
        isBordered = false
        bezelStyle = .regularSquare
        setButtonType(.momentaryChange)
        refusesFirstResponder = true
        imagePosition = .noImage
    }

    override func draw(_ dirtyRect: NSRect) {
        let circleRect = bounds.insetBy(dx: (bounds.width - diameter) / 2, dy: (bounds.height - diameter) / 2)
        let circle = NSBezierPath(ovalIn: circleRect)
        fillColor.setFill()
        circle.fill()

        if isSelected {
            let outer = NSBezierPath(ovalIn: circleRect.insetBy(dx: -2.2, dy: -2.2))
            NSColor.controlAccentColor.setStroke()
            outer.lineWidth = 2
            outer.stroke()

            // Draw manually and account for flipped views, otherwise the check
            // comes out looking like an up arrow.
            let flipped = isFlipped
            let checkPoint: (CGFloat, CGFloat) -> NSPoint = { x, y in
                let px = circleRect.minX + circleRect.width * x
                let py = flipped
                    ? circleRect.maxY - circleRect.height * y
                    : circleRect.minY + circleRect.height * y
                return NSPoint(x: px, y: py)
            }
            let check = NSBezierPath()
            check.lineWidth = max(1.5, diameter * 0.1)
            check.lineCapStyle = .round
            check.lineJoinStyle = .round
            check.move(to: checkPoint(0.20, 0.52))
            check.line(to: checkPoint(0.40, 0.28))
            check.line(to: checkPoint(0.82, 0.72))
            ringColor.setStroke()
            check.stroke()
        } else {
            NSColor.black.withAlphaComponent(0.14).setStroke()
            circle.lineWidth = 1
            circle.stroke()
        }

        if isHighlighted {
            NSColor.black.withAlphaComponent(0.10).setFill()
            circle.fill()
        }
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }
}

extension NSColor {
    var isLight: Bool {
        guard let c = usingColorSpace(.sRGB) else { return true }
        let luminance = 0.299 * c.redComponent + 0.587 * c.greenComponent + 0.114 * c.blueComponent
        return luminance > 0.6
    }
}

// MARK: - Color palette

final class ColorPaletteViewController: NSViewController {
    var selectedColor: NoteColor = .yellow
    var onSelect: ((NoteColor) -> Void)?
    var onDismiss: (() -> Void)?

    private let contentSize = NSSize(width: 212, height: 122)

    override func loadView() {
        let root = NSView(frame: NSRect(origin: .zero, size: contentSize))

        let title = NSTextField(labelWithString: L("便签颜色", "Note Color"))
        title.font = NSFont.systemFont(ofSize: 11, weight: .medium)
        title.textColor = .secondaryLabelColor
        title.frame = NSRect(x: 14, y: contentSize.height - 26, width: 180, height: 15)
        root.addSubview(title)

        for (index, color) in NoteColor.allCases.enumerated() {
            let row = index / 4
            let column = index % 4
            let button = SwatchButton(color: color, diameter: 24)
            button.frame = NSRect(
                x: 14 + CGFloat(column) * 46,
                y: contentSize.height - 68 - CGFloat(row) * 42,
                width: 34,
                height: 34
            )
            button.tag = index
            button.isSelected = color == selectedColor
            button.toolTip = color.displayName
            button.target = self
            button.action = #selector(colorTapped(_:))
            root.addSubview(button)
        }

        view = root
        preferredContentSize = contentSize
    }

    @objc private func colorTapped(_ sender: NSButton) {
        guard sender.tag >= 0, sender.tag < NoteColor.allCases.count else { return }
        let color = NoteColor.allCases[sender.tag]
        selectedColor = color
        onSelect?(color)
        onDismiss?()
    }
}

// MARK: - Text format

/// A format toggle with an unmistakable on/off appearance.
final class FormatToggleButton: NSButton {
    override var alignmentRectInsets: NSEdgeInsets { NSEdgeInsets(top: 0, left: 0, bottom: 0, right: 0) }

    override func draw(_ dirtyRect: NSRect) {
        let path = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 6, yRadius: 6)
        if state == .on {
            NSColor.controlAccentColor.withAlphaComponent(0.18).setFill()
            path.fill()
            NSColor.controlAccentColor.setStroke()
            path.lineWidth = 1.5
            path.stroke()
        } else {
            NSColor.textBackgroundColor.setFill()
            path.fill()
            NSColor.separatorColor.setStroke()
            path.lineWidth = 1
            path.stroke()
        }
        super.draw(dirtyRect)
    }
}

final class FormatPopoverViewController: NSViewController {
    private weak var textView: NoteTextView?
    private let themeColor: NSColor
    var onDismiss: (() -> Void)?

    private var boldButton: NSButton!
    private var italicButton: NSButton!
    private var underlineButton: NSButton!
    private var strikeButton: NSButton!
    private var sizeSlider: NSSlider!
    private var sizeValue: NSTextField!
    private var alignmentControl: NSSegmentedControl!
    private var savedSelection: NSRange
    private var textColorButtons: [SwatchButton] = []

    private let contentSize = NSSize(width: 272, height: 208)

    init(textView: NoteTextView, themeColor: NSColor, selection: NSRange? = nil) {
        self.textView = textView
        self.themeColor = themeColor
        self.savedSelection = selection ?? textView.selectedRange()
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func loadView() {
        let root = NSView(frame: NSRect(origin: .zero, size: contentSize))

        let title = NSTextField(labelWithString: L("文字格式", "Text Format"))
        title.font = NSFont.systemFont(ofSize: 11, weight: .medium)
        title.textColor = .secondaryLabelColor

        boldButton = makeStyleButton(
            title: "B",
            font: NSFont.systemFont(ofSize: 13, weight: .bold),
            action: #selector(toggleBold)
        )
        italicButton = makeStyleButton(
            title: "I",
            font: NSFont.systemFont(ofSize: 13, weight: .medium),
            action: #selector(toggleItalic),
            traits: [.italic]
        )
        underlineButton = makeStyleButton(
            title: "U",
            font: NSFont.systemFont(ofSize: 13, weight: .medium),
            action: #selector(toggleUnderline),
            traits: [.underline]
        )
        strikeButton = makeStyleButton(
            title: "",
            font: NSFont.systemFont(ofSize: 13, weight: .medium),
            action: #selector(toggleStrike)
        )
        let strikeConfig = NSImage.SymbolConfiguration(pointSize: 12, weight: .medium)
        strikeButton.image = NSImage(systemSymbolName: "strikethrough", accessibilityDescription: L("删除线", "Strikethrough"))?
            .withSymbolConfiguration(strikeConfig)
        strikeButton.imagePosition = .imageOnly
        strikeButton.imageScaling = .scaleProportionallyDown
        strikeButton.toolTip = L("删除线", "Strikethrough")

        let styleRow = NSStackView(views: [boldButton, italicButton, underlineButton, strikeButton])
        styleRow.orientation = .horizontal
        styleRow.spacing = 6

        sizeSlider = NSSlider(value: 14, minValue: 9, maxValue: 48, target: self, action: #selector(sizeChanged))
        sizeSlider.controlSize = .small
        sizeSlider.isContinuous = true
        sizeSlider.translatesAutoresizingMaskIntoConstraints = false
        sizeSlider.widthAnchor.constraint(equalToConstant: 145).isActive = true

        sizeValue = NSTextField(labelWithString: "14")
        sizeValue.font = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        sizeValue.textColor = .secondaryLabelColor
        sizeValue.alignment = .right
        sizeValue.translatesAutoresizingMaskIntoConstraints = false
        sizeValue.widthAnchor.constraint(equalToConstant: 22).isActive = true

        let sizeRow = NSStackView(views: [label(L("字号", "Size")), sizeSlider, sizeValue])
        sizeRow.orientation = .horizontal
        sizeRow.spacing = 8
        sizeRow.alignment = .centerY

        let colorRow = NSStackView(views: [label(L("文字颜色", "Text Color")), makeColorRow()])
        colorRow.orientation = .horizontal
        colorRow.spacing = 8
        colorRow.alignment = .centerY

        alignmentControl = NSSegmentedControl(
            images: [
                NSImage(systemSymbolName: "text.alignleft", accessibilityDescription: L("左对齐", "Align Left")) ?? NSImage(size: NSSize(width: 12, height: 12)),
                NSImage(systemSymbolName: "text.aligncenter", accessibilityDescription: L("居中", "Center")) ?? NSImage(size: NSSize(width: 12, height: 12)),
                NSImage(systemSymbolName: "text.alignright", accessibilityDescription: L("右对齐", "Align Right")) ?? NSImage(size: NSSize(width: 12, height: 12))
            ],
            trackingMode: .selectOne,
            target: self,
            action: #selector(alignmentChanged)
        )
        alignmentControl.segmentStyle = .rounded
        alignmentControl.selectedSegment = 0

        let alignRow = NSStackView(views: [label(L("对齐", "Alignment")), alignmentControl])
        alignRow.orientation = .horizontal
        alignRow.spacing = 8
        alignRow.alignment = .centerY

        let fontButton = NSButton(title: L("更多字体…", "More Fonts…"), target: self, action: #selector(openFontPanel))
        fontButton.isBordered = false
        fontButton.font = NSFont.systemFont(ofSize: 11)
        fontButton.contentTintColor = .linkColor

        let stack = NSStackView(views: [title, styleRow, sizeRow, colorRow, alignRow, fontButton])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: root.topAnchor, constant: 14),
            stack.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 14),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: root.trailingAnchor, constant: -14)
        ])

        view = root
        preferredContentSize = contentSize
        refresh()
    }

    override func viewDidAppear() {
        super.viewDidAppear()
        refresh()
    }

    private enum StyleTrait {
        case italic, underline, strikethrough
    }

    private func makeStyleButton(title: String, font: NSFont, action: Selector, traits: [StyleTrait] = []) -> NSButton {
        let button = FormatToggleButton(title: title, target: self, action: action)
        button.setButtonType(.toggle)
        button.bezelStyle = .regularSquare
        button.isBordered = false
        button.controlSize = .small
        button.translatesAutoresizingMaskIntoConstraints = false
        button.widthAnchor.constraint(equalToConstant: 34).isActive = true
        button.heightAnchor.constraint(equalToConstant: 26).isActive = true
        button.toolTip = title == "B" ? L("粗体 ⌘B", "Bold ⌘B") : title == "I" ? L("斜体 ⌘I", "Italic ⌘I") : title == "U" ? L("下划线 ⌘U", "Underline ⌘U") : L("删除线", "Strikethrough")

        var attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.labelColor]
        if traits.contains(where: { if case .strikethrough = $0 { return true }; return false }) {
            attributes[.strikethroughStyle] = NSUnderlineStyle.single.rawValue
        }
        if traits.contains(where: { if case .underline = $0 { return true }; return false }) {
            attributes[.underlineStyle] = NSUnderlineStyle.single.rawValue
        }
        button.attributedTitle = NSAttributedString(string: title, attributes: attributes)
        return button
    }

    private func makeColorRow() -> NSStackView {
        let colors: [NSColor] = [
            themeColor,
            .black,
            NSColor(srgbRed: 0.48, green: 0.48, blue: 0.50, alpha: 1),
            .white,
            .systemRed,
            .systemOrange,
            .systemBlue
        ]

        let stack = NSStackView()
        stack.orientation = .horizontal
        stack.spacing = 3
        for (index, color) in colors.enumerated() {
            let button = SwatchButton(color: color, diameter: 15)
            button.tag = index
            button.toolTip = index == 0 ? L("默认文字颜色", "Default text color") : L("文字颜色", "Text color")
            button.target = self
            button.action = #selector(textColorTapped(_:))
            button.translatesAutoresizingMaskIntoConstraints = false
            button.widthAnchor.constraint(equalToConstant: 22).isActive = true
            button.heightAnchor.constraint(equalToConstant: 22).isActive = true
            stack.addArrangedSubview(button)
            textColorButtons.append(button)
        }
        return stack
    }

    private func label(_ text: String) -> NSTextField {
        let field = NSTextField(labelWithString: text)
        field.font = NSFont.systemFont(ofSize: 11)
        field.textColor = .secondaryLabelColor
        field.translatesAutoresizingMaskIntoConstraints = false
        field.widthAnchor.constraint(equalToConstant: 52).isActive = true
        return field
    }

    // MARK: - State

    func refresh() {
        guard let textView, isViewLoaded else { return }

        let current = textView.selectedRange()
        let state: NoteTextView.FormatState
        if current.length > 0 {
            savedSelection = current
            state = textView.formatState
        } else if savedSelection.length > 0,
                  savedSelection.location + savedSelection.length <= (textView.string as NSString).length {
            state = textView.formatState(in: savedSelection)
        } else {
            state = textView.formatState
        }

        boldButton.state = state.isBold ? .on : .off
        italicButton.state = state.isItalic ? .on : .off
        underlineButton.state = state.isUnderlined ? .on : .off
        strikeButton.state = state.isStruckThrough ? .on : .off
        [boldButton, italicButton, underlineButton, strikeButton].forEach { $0?.needsDisplay = true }
        updateTextColorSelection(state.textColor ?? themeColor)
        sizeSlider.doubleValue = Double(state.fontSize)
        sizeValue.stringValue = "\(Int(state.fontSize.rounded()))"
        switch state.alignment {
        case .center: alignmentControl.selectedSegment = 1
        case .right: alignmentControl.selectedSegment = 2
        default: alignmentControl.selectedSegment = 0
        }
    }

    private func updateTextColorSelection(_ color: NSColor?) {
        for button in textColorButtons {
            button.isSelected = color.map { colorsMatch($0, button.fillColor) } ?? false
        }
    }

    private func colorsMatch(_ lhs: NSColor, _ rhs: NSColor) -> Bool {
        guard let left = lhs.usingColorSpace(.sRGB),
              let right = rhs.usingColorSpace(.sRGB) else {
            return false
        }
        let tolerance: CGFloat = 0.02
        return abs(left.redComponent - right.redComponent) < tolerance
            && abs(left.greenComponent - right.greenComponent) < tolerance
            && abs(left.blueComponent - right.blueComponent) < tolerance
            && abs(left.alphaComponent - right.alphaComponent) < tolerance
    }

    /// Apply a format to the selection saved when the popover opened, or to the
    /// user's current selection. The live caret is restored afterwards, so a
    /// click elsewhere is never overridden by a stale selected range.
    private func applyFormatting(_ body: (NoteTextView) -> Void) {
        guard let textView else { return }
        let current = textView.selectedRange()
        let textLength = (textView.string as NSString).length

        let target: NSRange
        if current.length > 0 {
            target = current
            savedSelection = current
        } else if savedSelection.length > 0,
                  savedSelection.location + savedSelection.length <= textLength {
            target = savedSelection
        } else {
            target = current
        }

        let previous = current
        textView.setSelectedRange(target)
        body(textView)
        if previous.length == 0 {
            textView.setSelectedRange(previous)
            textView.scrollRangeToVisible(previous)
        }
        refresh()
    }

    // MARK: - Actions

    @objc private func toggleBold() {
        applyFormatting { $0.toggleBold(nil) }
    }

    @objc private func toggleItalic() {
        applyFormatting { $0.toggleItalic(nil) }
    }

    @objc private func toggleUnderline() {
        applyFormatting { $0.toggleUnderline(nil) }
    }

    @objc private func toggleStrike() {
        applyFormatting { $0.toggleStrikethrough(nil) }
    }

    @objc private func sizeChanged() {
        let size = CGFloat(sizeSlider.doubleValue.rounded())
        sizeValue.stringValue = "\(Int(size))"
        applyFormatting { $0.applyFontSize(size) }
    }

    @objc private func alignmentChanged() {
        let alignment: NSTextAlignment
        switch alignmentControl.selectedSegment {
        case 1: alignment = .center
        case 2: alignment = .right
        default: alignment = .left
        }
        applyFormatting { $0.applyAlignment(alignment) }
    }

    @objc private func textColorTapped(_ sender: SwatchButton) {
        let color = sender.fillColor
        applyFormatting { $0.applyTextColor(color) }
    }

    @objc private func openFontPanel() {
        textView?.showFontPanel(nil)
        onDismiss?()
    }
}
