import AppKit

protocol NoteHeaderViewDelegate: AnyObject {
    func headerRequestedClose()
    func headerRequestedToggleCollapse()
    func headerRequestedModeMenu(from view: NSView)
    func headerRequestedColorMenu(from view: NSView)
    func headerRequestedFormatMenu(from view: NSView)
    func headerRequestedMoreMenu(from view: NSView)
    func headerRequestedToggleLock()
    func headerRequestedTooltip(_ text: String?, from view: NSView)
}

/// A borderless icon button with a subtle hover highlight.
final class HoverIconButton: NSButton {
    private var hoverArea: NSTrackingArea?
    private(set) var isHovered = false
    private(set) var tooltipText = ""
    var hoverHandler: ((Bool) -> Void)?

    init(symbol: String, tooltip: String, pointSize: CGFloat = 11.5) {
        super.init(frame: .zero)
        configure(tooltip: tooltip)
        let config = NSImage.SymbolConfiguration(pointSize: pointSize, weight: .medium)
        image = NSImage(systemSymbolName: symbol, accessibilityDescription: tooltip)?
            .withSymbolConfiguration(config)
        image?.isTemplate = true
        imageScaling = .scaleProportionallyDown
    }

    init(image: NSImage, tooltip: String) {
        super.init(frame: .zero)
        configure(tooltip: tooltip)
        self.image = image
        self.image?.isTemplate = false
        imageScaling = .scaleProportionallyDown
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func configure(tooltip: String) {
        isBordered = false
        bezelStyle = .regularSquare
        imagePosition = .imageOnly
        setButtonType(.momentaryChange)
        refusesFirstResponder = true
        translatesAutoresizingMaskIntoConstraints = false
        setTooltip(tooltip)
    }

    func setTooltip(_ text: String) {
        tooltipText = text
        // Use our own bubble inside the note window: macOS tooltip windows do not
        // follow a floating note into another app's full-screen Space.
        toolTip = nil
        setAccessibilityHelp(text)
    }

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
        isHovered = true
        needsDisplay = true
        hoverHandler?(true)
    }

    override func mouseExited(with event: NSEvent) {
        isHovered = false
        needsDisplay = true
        hoverHandler?(false)
    }

    override func draw(_ dirtyRect: NSRect) {
        if isHovered {
            NSColor.black.withAlphaComponent(0.075).setFill()
            NSBezierPath(roundedRect: bounds.insetBy(dx: 1, dy: 1), xRadius: 5, yRadius: 5).fill()
        }
        super.draw(dirtyRect)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }
}

/// The colored strip at the top of a note: drag handle plus hover controls.
final class NoteHeaderView: NSView {
    weak var delegate: NoteHeaderViewDelegate?

    private let closeButton = HoverIconButton(symbol: "xmark", tooltip: L("关闭便签", "Close note"), pointSize: 9.5)
    private let lockButton = HoverIconButton(symbol: "lock.fill", tooltip: L("已锁定，点击解锁", "Locked — click to unlock"), pointSize: 10)
    private let modeButton = HoverIconButton(symbol: "pin.fill", tooltip: L("窗口层级", "Window level"))
    private let colorButton = HoverIconButton(image: AppImages.swatch(.yellow), tooltip: L("便签颜色", "Note color"))
    private let formatButton = HoverIconButton(symbol: "textformat", tooltip: L("文字格式", "Text formatting"), pointSize: 11)
    private let moreButton = HoverIconButton(symbol: "ellipsis", tooltip: L("更多", "More"), pointSize: 12)

