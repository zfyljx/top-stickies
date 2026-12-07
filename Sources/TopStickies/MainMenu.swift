import AppKit

/// The app runs as an accessory (menu-bar) app, so its menu bar is normally hidden.
/// A main menu is still installed because AppKit routes standard editing shortcuts
/// (⌘C/⌘V/⌘Z, bold, find, …) through it.
enum MainMenuBuilder {
    static func make(appDelegate: AppDelegate) -> NSMenu {
        let mainMenu = NSMenu()

        // App
        let appItem = NSMenuItem()
        mainMenu.addItem(appItem)
        let appMenu = NSMenu(title: "TopStickies")
        appItem.submenu = appMenu

        add(to: appMenu, title: L("关于 TopStickies", "About TopStickies"), action: #selector(AppDelegate.showAbout(_:)), target: appDelegate)
        appMenu.addItem(.separator())
        add(to: appMenu, title: L("设置…", "Settings…"), action: #selector(AppDelegate.openSettings(_:)), target: appDelegate, key: ",", modifiers: [.command])
        appMenu.addItem(.separator())
        add(to: appMenu, title: L("从文件导入…", "Import from File…"), action: #selector(AppDelegate.importNote(_:)), target: appDelegate)
        appMenu.addItem(.separator())
        add(to: appMenu, title: L("退出 TopStickies", "Quit TopStickies"), action: #selector(AppDelegate.quit(_:)), target: appDelegate, key: "q", modifiers: [.command])

        // Edit
        let editItem = NSMenuItem()
        mainMenu.addItem(editItem)
        let editMenu = NSMenu(title: L("编辑", "Edit"))
        editItem.submenu = editMenu

        add(to: editMenu, title: L("撤销", "Undo"), action: Selector(("undo:")), target: nil, key: "z", modifiers: [.command])
        add(to: editMenu, title: L("重做", "Redo"), action: Selector(("redo:")), target: nil, key: "z", modifiers: [.command, .shift])
        editMenu.addItem(.separator())
        add(to: editMenu, title: L("剪切", "Cut"), action: Selector(("cut:")), target: nil, key: "x", modifiers: [.command])
        add(to: editMenu, title: L("拷贝", "Copy"), action: Selector(("copy:")), target: nil, key: "c", modifiers: [.command])
        add(to: editMenu, title: L("粘贴", "Paste"), action: Selector(("paste:")), target: nil, key: "v", modifiers: [.command])
        add(to: editMenu, title: L("全选", "Select All"), action: Selector(("selectAll:")), target: nil, key: "a", modifiers: [.command])
        editMenu.addItem(.separator())
        let findItem = NSMenuItem(title: L("查找…", "Find…"), action: #selector(NSTextView.performFindPanelAction(_:)), keyEquivalent: "f")
        findItem.target = nil
        findItem.tag = Int(NSFindPanelAction.showFindPanel.rawValue)
        editMenu.addItem(findItem)

        // Format
        let formatItem = NSMenuItem()
        mainMenu.addItem(formatItem)
        let formatMenu = NSMenu(title: L("格式", "Format"))
        formatItem.submenu = formatMenu

        add(to: formatMenu, title: L("粗体", "Bold"), action: #selector(NoteTextView.toggleBold(_:)), target: nil, key: "b", modifiers: [.command])
        add(to: formatMenu, title: L("斜体", "Italic"), action: #selector(NoteTextView.toggleItalic(_:)), target: nil, key: "i", modifiers: [.command])
        add(to: formatMenu, title: L("下划线", "Underline"), action: #selector(NoteTextView.toggleUnderline(_:)), target: nil, key: "u", modifiers: [.command])
        add(to: formatMenu, title: L("删除线", "Strikethrough"), action: #selector(NoteTextView.toggleStrikethrough(_:)), target: nil)
        formatMenu.addItem(.separator())
        add(to: formatMenu, title: L("字体面板…", "Font Panel…"), action: #selector(NoteTextView.showFontPanel(_:)), target: nil, key: "t", modifiers: [.command])
        add(to: formatMenu, title: L("增大字号", "Increase Font Size"), action: #selector(NoteTextView.increaseFontSize(_:)), target: nil, key: "=", modifiers: [.command])
        add(to: formatMenu, title: L("减小字号", "Decrease Font Size"), action: #selector(NoteTextView.decreaseFontSize(_:)), target: nil, key: "-", modifiers: [.command])
        formatMenu.addItem(.separator())
        add(to: formatMenu, title: L("左对齐", "Align Left"), action: Selector(("alignLeft:")), target: nil)
        add(to: formatMenu, title: L("居中", "Center"), action: Selector(("alignCenter:")), target: nil)
        add(to: formatMenu, title: L("右对齐", "Align Right"), action: Selector(("alignRight:")), target: nil)

        // Note
        let noteItem = NSMenuItem()
        mainMenu.addItem(noteItem)
        let noteMenu = NSMenu(title: L("便签", "Note"))
        noteItem.submenu = noteMenu

        add(to: noteMenu, title: L("新建便签", "New Note"), action: #selector(AppDelegate.newNote(_:)), target: appDelegate, key: "n", modifiers: [.command])
        let toggleItem = NSMenuItem(title: L("显示 / 隐藏全部便签", "Show / Hide All Notes"), action: #selector(AppDelegate.toggleAllNotes(_:)), keyEquivalent: "")
        toggleItem.target = appDelegate
        noteMenu.addItem(toggleItem)
        add(to: noteMenu, title: L("关闭便签", "Close Note"), action: Selector(("performClose:")), target: nil, key: "w", modifiers: [.command])
        noteMenu.addItem(.separator())
        add(to: noteMenu, title: L("从文件导入…", "Import from File…"), action: #selector(AppDelegate.importNote(_:)), target: appDelegate)

        return mainMenu
    }

    @discardableResult
    private static func add(
        to menu: NSMenu,
        title: String,
        action: Selector,
        target: AnyObject?,
        key: String = "",
        modifiers: NSEvent.ModifierFlags = [.command]
    ) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = target
        if !key.isEmpty {
            item.keyEquivalentModifierMask = modifiers
        }
        menu.addItem(item)
        return item
    }
}
