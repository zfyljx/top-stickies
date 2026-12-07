import AppKit
import ServiceManagement

final class SettingsWindowController: NSWindowController {
    private let contentController = SettingsViewController()

    init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 460, height: 640),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "TopStickies 设置"
        window.isReleasedWhenClosed = false
        window.level = .modalPanel
        window.contentViewController = contentController
        window.center()
        super.init(window: window)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

private enum HotKeySlot: CaseIterable {
    case newNote
    case toggleAll
    case search

    var title: String {
        switch self {
        case .newNote: return "新建便签"
        case .toggleAll: return "显示/隐藏"
        case .search: return "搜索便签"
        }
    }

    var hotKey: HotKey {
        switch self {
        case .newNote: return Preferences.newNoteHotKey
        case .toggleAll: return Preferences.toggleAllHotKey
        case .search: return Preferences.searchHotKey
        }
    }

    func setHotKey(_ hotKey: HotKey) {
        switch self {
        case .newNote: Preferences.newNoteHotKey = hotKey
        case .toggleAll: Preferences.toggleAllHotKey = hotKey
        case .search: Preferences.searchHotKey = hotKey
        }
    }

    var defaultHotKey: HotKey {
        switch self {
        case .newNote: return .defaultNewNote
        case .toggleAll: return .defaultToggleAll
        case .search: return .defaultSearch
        }
    }
}

final class SettingsViewController: NSViewController {
    private var colorPopup: NSPopUpButton!
    private var modePopup: NSPopUpButton!
    private var fontPopup: NSPopUpButton!
    private var fontSizeSlider: NSSlider!
    private var fontSizeValue: NSTextField!
    private var opacitySlider: NSSlider!
    private var opacityValue: NSTextField!
    private var launchCheckbox: NSButton!
    private var launchHint: NSTextField!
    private var newNoteRecorder: ShortcutRecorderView!
    private var toggleRecorder: ShortcutRecorderView!
    private var searchRecorder: ShortcutRecorderView!

    override func viewWillDisappear() {
        super.viewWillDisappear()
        newNoteRecorder?.cancelRecording()
        toggleRecorder?.cancelRecording()
        searchRecorder?.cancelRecording()
    }

