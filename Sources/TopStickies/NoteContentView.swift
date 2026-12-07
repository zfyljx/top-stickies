import AppKit

/// The content of a sticky note: header, scrolling rich text, and the little
/// modified-date footer.
final class NoteContentView: NSView {
    weak var controller: NoteWindowController?

    let header = NoteHeaderView(frame: .zero)
    let scrollView = NSScrollView()
    let textView = NoteTextView()

    private let footerLabel = NSTextField(labelWithString: "")
    private let placeholderLabel = NSTextField(labelWithString: L("写点什么…", "Write something…"))
    private let gripView = ResizeGripView()
    private var hoverArea: NSTrackingArea?
    private var theme: NoteColor = .yellow
    private(set) var isLocked = false
    private var isCollapsed = false
    private var tooltipBubble: TooltipBubbleView?
    private var lastModifiedAt = Date()
    private(set) var kind: NoteKind = .text
    private var todoView: TodoEditorView?
    private var drawingView: DrawingCanvasView?
    private let modeSwitcher = NoteModeSwitcher()

    var onTodosChanged: (([TodoItem]) -> Void)?
    var onDrawingChanged: (([DrawingStroke]) -> Void)?
    var onModeChange: ((NoteKind) -> Void)?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setup()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setup() {
        translatesAutoresizingMaskIntoConstraints = true

        // Header
        header.translatesAutoresizingMaskIntoConstraints = false

        // Text view
        textView.isRichText = true
        textView.importsGraphics = true
        textView.allowsUndo = true
        textView.drawsBackground = false
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.minSize = NSSize(width: 0, height: 0)
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        textView.textContainerInset = NSSize(width: 15, height: 12)
        textView.textContainer?.lineFragmentPadding = 0
        textView.textContainer?.widthTracksTextView = true
        textView.textContainer?.containerSize = NSSize(width: 0, height: CGFloat.greatestFiniteMagnitude)
        textView.isAutomaticQuoteSubstitutionEnabled = true
        textView.isAutomaticDashSubstitutionEnabled = true
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isContinuousSpellCheckingEnabled = false
        textView.isGrammarCheckingEnabled = false
        textView.isAutomaticLinkDetectionEnabled = true
        textView.usesFindBar = true
        textView.isIncrementalSearchingEnabled = true
        textView.usesFontPanel = true
        textView.focusRingType = .none
        textView.linkTextAttributes = [
            .foregroundColor: NSColor.linkColor,
            .underlineStyle: NSUnderlineStyle.single.rawValue
        ]
        // Keep each run's own text color visible while it is selected. The
        // default selectedTextAttributes.foregroundColor would paint the
        // selection black and make a color change look like it did nothing.
        textView.selectedTextAttributes = [
            .backgroundColor: NSColor.selectedTextBackgroundColor.withAlphaComponent(0.38)
        ]

        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.scrollerStyle = .overlay
        scrollView.verticalScrollElasticity = .allowed
        scrollView.documentView = textView

        // Footer
        footerLabel.translatesAutoresizingMaskIntoConstraints = false
        footerLabel.font = NSFont.systemFont(ofSize: 9, weight: .medium)
        footerLabel.alignment = .center
        footerLabel.alphaValue = 0.7
        footerLabel.isSelectable = false
        footerLabel.isEditable = false
        footerLabel.isBordered = false
        footerLabel.drawsBackground = false

        // Mode switcher (footer)
        modeSwitcher.translatesAutoresizingMaskIntoConstraints = false
        modeSwitcher.onSelect = { [weak self] kind in
            self?.onModeChange?(kind)
        }
        modeSwitcher.onTooltip = { [weak self] text, view in
            self?.showTooltip(text, from: view)
        }
        addSubview(modeSwitcher)

        // Placeholder
        placeholderLabel.translatesAutoresizingMaskIntoConstraints = false
        placeholderLabel.isSelectable = false
        placeholderLabel.isEditable = false
        placeholderLabel.isBordered = false
        placeholderLabel.drawsBackground = false
        placeholderLabel.lineBreakMode = .byTruncatingTail

        gripView.translatesAutoresizingMaskIntoConstraints = false

        addSubview(header)
        addSubview(scrollView)
        addSubview(placeholderLabel)
        addSubview(footerLabel)
        addSubview(gripView)

        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: topAnchor),
            header.leadingAnchor.constraint(equalTo: leadingAnchor),
            header.trailingAnchor.constraint(equalTo: trailingAnchor),
            header.heightAnchor.constraint(equalToConstant: NoteLayout.headerHeight),

            scrollView.topAnchor.constraint(equalTo: header.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -NoteLayout.footerHeight),

            placeholderLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 17),
            placeholderLabel.topAnchor.constraint(equalTo: scrollView.topAnchor, constant: 13),
            placeholderLabel.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -16),

            footerLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
            footerLabel.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -2),
            footerLabel.heightAnchor.constraint(equalToConstant: 13),

            modeSwitcher.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            modeSwitcher.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -2),
            modeSwitcher.widthAnchor.constraint(equalToConstant: 58),
            modeSwitcher.heightAnchor.constraint(equalToConstant: 20),

            gripView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -5),
            gripView.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -5),
            gripView.widthAnchor.constraint(equalToConstant: 11),
            gripView.heightAnchor.constraint(equalToConstant: 11)
        ])
    }

    override func draw(_ dirtyRect: NSRect) {
        theme.background.setFill()
        NSBezierPath(rect: bounds).fill()

        let separator = NSRect(x: 0, y: NoteLayout.footerHeight, width: bounds.width, height: 1)
        theme.text.withAlphaComponent(0.05).setFill()
        NSBezierPath(rect: separator).fill()
    }

    // MARK: - Configuration

    func configure(note: Note) {
        theme = note.color
        kind = note.kind
        modeSwitcher.setSelected(note.kind)
        header.apply(noteColor: note.color, floatMode: note.floatMode)
        header.setFormatHidden(note.kind != .text)
        placeholderLabel.textColor = note.color.text.withAlphaComponent(0.32)
        footerLabel.textColor = note.color.text.withAlphaComponent(0.55)
        gripView.tint = note.color.text
        updateFooter(note.modifiedAt)
        configureSurface(for: note)
        updatePlaceholder()
        needsDisplay = true
    }

    private func configureSurface(for note: Note) {
        scrollView.isHidden = isCollapsed || note.kind != .text
        todoView?.isHidden = true
        drawingView?.isHidden = true
        placeholderLabel.isHidden = isCollapsed || note.kind != .text || !textView.string.isEmpty
        gripView.isHidden = isCollapsed || isLocked

        // Keep non-text editors configured even while collapsed: menu commands
        // such as "清除已完成" and "清空画板" must also work on a collapsed note.
        switch note.kind {
        case .text:
            break
        case .todo:
            let view = ensureTodoView()
            view.isHidden = isCollapsed
            view.configure(
                items: note.todoItems,
                textColor: note.color.text,
                isLocked: note.locked
            ) { [weak self] items in
                self?.onTodosChanged?(items)
            }
        case .drawing:
            let view = ensureDrawingView()
            view.isHidden = isCollapsed
            view.configure(
                strokes: note.strokes,
                inkColor: note.color.text,
                backgroundColor: note.color.background,
                isLocked: note.locked
            )
            view.onChange = { [weak self] strokes in
                self?.onDrawingChanged?(strokes)
            }
        }
    }

    private func ensureTodoView() -> TodoEditorView {
        if let todoView { return todoView }
        let view = TodoEditorView(frame: .zero)
        view.translatesAutoresizingMaskIntoConstraints = false
        view.isHidden = true
        addSubview(view)
        NSLayoutConstraint.activate([
            view.topAnchor.constraint(equalTo: header.bottomAnchor),
            view.leadingAnchor.constraint(equalTo: leadingAnchor),
            view.trailingAnchor.constraint(equalTo: trailingAnchor),
            view.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -NoteLayout.footerHeight)
        ])
        todoView = view
        return view
    }

    private func ensureDrawingView() -> DrawingCanvasView {
        if let drawingView { return drawingView }
        let view = DrawingCanvasView(frame: .zero)
        view.translatesAutoresizingMaskIntoConstraints = false
        view.isHidden = true
        addSubview(view)
        NSLayoutConstraint.activate([
            view.topAnchor.constraint(equalTo: header.bottomAnchor),
            view.leadingAnchor.constraint(equalTo: leadingAnchor),
            view.trailingAnchor.constraint(equalTo: trailingAnchor),
            view.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -NoteLayout.footerHeight)
        ])
        drawingView = view
        return view
    }

    func focusPrimary() {
        switch kind {
        case .text:
            window?.makeFirstResponder(textView)
        case .todo:
            todoView?.focusFirstItem()
        case .drawing:
            drawingView?.focusCanvas()
        }
    }

    func commitPendingEdits() {
        todoView?.commitEditing()
    }

    func clearCompletedTodos() {
        todoView?.clearCompleted()
    }

    func clearDrawing() {
        drawingView?.clearCanvas()
    }

    func updateFooter(_ date: Date) {
        lastModifiedAt = date
        footerLabel.stringValue = AppDate.noteTimestamp(date)
    }

    func refreshLocalization() {
        hideTooltip()
        placeholderLabel.stringValue = L("写点什么…", "Write something…")
        header.refreshLocalization()
        modeSwitcher.refreshLocalization()
        todoView?.refreshLocalization()
        drawingView?.refreshLocalization()
        updatePlaceholder()
        updateFooter(lastModifiedAt)
    }

    func updatePlaceholderFont(_ font: NSFont) {
        placeholderLabel.font = font
    }

    func updatePlaceholder() {
        guard kind == .text, !isCollapsed else {
            placeholderLabel.isHidden = true
            return
        }
        if textView.string.isEmpty {
            placeholderLabel.stringValue = isLocked ? L("已锁定 · 点击锁图标解锁", "Locked · click the lock to unlock") : L("写点什么…", "Write something…")
            placeholderLabel.isHidden = false
        } else {
            placeholderLabel.isHidden = true
        }
    }

    func setLocked(_ locked: Bool) {
        isLocked = locked
        textView.isEditable = !locked
        textView.isSelectable = true
        header.setLocked(locked)
        todoView?.setLocked(locked)
        drawingView?.setLocked(locked)
        gripView.isHidden = locked || isCollapsed
        updatePlaceholder()
        hideTooltip()
    }

    // MARK: - Tooltip bubble

    func showTooltip(_ text: String?, from anchor: NSView) {
        hideTooltip()
        guard let text, !text.isEmpty else { return }

        let bubble = TooltipBubbleView(text: text)
        addSubview(bubble)
        let width = min(max(bubble.preferredWidth, 40), max(40, bounds.width - 12))
        let height: CGFloat = 20
        let anchorRect = anchor.convert(anchor.bounds, to: self)
        var x = anchorRect.midX - width / 2
        x = max(6, min(x, bounds.width - width - 6))
        // Footer controls (mode switch) sit below the content; put their bubble
        // above the footer. Header controls keep the bubble below.
        let belowY = anchorRect.minY - height - 6
        let aboveY = anchorRect.maxY + 6
        let preferredY = belowY >= NoteLayout.footerHeight + 2 ? belowY : aboveY
        let y = max(4, min(preferredY, bounds.height - height - 4))
        bubble.frame = NSRect(x: x, y: y, width: width, height: height)
        bubble.layoutSubtreeIfNeeded()
        tooltipBubble = bubble
    }

    func hideTooltip() {
        tooltipBubble?.removeFromSuperview()
        tooltipBubble = nil
    }

    func setCollapsed(_ collapsed: Bool) {
        isCollapsed = collapsed
        hideTooltip()
        scrollView.isHidden = collapsed || kind != .text
        todoView?.isHidden = collapsed || kind != .todo
        drawingView?.isHidden = collapsed || kind != .drawing
        footerLabel.isHidden = collapsed
        modeSwitcher.isHidden = collapsed
        gripView.isHidden = collapsed || isLocked
        if collapsed {
            placeholderLabel.isHidden = true
        } else {
            updatePlaceholder()
        }
    }

    func setControlsHighlighted(_ highlighted: Bool) {
        header.setControlsHighlighted(highlighted)
        footerLabel.alphaValue = highlighted ? 0.9 : 0.7
    }

    // MARK: - Hover

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let hoverArea {
            removeTrackingArea(hoverArea)
        }
        let area = NSTrackingArea(
            rect: .zero,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        hoverArea = area
    }

    override func mouseEntered(with event: NSEvent) {
        setControlsHighlighted(true)
    }

    override func mouseExited(with event: NSEvent) {
        setControlsHighlighted(false)
        hideTooltip()
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }
}

