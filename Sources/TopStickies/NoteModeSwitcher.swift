import AppKit

/// Three small footer buttons that switch one note between text, todo and drawing.
final class NoteModeSwitcher: NSView {
    var onSelect: ((NoteKind) -> Void)?
    var onTooltip: ((String?, NSView) -> Void)?
    private var buttons: [NoteKind: ModeButton] = [:]
    private(set) var selectedKind: NoteKind = .text
    private var tooltipWorkItem: DispatchWorkItem?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setup()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setup() {
        let stack = NSStackView()
        stack.orientation = .horizontal
        stack.spacing = 2
        stack.alignment = .centerY
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)

        for kind in NoteKind.allCases {
            let button = ModeButton(kind: kind)
            button.target = self
            button.action = #selector(buttonTapped(_:))
            button.onHoverChanged = { [weak self, weak button] hovering in
                guard let self, let button else { return }
                self.hoverChanged(hovering, button: button)
            }
            stack.addArrangedSubview(button)
            buttons[kind] = button
        }

        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
        setSelected(.text)
    }

    func setSelected(_ kind: NoteKind) {
        selectedKind = kind
        for (buttonKind, button) in buttons {
            button.isSelected = buttonKind == kind
        }
    }

    func refreshLocalization() {
        for (kind, button) in buttons {
            button.setAccessibilityLabel(L("\(kind.displayName)模式", "\(kind.displayName) mode"))
            button.setAccessibilityHelp(L("\(kind.displayName)模式", "\(kind.displayName) mode"))
        }
    }

    private func hoverChanged(_ hovering: Bool, button: ModeButton) {
        tooltipWorkItem?.cancel()
        tooltipWorkItem = nil
        guard hovering else {
            onTooltip?(nil, button)
            return
        }
        let work = DispatchWorkItem { [weak self, weak button] in
            guard let self, let button else { return }
            self.onTooltip?(L("\(button.kind.displayName)模式", "\(button.kind.displayName) mode"), button)
        }
        tooltipWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: work)
    }

    @objc private func buttonTapped(_ sender: ModeButton) {
        tooltipWorkItem?.cancel()
        tooltipWorkItem = nil
        onTooltip?(nil, sender)
        setSelected(sender.kind)
        onSelect?(sender.kind)
    }
}

final class ModeButton: NSButton {
    let kind: NoteKind
    private(set) var isHovered = false
    var onHoverChanged: ((Bool) -> Void)?
    private var hoverArea: NSTrackingArea?
    var isSelected = false {
        didSet {
            alphaValue = isSelected ? 1.0 : 0.5
            needsDisplay = true
        }
    }

    init(kind: NoteKind) {
        self.kind = kind
        super.init(frame: .zero)
        isBordered = false
        bezelStyle = .regularSquare
        setButtonType(.momentaryChange)
        refusesFirstResponder = true
        imagePosition = .imageOnly
        let config = NSImage.SymbolConfiguration(pointSize: 11, weight: .medium)
        image = NSImage(systemSymbolName: kind.symbolName, accessibilityDescription: kind.displayName)?
            .withSymbolConfiguration(config)
        image?.isTemplate = true
        contentTintColor = .labelColor
        setAccessibilityLabel(L("\(kind.displayName)模式", "\(kind.displayName) mode"))
        setAccessibilityHelp(L("\(kind.displayName)模式", "\(kind.displayName) mode"))
        translatesAutoresizingMaskIntoConstraints = false
        widthAnchor.constraint(equalToConstant: 18).isActive = true
        heightAnchor.constraint(equalToConstant: 18).isActive = true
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
        onHoverChanged?(true)
    }

    override func mouseExited(with event: NSEvent) {
        isHovered = false
        onHoverChanged?(false)
    }

    override func draw(_ dirtyRect: NSRect) {
        if isSelected {
            let path = NSBezierPath(roundedRect: bounds.insetBy(dx: 1, dy: 1), xRadius: 4, yRadius: 4)
            NSColor.controlAccentColor.withAlphaComponent(0.18).setFill()
            path.fill()
            NSColor.controlAccentColor.setStroke()
            path.lineWidth = 1
            path.stroke()
        }
        super.draw(dirtyRect)
    }
}
