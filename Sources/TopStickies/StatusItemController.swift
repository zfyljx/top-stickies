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
            button.toolTip = L("TopStickies 便签", "TopStickies notes")
        }

        menu.delegate = self
        statusItem.menu = menu
    }

    func refreshLocalization() {
        statusItem.button?.toolTip = L("TopStickies 便签", "TopStickies notes")
        rebuildMenu()
    }

    // MARK: - Menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        rebuildMenu()
    }

    private func rebuildMenu() {
        menu.removeAllItems()
        guard let app = appDelegate else { return }

        let newItem = NSMenuItem(title: L("新建便签", "New Note"), action: #selector(newNote), keyEquivalent: "")
        newItem.target = self
        menu.addItem(newItem)

        let newTodoItem = NSMenuItem(title: L("新建待办", "New To-do"), action: #selector(newTodoNote), keyEquivalent: "")
        newTodoItem.target = self
        newTodoItem.image = NSImage(systemSymbolName: "checklist", accessibilityDescription: NoteKind.todo.displayName)
        menu.addItem(newTodoItem)

        let newDrawingItem = NSMenuItem(title: L("新建画板", "New Drawing"), action: #selector(newDrawingNote), keyEquivalent: "")
        newDrawingItem.target = self
        newDrawingItem.image = NSImage(systemSymbolName: "scribble", accessibilityDescription: NoteKind.drawing.displayName)
        menu.addItem(newDrawingItem)

        let toggleItem = NSMenuItem(
            title: app.allNotesHidden ? L("显示全部便签", "Show All Notes") : L("隐藏全部便签", "Hide All Notes"),
            action: #selector(toggleAllNotes),
            keyEquivalent: ""
        )
        toggleItem.target = self
        menu.addItem(toggleItem)

        let searchItem = NSMenuItem(title: L("搜索便签…", "Search Notes…"), action: #selector(openNoteManager), keyEquivalent: "")
        searchItem.target = self
        menu.addItem(searchItem)

        let shortcutHint = NSMenuItem(
            title: L("全局快捷键：", "Global shortcuts: ") + "\(Preferences.newNoteHotKey.displayString) " + L("新建", "new") + " · \(Preferences.toggleAllHotKey.displayString) " + L("显示/隐藏", "show/hide") + " · \(Preferences.searchHotKey.displayString) " + L("搜索", "search"),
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
            let empty = NSMenuItem(title: L("暂无打开的便签", "No open notes"), action: nil, keyEquivalent: "")
            empty.isEnabled = false
            menu.addItem(empty)
        } else {
            let header = NSMenuItem(title: L("打开的便签", "Open Notes"), action: nil, keyEquivalent: "")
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

        let modesItem = NSMenuItem(title: L("所有便签层级", "All Note Levels"), action: nil, keyEquivalent: "")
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
        let closedItem = NSMenuItem(title: L("最近关闭", "Recently Closed"), action: nil, keyEquivalent: "")
        let closedMenu = NSMenu()
        if closed.isEmpty {
            let empty = NSMenuItem(title: L("没有已关闭的便签", "No closed notes"), action: nil, keyEquivalent: "")
            empty.isEnabled = false
            closedMenu.addItem(empty)
        } else {
            for note in closed.prefix(10) {
                let item = NSMenuItem(title: note.displayTitle, action: #selector(reopenNote(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = note.id.uuidString
                item.image = AppImages.colorDot(note.color.background)
                if let closedAt = note.closedAt {
                    item.toolTip = L("关闭于", "Closed") + " \(AppDate.menuTimestamp(closedAt))"
                }
                closedMenu.addItem(item)
            }
            closedMenu.addItem(.separator())
            let clear = NSMenuItem(title: L("清空关闭记录", "Clear Closed History"), action: #selector(clearClosedHistory), keyEquivalent: "")
            clear.target = self
            closedMenu.addItem(clear)
        }
        closedItem.submenu = closedMenu
        menu.addItem(closedItem)

        menu.addItem(.separator())

        let importItem = NSMenuItem(title: L("从文件导入…", "Import from File…"), action: #selector(importNote), keyEquivalent: "")
        importItem.target = self
        menu.addItem(importItem)

        let settingsItem = NSMenuItem(title: L("设置…", "Settings…"), action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.keyEquivalentModifierMask = [.command]
        settingsItem.target = self
        menu.addItem(settingsItem)

        let aboutItem = NSMenuItem(title: L("关于 TopStickies", "About TopStickies"), action: #selector(showAbout), keyEquivalent: "")
        aboutItem.target = self
        menu.addItem(aboutItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: L("退出 TopStickies", "Quit TopStickies"), action: #selector(quit), keyEquivalent: "q")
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
