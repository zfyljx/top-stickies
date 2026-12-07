import AppKit
import Carbon.HIToolbox

/// A small click-to-record control for a global shortcut.
final class ShortcutRecorderView: NSView {
    var hotKey: HotKey {
        didSet { updateLabel() }
    }

    /// Called with the newly recorded combination. The owner validates, persists,
    /// applies it and updates `hotKey` (or reverts it).
    var onCommit: ((HotKey) -> Void)?

    private let label = NSTextField(labelWithString: "")
    private var isRecording = false
    private var keyMonitor: Any?
    private var mouseMonitor: Any?
    private var resignObserver: NSObjectProtocol?

    init(hotKey: HotKey) {
        self.hotKey = hotKey
        super.init(frame: .zero)
        setup()
        updateLabel()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        stopRecording()
    }

    private func setup() {
        translatesAutoresizingMaskIntoConstraints = false
        setAccessibilityRole(.button)
        setAccessibilityLabel(L("录制全局快捷键", "Record global shortcut"))
        toolTip = L("点击后按下新的组合键", "Click, then press a new shortcut")

        label.isEditable = false
        label.isSelectable = false
        label.isBordered = false
        label.drawsBackground = false
        label.alignment = .center
        label.font = NSFont.monospacedSystemFont(ofSize: 12, weight: .medium)
        label.textColor = .labelColor
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)
        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: centerXAnchor),
            label.centerYAnchor.constraint(equalTo: centerYAnchor),
            label.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 8),
            label.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -8)
        ])
    }

    override var intrinsicContentSize: NSSize {
        NSSize(width: 128, height: 26)
    }

    override var acceptsFirstResponder: Bool {
        true
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .pointingHand)
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        bounds.contains(point) ? self : nil
    }

    override func draw(_ dirtyRect: NSRect) {
        let path = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 6, yRadius: 6)
        if isRecording {
            NSColor.controlAccentColor.withAlphaComponent(0.12).setFill()
        } else {
            NSColor.textBackgroundColor.setFill()
        }
        path.fill()
        (isRecording ? NSColor.controlAccentColor : NSColor.separatorColor).setStroke()
        path.lineWidth = isRecording ? 1.5 : 1
        path.stroke()
    }

    override func mouseDown(with event: NSEvent) {
        if isRecording {
            stopRecording()
        } else {
            startRecording()
        }
    }

    // MARK: - Recording

    private func startRecording() {
        guard !isRecording else { return }
        isRecording = true
        label.stringValue = L("请按快捷键…", "Press shortcut…")
        label.textColor = .controlAccentColor
        toolTip = L("按下包含 ⌃ / ⌥ / ⌘ 的组合键；Esc 取消", "Press a combination with ⌃, ⌥, or ⌘. Esc cancels.")
        needsDisplay = true

        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { [weak self] event in
            guard let self, self.isRecording else { return event }

            if event.type == .flagsChanged {
                let modifiers = HotKey.carbonModifiers(from: event.modifierFlags)
                self.label.stringValue = modifiers == 0
                    ? L("请按快捷键…", "Press shortcut…")
                    : HotKey.displayModifiers(modifiers) + "…"
                return nil
            }

            if Int(event.keyCode) == kVK_Escape {
                self.stopRecording()
                return nil
            }

            let modifiers = HotKey.carbonModifiers(from: event.modifierFlags)
            guard modifiers & UInt32(controlKey | optionKey | cmdKey) != 0 else {
                NSSound.beep()
                return nil
            }

            let candidate = HotKey(
                keyCode: UInt32(event.keyCode),
                modifiers: modifiers,
                keyLabel: HotKey.keyLabel(for: event)
            )
            self.stopRecording()
            self.onCommit?(candidate)
            self.updateLabel()
            return nil
        }

        mouseMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            guard let self, self.isRecording else { return event }
            let point = self.convert(event.locationInWindow, from: nil)
            if !self.bounds.contains(point) {
                self.stopRecording()
            }
            return event
        }

        if let window {
            resignObserver = NotificationCenter.default.addObserver(
                forName: NSWindow.didResignKeyNotification,
                object: window,
                queue: .main
            ) { [weak self] _ in
                self?.stopRecording()
            }
        }
    }

    func cancelRecording() {
        stopRecording()
    }

    private func stopRecording() {
        guard isRecording else { return }
        isRecording = false
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
            self.keyMonitor = nil
        }
        if let mouseMonitor {
            NSEvent.removeMonitor(mouseMonitor)
            self.mouseMonitor = nil
        }
        if let resignObserver {
            NotificationCenter.default.removeObserver(resignObserver)
            self.resignObserver = nil
        }
        toolTip = L("点击后按下新的组合键", "Click, then press a new shortcut")
        needsDisplay = true
        updateLabel()
    }

    private func updateLabel() {
        guard !isRecording else { return }
        label.stringValue = hotKey.displayString
        label.textColor = .labelColor
        setAccessibilityValue(hotKey.displayString)
    }
}
