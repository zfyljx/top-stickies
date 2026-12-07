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

        add(to: appMenu, title: "关于 TopStickies", action: #selector(AppDelegate.showAbout(_:)), target: appDelegate)
        appMenu.addItem(.separator())
        add(to: appMenu, title: "设置…", action: #selector(AppDelegate.openSettings(_:)), target: appDelegate, key: ",", modifiers: [.command])
        appMenu.addItem(.separator())
        add(to: appMenu, title: "从文件导入…", action: #selector(AppDelegate.importNote(_:)), target: appDelegate)
        appMenu.addItem(.separator())
        add(to: appMenu, title: "退出 TopStickies", action: #selector(AppDelegate.quit(_:)), target: appDelegate, key: "q", modifiers: [.command])

        // Edit
        let editItem = NSMenuItem()
        mainMenu.addItem(editItem)
        let editMenu = NSMenu(title: "编辑")
        editItem.submenu = editMenu

        add(to: editMenu, title: "撤销", action: Selector(("undo:")), target: nil, key: "z", modifiers: [.command])
        add(to: editMenu, title: "重做", action: Selector(("redo:")), target: nil, key: "z", modifiers: [.command, .shift])
        editMenu.addItem(.separator())
        add(to: editMenu, title: "剪切", action: Selector(("cut:")), target: nil, key: "x", modifiers: [.command])
        add(to: editMenu, title: "拷贝", action: Selector(("copy:")), target: nil, key: "c", modifiers: [.command])
        add(to: editMenu, title: "粘贴", action: Selector(("paste:")), target: nil, key: "v", modifiers: [.command])
        add(to: editMenu, title: "全选", action: Selector(("selectAll:")), target: nil, key: "a", modifiers: [.command])
        editMenu.addItem(.separator())
        let findItem = NSMenuItem(title: "查找…", action: #selector(NSTextView.performFindPanelAction(_:)), keyEquivalent: "f")
        findItem.target = nil
        findItem.tag = Int(NSFindPanelAction.showFindPanel.rawValue)
        editMenu.addItem(findItem)

        // Format
        let formatItem = NSMenuItem()
        mainMenu.addItem(formatItem)
        let formatMenu = NSMenu(title: "格式")
        formatItem.submenu = formatMenu

        add(to: formatMenu, title: "粗体", action: #selector(NoteTextView.toggleBold(_:)), target: nil, key: "b", modifiers: [.command])
        add(to: formatMenu, title: "斜体", action: #selector(NoteTextView.toggleItalic(_:)), target: nil, key: "i", modifiers: [.command])
        add(to: formatMenu, title: "下划线", action: #selector(NoteTextView.toggleUnderline(_:)), target: nil, key: "u", modifiers: [.command])
        add(to: formatMenu, title: "删除线", action: #selector(NoteTextView.toggleStrikethrough(_:)), target: nil)
        formatMenu.addItem(.separator())
        add(to: formatMenu, title: "字体面板…", action: #selector(NoteTextView.showFontPanel(_:)), target: nil, key: "t", modifiers: [.command])
        add(to: formatMenu, title: "增大字号", action: #selector(NoteTextView.increaseFontSize(_:)), target: nil, key: "=", modifiers: [.command])
        add(to: formatMenu, title: "减小字号", action: #selector(NoteTextView.decreaseFontSize(_:)), target: nil, key: "-", modifiers: [.command])
        formatMenu.addItem(.separator())
        add(to: formatMenu, title: "左对齐", action: Selector(("alignLeft:")), target: nil)
        add(to: formatMenu, title: "居中", action: Selector(("alignCenter:")), target: nil)
        add(to: formatMenu, title: "右对齐", action: Selector(("alignRight:")), target: nil)

        // Note
        let noteItem = NSMenuItem()
        mainMenu.addItem(noteItem)
        let noteMenu = NSMenu(title: "便签")
        noteItem.submenu = noteMenu

        add(to: noteMenu, title: "新建便签", action: #selector(AppDelegate.newNote(_:)), target: appDelegate, key: "n", modifiers: [.command])
        let toggleItem = NSMenuItem(title: "显示 / 隐藏全部便签", action: #selector(AppDelegate.toggleAllNotes(_:)), keyEquivalent: "")
        toggleItem.target = appDelegate
        noteMenu.addItem(toggleItem)
        add(to: noteMenu, title: "关闭便签", action: Selector(("performClose:")), target: nil, key: "w", modifiers: [.command])
        noteMenu.addItem(.separator())
        add(to: noteMenu, title: "从文件导入…", action: #selector(AppDelegate.importNote(_:)), target: appDelegate)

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