/// A small tooltip drawn inside the note window, so it also works while the note
/// floats over another app's full-screen Space.
final class TooltipBubbleView: NSView {
    private let text: String
    private let label: NSTextField
    private let font = NSFont.systemFont(ofSize: 10.5, weight: .medium)

    var preferredWidth: CGFloat {
        let measured = (text as NSString).size(withAttributes: [.font: font]).width
        return ceil(measured) + 24
    }

    init(text: String) {
        self.text = text
        self.label = NSTextField(labelWithString: text)
        super.init(frame: .zero)
        wantsLayer = true
        layer?.backgroundColor = NSColor(calibratedWhite: 0.12, alpha: 0.94).cgColor
        layer?.cornerRadius = 5
        layer?.masksToBounds = true
        layer?.borderWidth = 0.5
        layer?.borderColor = NSColor.white.withAlphaComponent(0.16).cgColor

        label.font = font
        label.textColor = .white
        label.alignment = .center
        label.lineBreakMode = .byTruncatingTail
        label.usesSingleLineMode = true
        addSubview(label)
    }

    override func layout() {
        super.layout()
        label.frame = NSRect(x: 8, y: (bounds.height - 14) / 2, width: max(0, bounds.width - 16), height: 14)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }
}

/// Decorative (non-interactive) resize grip in the bottom-right corner.
final class ResizeGripView: NSView {
    var tint: NSColor = .black {
        didSet { needsDisplay = true }
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }

    override func draw(_ dirtyRect: NSRect) {
        tint.withAlphaComponent(0.22).setStroke()
        let path = NSBezierPath()
        path.lineWidth = 1.1
        path.lineCapStyle = .round
        path.move(to: NSPoint(x: 1, y: 8))
        path.line(to: NSPoint(x: 8, y: 1))
        path.move(to: NSPoint(x: 4, y: 10))
        path.line(to: NSPoint(x: 10, y: 4))
        path.move(to: NSPoint(x: 8, y: 10))
        path.line(to: NSPoint(x: 10, y: 8))
        path.stroke()
    }
}
