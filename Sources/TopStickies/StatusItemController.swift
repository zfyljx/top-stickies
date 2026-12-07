import AppKit

final class StatusItemController: NSObject, NSMenuDelegate {
    private let statusItem: NSStatusItem
    private let menu = NSMenu()
    private weak var appDelegate: AppDelegate?

    init(appDelegate: AppDelegate) {
        self.appDelegate = appDelegate
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        super.init()

        if let button = statusItem.button {
            let configuration = NSImage.SymbolConfiguration(pointSize: 15, weight: .regular)
            let image = NSImage(systemSymbolName: "note.text", accessibilityDescription: "TopStickies")
                ?? NSImage(systemSymbolName: "note", accessibilityDescription: "TopStickies")
            button.image = image?.withSymbolConfiguration(configuration)
            button.image?.isTemplate = true
            button.toolTip = "TopStickies 便签"
        }

        menu.delegate = self
        statusItem.menu = menu
    }

    // MARK: - Menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        rebuildMenu()
    }

    private func rebuildMenu() {
        menu.removeAllItems()
        guard let app = appDelegate else { return }

        let newItem = NSMenuItem(title: "新建便签", action: #selector(newNote), keyEquivalent: "")
        newItem.target = self
        menu.addItem(newItem)

        let newTodoItem = NSMenuItem(title: "新建待办", action: #selector(newTodoNote), keyEquivalent: "")
        newTodoItem.target = self
        newTodoItem.image = NSImage(systemSymbolName: "checklist", accessibilityDescription: "待办")
        menu.addItem(newTodoItem)

        let newDrawingItem = NSMenuItem(title: "新建画板", action: #selector(newDrawingNote), keyEquivalent: "")
        newDrawingItem.target = self
        newDrawingItem.image = NSImage(systemSymbolName: "scribble", accessibilityDescription: "画板")
        menu.addItem(newDrawingItem)

        let toggleItem = NSMenuItem(
            title: app.allNotesHidden ? "显示全部便签" : "隐藏全部便签",
            action: #selector(toggleAllNotes),
            keyEquivalent: ""
        )
        toggleItem.target = self
        menu.addItem(toggleItem)

        let searchItem = NSMenuItem(title: "搜索便签…", action: #selector(openNoteManager), keyEquivalent: "")
        searchItem.target = self
        menu.addItem(searchItem)

        let shortcutHint = NSMenuItem(
            title: "全局快捷键：\(Preferences.newNoteHotKey.displayString) 新建 · \(Preferences.toggleAllHotKey.displayString) 显示/隐藏 · \(Preferences.searchHotKey.displayString) 搜索",
            action: nil,
            keyEquivalent: ""
        )
        shortcutHint.isEnabled = false
        shortcutHint.attributedTitle = NSAttributedString(
            string: shortcutHint.title,
            attributes: [
                .font: NSFont.systemFont(ofSize: 11),
                .foregroundColor: NSColor.secondaryLabelColor
            ]
        )
        menu.addItem(shortcutHint)

        menu.addItem(.separator())

        if app.store.notes.isEmpty {
            let empty = NSMenuItem(title: "暂无打开的便签", action: nil, keyEquivalent: "")
            empty.isEnabled = false
            menu.addItem(empty)
        } else {
            let header = NSMenuItem(title: "打开的便签", action: nil, keyEquivalent: "")
            header.isEnabled = false
            menu.addItem(header)

            for note in app.store.notes {
                let item = NSMenuItem(title: note.displayTitle, action: #selector(focusNote(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = note.id.uuidString
                item.image = AppImages.colorDot(note.color.background)
                let preview = note.plainText.singleLinePreview
                item.toolTip = preview.isEmpty ? nil : preview
                menu.addItem(item)
            }
        }

        menu.addItem(.separator())

        let modesItem = NSMenuItem(title: "所有便签层级", action: nil, keyEquivalent: "")
        let modesMenu = NSMenu()
        let commonMode = app.commonFloatMode()
        for mode in FloatMode.allCases {
            let item = NSMenuItem(title: mode.title, action: #selector(setAllModes(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = mode.rawValue
            item.state = commonMode == mode ? .on : .off
            item.toolTip = mode.detail
            item.image = mode.makeSymbolImage(pointSize: 11)
            modesMenu.addItem(item)
        }
        modesItem.submenu = modesMenu
        menu.addItem(modesItem)

        let closed = app.store.closedNotes
        let closedItem = NSMenuItem(title: "最近关闭", action: nil, keyEquivalent: "")
        let closedMenu = NSMenu()
        if closed.isEmpty {
            let empty = NSMenuItem(title: "没有已关闭的便签", action: nil, keyEquivalent: "")
            empty.isEnabled = false
            closedMenu.addItem(empty)
        } else {
            for note in closed.prefix(10) {
                let item = NSMenuItem(title: note.displayTitle, action: #selector(reopenNote(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = note.id.uuidString
                item.image = AppImages.colorDot(note.color.background)
                if let closedAt = note.closedAt {
                    item.toolTip = "关闭于 \(AppDate.menuTimestamp(closedAt))"
                }
                closedMenu.addItem(item)
            }
            closedMenu.addItem(.separator())
            let clear = NSMenuItem(title: "清空关闭记录", action: #selector(clearClosedHistory), keyEquivalent: "")
            clear.target = self
            closedMenu.addItem(clear)
        }
        closedItem.submenu = closedMenu
        menu.addItem(closedItem)

        menu.addItem(.separator())

        let importItem = NSMenuItem(title: "从文件导入…", action: #selector(importNote), keyEquivalent: "")
        importItem.target = self
        menu.addItem(importItem)

        let settingsItem = NSMenuItem(title: "设置…", action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.keyEquivalentModifierMask = [.command]
        settingsItem.target = self
        menu.addItem(settingsItem)

        let aboutItem = NSMenuItem(title: "关于 TopStickies", action: #selector(showAbout), keyEquivalent: "")
        aboutItem.target = self
        menu.addItem(aboutItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "退出 TopStickies", action: #selector(quit), keyEquivalent: "q")
        quitItem.keyEquivalentModifierMask = [.command]
        quitItem.target = self
        menu.addItem(quitItem)
    }

    // MARK: - Actions

    @objc private func newNote() {
        appDelegate?.newNote(nil)
    }

    @objc private func newTodoNote() {
        appDelegate?.newTodoNote(nil)
    }

    @objc private func newDrawingNote() {
        appDelegate?.newDrawingNote(nil)
    }

    @objc private func toggleAllNotes() {
        appDelegate?.toggleAllNotes(nil)
    }

    @objc private func focusNote(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let id = UUID(uuidString: raw) else { return }
        appDelegate?.focusNote(id: id)
    }

    @objc private func setAllModes(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let mode = FloatMode(rawValue: raw) else { return }
        appDelegate?.setAllFloatModes(mode)
    }

    @objc private func reopenNote(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let id = UUID(uuidString: raw) else { return }
        appDelegate?.reopenNote(id: id)
    }

    @objc private func clearClosedHistory() {
        appDelegate?.store.clearClosedHistory()
    }

    @objc private func importNote() {
        appDelegate?.importNote(nil)
    }

    @objc private func openSettings() {
        appDelegate?.openSettings(nil)
    }

    @objc private func openNoteManager() {
        appDelegate?.openNoteManager(nil)
    }

    @objc private func showAbout() {
        appDelegate?.showAbout(nil)
    }

    @objc private func quit() {
        appDelegate?.quit(nil)
    }
}
