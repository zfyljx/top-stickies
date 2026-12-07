import AppKit
import ServiceManagement

final class SettingsWindowController: NSWindowController {
    private let contentController = SettingsViewController()

    init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 460, height: 680),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = L("TopStickies 设置", "TopStickies Settings")
        window.isReleasedWhenClosed = false
        window.level = .modalPanel
        window.contentViewController = contentController
        window.center()
        super.init(window: window)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func languageDidChange() {
        window?.title = L("TopStickies 设置", "TopStickies Settings")
        contentController.rebuildForLanguageChange()
    }
}

private enum HotKeySlot: CaseIterable {
    case newNote
    case toggleAll
    case search

    var title: String {
        switch self {
        case .newNote: return L("新建便签", "New Note")
        case .toggleAll: return L("显示/隐藏", "Show/Hide")
        case .search: return L("搜索便签", "Search Notes")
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
    private var languagePopup: NSPopUpButton!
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
        view = buildView()
    }

    func rebuildForLanguageChange() {
        newNoteRecorder?.cancelRecording()
        toggleRecorder?.cancelRecording()
        searchRecorder?.cancelRecording()
        let window = view.window
        view = buildView()
        view.layoutSubtreeIfNeeded()
        if let window {
            window.contentViewController = self
            window.contentView = view
            window.layoutIfNeeded()
        }
    }

    private func buildView() -> NSView {
        let root = NSView(frame: NSRect(x: 0, y: 0, width: 460, height: 680))

        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 9
        stack.translatesAutoresizingMaskIntoConstraints = false

        // General
        stack.addArrangedSubview(sectionLabel(L("通用", "General")))
        languagePopup = NSPopUpButton(frame: .zero, pullsDown: false)
        languagePopup.addItems(withTitles: AppLanguage.allCases.map { $0.displayName })
        languagePopup.selectItem(at: AppLanguage.allCases.firstIndex(of: AppLanguageManager.current) ?? 0)
        languagePopup.target = self
        languagePopup.action = #selector(languageChanged)
        languagePopup.widthAnchor.constraint(equalToConstant: 210).isActive = true
        let languageRow = NSStackView(views: [rowLabel(L("语言", "Language")), languagePopup])
        languageRow.orientation = .horizontal
        languageRow.spacing = 14
        languageRow.alignment = .centerY
        stack.addArrangedSubview(languageRow)

        // New note section
        stack.setCustomSpacing(20, after: languageRow)
        stack.addArrangedSubview(sectionLabel(L("新建便签", "New Note")))
        stack.addArrangedSubview(noteGrid())

        // Behavior
        stack.setCustomSpacing(20, after: stack.arrangedSubviews.last!)
        stack.addArrangedSubview(sectionLabel(L("行为", "Behavior")))
        launchCheckbox = NSButton(
            checkboxWithTitle: L("登录时自动启动", "Launch at login"),
            target: self,
            action: #selector(toggleLaunchAtLogin(_:))
        )
        launchCheckbox.font = NSFont.systemFont(ofSize: 12)
        stack.addArrangedSubview(launchCheckbox)

        launchHint = wrappingLabel("", font: NSFont.systemFont(ofSize: 11), color: .secondaryLabelColor)
        launchHint.isHidden = true
        stack.addArrangedSubview(launchHint)

        let noteHint = wrappingLabel(
            L("「浮于全屏」会让便签出现在所有桌面，并覆盖其他 App 的全屏空间；可在每张便签顶部单独切换。", "“Above Full Screen” shows a note on every desktop and over full-screen apps. You can change it per note from the note header."),
            font: NSFont.systemFont(ofSize: 11),
            color: .secondaryLabelColor
        )
        stack.addArrangedSubview(noteHint)
        noteHint.widthAnchor.constraint(equalToConstant: 400).isActive = true

        // Shortcuts
        stack.setCustomSpacing(20, after: stack.arrangedSubviews.last!)
        stack.addArrangedSubview(sectionLabel(L("全局快捷键", "Global Shortcuts")))

        newNoteRecorder = makeRecorder(for: .newNote)
        toggleRecorder = makeRecorder(for: .toggleAll)
        searchRecorder = makeRecorder(for: .search)

        stack.addArrangedSubview(recorderRow(L("新建便签", "New Note"), recorder: newNoteRecorder))
        stack.addArrangedSubview(recorderRow(L("显示/隐藏", "Show/Hide"), recorder: toggleRecorder))
        stack.addArrangedSubview(recorderRow(L("搜索便签", "Search Notes"), recorder: searchRecorder))

        let shortcutHint = wrappingLabel(
            L("点击快捷键后按下新的组合（需包含 ⌃ / ⌥ / ⌘），Esc 取消。文字格式仍为 ⌘B / ⌘I / ⌘U。", "Click a shortcut, then press a new combination (must include ⌃, ⌥, or ⌘). Press Esc to cancel. Text formatting remains ⌘B / ⌘I / ⌘U."),
            font: NSFont.systemFont(ofSize: 11),
            color: .secondaryLabelColor
        )
        shortcutHint.widthAnchor.constraint(equalToConstant: 400).isActive = true
        stack.addArrangedSubview(shortcutHint)

        let resetButton = NSButton(title: L("恢复默认快捷键", "Restore Default Shortcuts"), target: self, action: #selector(resetHotKeys))
        resetButton.isBordered = false
        resetButton.font = NSFont.systemFont(ofSize: 11)
        resetButton.contentTintColor = .linkColor
        stack.addArrangedSubview(resetButton)

        // Data
        stack.setCustomSpacing(20, after: stack.arrangedSubviews.last!)
        stack.addArrangedSubview(sectionLabel(L("数据", "Data")))
        let dataRow = NSStackView()
        dataRow.orientation = .horizontal
        dataRow.spacing = 8
        let dataLabel = secondaryLabel(L("便签保存在本地的 Application Support 中", "Notes are stored locally in Application Support"))
        dataRow.addArrangedSubview(dataLabel)
        let openButton = NSButton(title: L("在 Finder 中显示", "Show in Finder"), target: self, action: #selector(openDataFolder))
        openButton.controlSize = .small
        openButton.bezelStyle = .rounded
        dataRow.addArrangedSubview(openButton)
        stack.addArrangedSubview(dataRow)

        // Footer
        stack.setCustomSpacing(22, after: stack.arrangedSubviews.last!)
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.1.0"
        let footer = wrappingLabel(
            L("TopStickies \(version)   ·   本地保存，不上传任何数据", "TopStickies \(version)   ·   Stored locally. No data is uploaded."),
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

        refreshLaunchState()
        return root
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
            [rowLabel(L("默认颜色", "Default Color")), colorPopup],
            [rowLabel(L("默认层级", "Default Level")), modePopup],
            [rowLabel(L("默认字体", "Default Font")), fontPopup],
            [rowLabel(L("字号", "Font Size")), fontRow],
            [rowLabel(L("不透明度", "Opacity")), opacityRow]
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
        field.widthAnchor.constraint(equalToConstant: 96).isActive = true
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

    @objc private func languageChanged() {
        let index = languagePopup.indexOfSelectedItem
        guard index >= 0, index < AppLanguage.allCases.count else { return }
        AppLanguageManager.current = AppLanguage.allCases[index]
    }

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
            alert.messageText = enable ? L("无法开启开机自启", "Couldn’t Enable Launch at Login") : L("无法关闭开机自启", "Couldn’t Disable Launch at Login")
            alert.informativeText = """
            \(error.localizedDescription)

            \(L("提示：把 TopStickies 移到「应用程序」文件夹后再试一次。", "Tip: move TopStickies into the Applications folder and try again."))
            """
            alert.addButton(withTitle: L("好", "OK"))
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
                showAlert(L("快捷键重复", "Duplicate Shortcut"), L("这个组合已经用于「\(other.title)」，请换一个。", "This combination is already used for “\(other.title)”. Choose another one."))
                return
            }
        }
        guard hotKey.hasActivationModifier else {
            showAlert(L("需要修饰键", "Modifier Required"), L("全局快捷键至少需要包含 ⌃、⌥ 或 ⌘。", "Global shortcuts must include ⌃, ⌥, or ⌘."))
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
            showAlert(L("无法注册这个快捷键", "Couldn’t Register Shortcut"), L("它可能已被系统或其他 App 占用，请换一个组合。", "It may be used by macOS or another app. Choose a different combination."))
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
            showAlert(L("无法恢复默认快捷键", "Couldn’t Restore Default Shortcuts"), L("默认组合可能已被系统或其他 App 占用。", "The default combinations may be used by macOS or another app."))
        }
    }

    private func showAlert(_ title: String, _ message: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: L("好", "OK"))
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
            launchHint.stringValue = L("已在系统设置中登记，请在「登录项」里允许 TopStickies。", "TopStickies is registered in System Settings. Allow it under Login Items.")
        default:
            launchCheckbox.state = .off
            launchHint.isHidden = true
        }
    }
}