    private var noteColor: NoteColor = .yellow
    private var floatMode: FloatMode = .normal
    private var highlighted = false
    private(set) var isLocked = false
    private var formatHidden = false
    private var tooltipWorkItem: DispatchWorkItem?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setup()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setup() {
        wantsLayer = false
        setupButton(closeButton, action: #selector(closeTapped))
        setupButton(lockButton, action: #selector(lockTapped))
        setupButton(modeButton, action: #selector(modeTapped))
        setupButton(colorButton, action: #selector(colorTapped))
        setupButton(formatButton, action: #selector(formatTapped))
        setupButton(moreButton, action: #selector(moreTapped))

        closeButton.setAccessibilityLabel(L("关闭便签", "Close note"))
        lockButton.setAccessibilityLabel(L("解锁便签", "Unlock note"))
        modeButton.setAccessibilityLabel(L("窗口层级", "Window level"))
        colorButton.setAccessibilityLabel(L("便签颜色", "Note color"))
        formatButton.setAccessibilityLabel(L("文字格式", "Text formatting"))
        moreButton.setAccessibilityLabel(L("更多操作", "More actions"))

        addSubview(closeButton)
        addSubview(lockButton)
        addSubview(modeButton)
        addSubview(colorButton)
        addSubview(formatButton)
        addSubview(moreButton)

        NSLayoutConstraint.activate([
            closeButton.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            closeButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            closeButton.widthAnchor.constraint(equalToConstant: 20),
            closeButton.heightAnchor.constraint(equalToConstant: 20),

            moreButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
            moreButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            moreButton.widthAnchor.constraint(equalToConstant: 22),
            moreButton.heightAnchor.constraint(equalToConstant: 22),

            formatButton.trailingAnchor.constraint(equalTo: moreButton.leadingAnchor, constant: -1),
            formatButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            formatButton.widthAnchor.constraint(equalToConstant: 22),
            formatButton.heightAnchor.constraint(equalToConstant: 22),

            colorButton.trailingAnchor.constraint(equalTo: formatButton.leadingAnchor, constant: -1),
            colorButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            colorButton.widthAnchor.constraint(equalToConstant: 22),
            colorButton.heightAnchor.constraint(equalToConstant: 22),

            modeButton.trailingAnchor.constraint(equalTo: colorButton.leadingAnchor, constant: -1),
            modeButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            modeButton.widthAnchor.constraint(equalToConstant: 22),
            modeButton.heightAnchor.constraint(equalToConstant: 22),

            lockButton.trailingAnchor.constraint(equalTo: modeButton.leadingAnchor, constant: -1),
            lockButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            lockButton.widthAnchor.constraint(equalToConstant: 20),
            lockButton.heightAnchor.constraint(equalToConstant: 20)
        ])

        for button in [closeButton, lockButton, modeButton, colorButton, formatButton, moreButton] {
            button.hoverHandler = { [weak self, weak button] hovering in
                guard let self, let button else { return }
                self.buttonHoverChanged(button, hovering: hovering)
            }
        }

        setControlsHighlighted(false)
    }

    private func setupButton(_ button: NSButton, action: Selector) {
        button.target = self
        button.action = action
    }

    func apply(noteColor: NoteColor, floatMode: FloatMode) {
        self.noteColor = noteColor
        self.floatMode = floatMode
        let tint = noteColor.text
        [lockButton, modeButton, colorButton, formatButton, moreButton].forEach {
            $0.contentTintColor = tint
        }
        closeButton.contentTintColor = tint.withAlphaComponent(0.75)

        colorButton.image = AppImages.swatch(noteColor.background, diameter: 13, withWhiteRing: true)
        colorButton.setTooltip("\(L("便签颜色", "Note color")): \(noteColor.displayName)")

        if let image = floatMode.makeSymbolImage(pointSize: 11.5) {
            modeButton.image = image
        }
        modeButton.setTooltip("\(L("窗口层级", "Window level")): \(floatMode.title)\n\(floatMode.detail)")

        needsDisplay = true
    }

    func refreshLocalization() {
        hideTooltip()
        closeButton.setTooltip(L("关闭便签", "Close note"))
        closeButton.setAccessibilityLabel(L("关闭便签", "Close note"))
        lockButton.setTooltip(isLocked ? L("已锁定，点击解锁", "Locked — click to unlock") : L("锁定便签", "Lock note"))
        lockButton.setAccessibilityLabel(L("解锁便签", "Unlock note"))
        modeButton.setAccessibilityLabel(L("窗口层级", "Window level"))
        colorButton.setAccessibilityLabel(L("便签颜色", "Note color"))
        formatButton.setTooltip(L("文字格式", "Text formatting"))
        formatButton.setAccessibilityLabel(L("文字格式", "Text formatting"))
        moreButton.setTooltip(L("更多", "More"))
        moreButton.setAccessibilityLabel(L("更多操作", "More actions"))
        apply(noteColor: noteColor, floatMode: floatMode)
    }

    func setControlsHighlighted(_ highlighted: Bool) {
        if !highlighted {
            hideTooltip()
        }
        guard highlighted != self.highlighted else { return }
        self.highlighted = highlighted
        closeButton.isHidden = !highlighted || isLocked
        let alpha: CGFloat = highlighted ? 1.0 : 0.55
        [modeButton, colorButton, formatButton, moreButton].forEach { $0.alphaValue = alpha }
        lockButton.alphaValue = highlighted ? 1.0 : 0.85
    }

    func setLocked(_ locked: Bool) {
        hideTooltip()
        isLocked = locked
        lockButton.isHidden = !locked
        lockButton.setTooltip(locked ? L("已锁定，点击解锁", "Locked — click to unlock") : L("锁定便签", "Lock note"))
        lockButton.alphaValue = highlighted ? 1.0 : 0.85
        formatButton.isEnabled = !locked && !formatHidden
        formatButton.alphaValue = formatHidden ? 0 : (locked ? 0.28 : (highlighted ? 1.0 : 0.55))
        closeButton.isHidden = !highlighted || locked
        needsDisplay = true
    }

    func setFormatHidden(_ hidden: Bool) {
        formatHidden = hidden
        formatButton.isHidden = hidden
        formatButton.isEnabled = !hidden && !isLocked
        formatButton.alphaValue = hidden ? 0 : (isLocked ? 0.28 : (highlighted ? 1.0 : 0.55))
    }

    // MARK: - Drawing

    override func draw(_ dirtyRect: NSRect) {
        noteColor.header.setFill()
        NSBezierPath(rect: bounds).fill()

        let separator = NSRect(x: 0, y: 0, width: bounds.width, height: 1)
        noteColor.text.withAlphaComponent(0.10).setFill()
        NSBezierPath(rect: separator).fill()
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func mouseDown(with event: NSEvent) {
        hideTooltip()
        guard !isLocked else { return }
        if event.clickCount == 2 {
            delegate?.headerRequestedToggleCollapse()
            return
        }
        window?.performDrag(with: event)
    }

    // MARK: - Tooltip

    private func buttonHoverChanged(_ button: HoverIconButton, hovering: Bool) {
        tooltipWorkItem?.cancel()
        tooltipWorkItem = nil

        guard hovering else {
            delegate?.headerRequestedTooltip(nil, from: button)
            return
        }

        let text = button.tooltipText.components(separatedBy: "\n").first ?? button.tooltipText
        guard !text.isEmpty else { return }
        let work = DispatchWorkItem { [weak self, weak button] in
            guard let self, let button, button.isHovered, !button.isHidden else { return }
            self.delegate?.headerRequestedTooltip(text, from: button)
        }
        tooltipWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: work)
    }

    func hideTooltip() {
        tooltipWorkItem?.cancel()
        tooltipWorkItem = nil
        delegate?.headerRequestedTooltip(nil, from: self)
    }

    // MARK: - Actions

    @objc private func closeTapped() {
        hideTooltip()
        delegate?.headerRequestedClose()
    }

    @objc private func modeTapped() {
        hideTooltip()
        delegate?.headerRequestedModeMenu(from: modeButton)
    }

    @objc private func colorTapped() {
        hideTooltip()
        delegate?.headerRequestedColorMenu(from: colorButton)
    }

    @objc private func formatTapped() {
        hideTooltip()
        delegate?.headerRequestedFormatMenu(from: formatButton)
    }

    @objc private func moreTapped() {
        hideTooltip()
        delegate?.headerRequestedMoreMenu(from: moreButton)
    }

    @objc private func lockTapped() {
        hideTooltip()
        delegate?.headerRequestedToggleLock()
    }
}