    override func loadView() {
        let root = NSView(frame: NSRect(x: 0, y: 0, width: 460, height: 640))

        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 9
        stack.translatesAutoresizingMaskIntoConstraints = false

        // New note section
        stack.addArrangedSubview(sectionLabel("新建便签"))
        stack.addArrangedSubview(noteGrid())

        // Behavior
        stack.setCustomSpacing(20, after: stack.arrangedSubviews.last!)
        stack.addArrangedSubview(sectionLabel("行为"))
        launchCheckbox = NSButton(
            checkboxWithTitle: "登录时自动启动",
            target: self,
            action: #selector(toggleLaunchAtLogin(_:))
        )
        launchCheckbox.font = NSFont.systemFont(ofSize: 12)
        stack.addArrangedSubview(launchCheckbox)

        launchHint = wrappingLabel("", font: NSFont.systemFont(ofSize: 11), color: .secondaryLabelColor)
        launchHint.isHidden = true
        stack.addArrangedSubview(launchHint)

        let noteHint = wrappingLabel(
            "「浮于全屏」会让便签出现在所有桌面，并覆盖其他 App 的全屏空间；可在每张便签顶部单独切换。",
            font: NSFont.systemFont(ofSize: 11),
            color: .secondaryLabelColor
        )
        stack.addArrangedSubview(noteHint)
        noteHint.widthAnchor.constraint(equalToConstant: 400).isActive = true

        // Shortcuts
        stack.setCustomSpacing(20, after: stack.arrangedSubviews.last!)
        stack.addArrangedSubview(sectionLabel("全局快捷键"))

        newNoteRecorder = makeRecorder(for: .newNote)
        toggleRecorder = makeRecorder(for: .toggleAll)
        searchRecorder = makeRecorder(for: .search)

        stack.addArrangedSubview(recorderRow("新建便签", recorder: newNoteRecorder))
        stack.addArrangedSubview(recorderRow("显示/隐藏", recorder: toggleRecorder))
        stack.addArrangedSubview(recorderRow("搜索便签", recorder: searchRecorder))

        let shortcutHint = wrappingLabel(
            "点击快捷键后按下新的组合（需包含 ⌃ / ⌥ / ⌘），Esc 取消。文字格式仍为 ⌘B / ⌘I / ⌘U。",
            font: NSFont.systemFont(ofSize: 11),
            color: .secondaryLabelColor
        )
        shortcutHint.widthAnchor.constraint(equalToConstant: 400).isActive = true
        stack.addArrangedSubview(shortcutHint)

        let resetButton = NSButton(title: "恢复默认快捷键", target: self, action: #selector(resetHotKeys))
        resetButton.isBordered = false
        resetButton.font = NSFont.systemFont(ofSize: 11)
        resetButton.contentTintColor = .linkColor
        stack.addArrangedSubview(resetButton)

        // Data
        stack.setCustomSpacing(20, after: stack.arrangedSubviews.last!)
        stack.addArrangedSubview(sectionLabel("数据"))
        let dataRow = NSStackView()
        dataRow.orientation = .horizontal
        dataRow.spacing = 8
        let dataLabel = secondaryLabel("便签保存在本地的 Application Support 中")
        dataRow.addArrangedSubview(dataLabel)
        let openButton = NSButton(title: "在 Finder 中显示", target: self, action: #selector(openDataFolder))
        openButton.controlSize = .small
        openButton.bezelStyle = .rounded
        dataRow.addArrangedSubview(openButton)
        stack.addArrangedSubview(dataRow)

        // Footer
        stack.setCustomSpacing(22, after: stack.arrangedSubviews.last!)
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.1.0"
        let footer = wrappingLabel(
            "TopStickies \(version)   ·   本地保存，不上传任何数据",
            font: NSFont.systemFont(ofSize: 10.5),
            color: .tertiaryLabelColor
        )
        stack.addArrangedSubview(footer)

        root.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: root.topAnchor, constant: 22),
            stack.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: root.trailingAnchor, constant: -24)
        ])

        view = root
        refreshLaunchState()
    }

    private func noteGrid() -> NSGridView {
        colorPopup = NSPopUpButton(frame: .zero, pullsDown: false)
        colorPopup.addItems(withTitles: NoteColor.allCases.map { $0.displayName })
        for (index, color) in NoteColor.allCases.enumerated() {
            colorPopup.item(at: index)?.image = AppImages.colorDot(color.background, diameter: 9)
        }
        colorPopup.selectItem(at: NoteColor.allCases.firstIndex(of: Preferences.defaultColor) ?? 0)
        colorPopup.target = self
        colorPopup.action = #selector(defaultColorChanged)
        colorPopup.widthAnchor.constraint(equalToConstant: 210).isActive = true

        modePopup = NSPopUpButton(frame: .zero, pullsDown: false)
        modePopup.addItems(withTitles: FloatMode.allCases.map { $0.title })
        if let index = FloatMode.allCases.firstIndex(of: Preferences.defaultFloatMode) {
            modePopup.selectItem(at: index)
        }
        modePopup.target = self
        modePopup.action = #selector(defaultModeChanged)
        modePopup.widthAnchor.constraint(equalToConstant: 210).isActive = true

        fontPopup = NSPopUpButton(frame: .zero, pullsDown: false)
        fontPopup.addItems(withTitles: AppFontChoice.allCases.map { $0.displayName })
        if let index = AppFontChoice.allCases.firstIndex(of: Preferences.fontChoice) {
            fontPopup.selectItem(at: index)
        }
        fontPopup.target = self
        fontPopup.action = #selector(defaultFontChanged)
        fontPopup.widthAnchor.constraint(equalToConstant: 210).isActive = true

        fontSizeSlider = NSSlider(
            value: Double(Preferences.fontSize),
            minValue: 10,
            maxValue: 24,
            target: self,
            action: #selector(fontSizeChanged)
        )
        fontSizeSlider.isContinuous = true
        fontSizeSlider.widthAnchor.constraint(equalToConstant: 170).isActive = true

        fontSizeValue = valueLabel("\(Int(Preferences.fontSize)) pt")
        let fontRow = NSStackView(views: [fontSizeSlider, fontSizeValue])
        fontRow.orientation = .horizontal
        fontRow.spacing = 8
        fontRow.alignment = .centerY

        opacitySlider = NSSlider(
            value: Preferences.defaultOpacity * 100,
            minValue: 60,
            maxValue: 100,
            target: self,
            action: #selector(opacityChanged)
        )
        opacitySlider.isContinuous = true
        opacitySlider.widthAnchor.constraint(equalToConstant: 170).isActive = true

        opacityValue = valueLabel("\(Int(Preferences.defaultOpacity * 100))%")
        let opacityRow = NSStackView(views: [opacitySlider, opacityValue])
        opacityRow.orientation = .horizontal
        opacityRow.spacing = 8
        opacityRow.alignment = .centerY

        let grid = NSGridView(views: [
            [rowLabel("默认颜色"), colorPopup],
            [rowLabel("默认层级"), modePopup],
            [rowLabel("默认字体"), fontPopup],
            [rowLabel("字号"), fontRow],
            [rowLabel("不透明度"), opacityRow]
        ])
        grid.rowSpacing = 12
        grid.columnSpacing = 14
        grid.column(at: 0).xPlacement = .trailing
        grid.column(at: 1).xPlacement = .leading
        return grid
    }

    // MARK: - Controls

    private func sectionLabel(_ text: String) -> NSTextField {
        let field = NSTextField(labelWithString: text)
        field.font = NSFont.systemFont(ofSize: 11, weight: .semibold)
        field.textColor = .secondaryLabelColor
        return field
    }

    private func rowLabel(_ text: String) -> NSTextField {
        let field = NSTextField(labelWithString: text)
        field.font = NSFont.systemFont(ofSize: 12)
        field.alignment = .right
        field.widthAnchor.constraint(equalToConstant: 76).isActive = true
        return field
    }

    private func secondaryLabel(_ text: String) -> NSTextField {
        let field = NSTextField(labelWithString: text)
        field.font = NSFont.systemFont(ofSize: 12)
        field.textColor = .secondaryLabelColor
        return field
    }

    private func valueLabel(_ text: String) -> NSTextField {
        let field = NSTextField(labelWithString: text)
        field.font = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        field.textColor = .secondaryLabelColor
        field.widthAnchor.constraint(equalToConstant: 38).isActive = true
        return field
    }

    private func wrappingLabel(_ text: String, font: NSFont, color: NSColor) -> NSTextField {
        let field = NSTextField(wrappingLabelWithString: text)
        field.font = font
        field.textColor = color
        field.preferredMaxLayoutWidth = 400
        return field
    }

    // MARK: - Actions

    @objc private func defaultColorChanged() {
        let index = colorPopup.indexOfSelectedItem
        guard index >= 0, index < NoteColor.allCases.count else { return }
        Preferences.defaultColor = NoteColor.allCases[index]
        Preferences.clearRememberedColor()
    }

    @objc private func defaultModeChanged() {
        let index = modePopup.indexOfSelectedItem
        guard index >= 0, index < FloatMode.allCases.count else { return }
        Preferences.defaultFloatMode = FloatMode.allCases[index]
    }

    @objc private func defaultFontChanged() {
        let index = fontPopup.indexOfSelectedItem
        guard index >= 0, index < AppFontChoice.allCases.count else { return }
        Preferences.fontChoice = AppFontChoice.allCases[index]
    }

    @objc private func fontSizeChanged() {
        let value = CGFloat(fontSizeSlider.doubleValue.rounded())
        Preferences.fontSize = value
        fontSizeValue.stringValue = "\(Int(value)) pt"
    }

    @objc private func opacityChanged() {
        let value = opacitySlider.doubleValue.rounded()
        Preferences.defaultOpacity = value / 100
        opacityValue.stringValue = "\(Int(value))%"
    }

    @objc private func openDataFolder() {
        try? FileManager.default.createDirectory(at: NoteStore.shared.directory, withIntermediateDirectories: true)
        NSWorkspace.shared.open(NoteStore.shared.directory)
    }

    @objc private func toggleLaunchAtLogin(_ sender: NSButton) {
        let enable = sender.state == .on
        do {
            if enable {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            sender.state = enable ? .off : .on
            let alert = NSAlert()
            alert.messageText = enable ? "无法开启开机自启" : "无法关闭开机自启"
            alert.informativeText = """
            \(error.localizedDescription)

            提示：把 TopStickies 移到「应用程序」文件夹后再试一次。
            """
            alert.addButton(withTitle: "好")
            alert.runModal()
        }
        refreshLaunchState()
    }

    private func makeRecorder(for slot: HotKeySlot) -> ShortcutRecorderView {
        let recorder = ShortcutRecorderView(hotKey: slot.hotKey)
        recorder.onCommit = { [weak self] hotKey in
            self?.commitHotKey(hotKey, for: slot)
        }
        return recorder
    }

    private func recorder(for slot: HotKeySlot) -> ShortcutRecorderView {
        switch slot {
        case .newNote: return newNoteRecorder
        case .toggleAll: return toggleRecorder
        case .search: return searchRecorder
        }
    }

    private func recorderRow(_ title: String, recorder: ShortcutRecorderView) -> NSStackView {
        let label = rowLabel(title)
        let row = NSStackView(views: [label, recorder])
        row.orientation = .horizontal
        row.spacing = 10
        row.alignment = .centerY
        return row
    }

    private func commitHotKey(_ hotKey: HotKey, for slot: HotKeySlot) {
        for other in HotKeySlot.allCases where other != slot {
            guard !hotKey.conflicts(with: other.hotKey) else {
                showAlert("快捷键重复", "这个组合已经用于「\(other.title)」，请换一个。")
                return
            }
        }
        guard hotKey.hasActivationModifier else {
            showAlert("需要修饰键", "全局快捷键至少需要包含 ⌃、⌥ 或 ⌘。")
            return
        }

        let previous = slot.hotKey
        slot.setHotKey(hotKey)

        guard let app = NSApp.delegate as? AppDelegate else {
            recorder(for: slot).hotKey = hotKey
            return
        }

        if app.applyHotKeys() {
            recorder(for: slot).hotKey = hotKey
        } else {
            slot.setHotKey(previous)
            app.applyHotKeys()
            recorder(for: slot).hotKey = previous
            showAlert("无法注册这个快捷键", "它可能已被系统或其他 App 占用，请换一个组合。")
        }
    }

    @objc private func resetHotKeys() {
        let previous = HotKeySlot.allCases.map { $0.hotKey }
        for slot in HotKeySlot.allCases {
            slot.setHotKey(slot.defaultHotKey)
        }

        if let app = NSApp.delegate as? AppDelegate, app.applyHotKeys() {
            for slot in HotKeySlot.allCases {
                recorder(for: slot).hotKey = slot.defaultHotKey
            }
        } else {
            for (index, slot) in HotKeySlot.allCases.enumerated() {
                slot.setHotKey(previous[index])
            }
            (NSApp.delegate as? AppDelegate)?.applyHotKeys()
            for (index, slot) in HotKeySlot.allCases.enumerated() {
                recorder(for: slot).hotKey = previous[index]
            }
            showAlert("无法恢复默认快捷键", "默认组合可能已被系统或其他 App 占用。")
        }
    }

    private func showAlert(_ title: String, _ message: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: "好")
        if let window = view.window {
            alert.beginSheetModal(for: window, completionHandler: nil)
        } else {
            alert.runModal()
        }
    }

    private func refreshLaunchState() {
        let status = SMAppService.mainApp.status
        switch status {
        case .enabled:
            launchCheckbox.state = .on
            launchHint.isHidden = true
        case .requiresApproval:
            launchCheckbox.state = .on
            launchHint.isHidden = false
            launchHint.stringValue = "已在系统设置中登记，请在「登录项」里允许 TopStickies。"
        default:
            launchCheckbox.state = .off
            launchHint.isHidden = true
        }
    }
}
