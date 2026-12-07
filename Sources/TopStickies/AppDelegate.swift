import AppKit
import Carbon.HIToolbox
import UniformTypeIdentifiers

final class AppDelegate: NSObject, NSApplicationDelegate {
    let store = NoteStore.shared

    private var controllers: [UUID: NoteWindowController] = [:]
    private var statusController: StatusItemController?
    private var settingsController: SettingsWindowController?
    private var noteManagerController: NoteManagerWindowController?

    var allNotesHidden: Bool {
        !controllers.isEmpty && controllers.values.allSatisfy { !$0.isVisible }
    }

    // MARK: - Lifecycle

    func applicationDidFinishLaunching(_ notification: Notification) {
        if let bundleID = Bundle.main.bundleIdentifier,
           NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).count > 1 {
            let alert = NSAlert()
            alert.messageText = L("TopStickies 已在运行", "TopStickies is already running")
            alert.informativeText = L("请点击菜单栏上的便签图标使用已运行的 TopStickies。", "Click the sticky-note icon in the menu bar to use the running copy.")
            alert.addButton(withTitle: L("好", "OK"))
            NSApp.activate(ignoringOtherApps: true)
            alert.runModal()
            NSApp.terminate(nil)
            return
        }

        Preferences.registerDefaults()
        NSApp.mainMenu = MainMenuBuilder.make(appDelegate: self)

        NotificationCenter.default.addObserver(
            forName: AppLanguageManager.didChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            DispatchQueue.main.async {
                self?.applyLanguageChange()
            }
        }

        statusController = StatusItemController(appDelegate: self)
        applyHotKeys()
        migrateLegacyShortcutText()
        restoreNotes()

        if store.notes.isEmpty && !Preferences.hasLaunchedBefore {
            createWelcomeNote()
        }
        Preferences.hasLaunchedBefore = true

        if ProcessInfo.processInfo.environment["TOPSTICKIES_OPEN_MANAGER"] != nil {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
                self?.openNoteManager(nil)
            }
        }

        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.controllers.values.forEach { $0.repositionIfOffscreen() }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        for controller in controllers.values {
            controller.saveCurrentState()
        }
        store.saveNow()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
        true
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if store.notes.isEmpty {
            newNote(nil)
        } else {
            showAllNotes()
        }
        return true
    }

    // MARK: - Launch / restore

    /// The first preview builds used ⌥⌘N / ⌥⌘H for the welcome note. Those collide
    /// with system shortcuts (⌥⌘H = Hide Others), so the shortcut moved to ⌃⌥.
    /// Update the welcome note's text once, without touching anything else.
    private func migrateLegacyShortcutText() {
        var didChange = false
        for index in store.notes.indices {
            var note = store.notes[index]
            let text = note.plainText
            guard text.contains("⌥⌘N  新建便签"),
                  text.contains("⌥⌘H  显示 / 隐藏全部便签") else {
                continue
            }
            let attributed = NSMutableAttributedString(attributedString: note.attributedContent)
            let fullRange = NSRange(location: 0, length: attributed.mutableString.length)
            attributed.mutableString.replaceOccurrences(of: "⌥⌘N", with: "⌃⌥N", options: [], range: fullRange)
            let updatedRange = NSRange(location: 0, length: attributed.mutableString.length)
            attributed.mutableString.replaceOccurrences(of: "⌥⌘H", with: "⌃⌥H", options: [], range: updatedRange)
            guard let rtf = attributed.rtf(
                from: NSRange(location: 0, length: attributed.length),
                documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf]
            ) else {
                continue
            }
            note.rtfData = rtf
            store.update(note)
            didChange = true
        }
        if didChange {
            store.saveNow()
        }
    }

    private func restoreNotes() {
        for note in store.notes {
            let controller = makeController(for: note)
            controller.showNote(focus: false, activate: false, animated: false)
        }
    }

    private func createWelcomeNote() {
        guard ProcessInfo.processInfo.environment["TOPSTICKIES_NO_WELCOME"] == nil else { return }
        let note = WelcomeNote.make()
        store.add(note)
        let controller = makeController(for: note)
        controller.showNote(focus: false, activate: false, animated: false)
    }

    private func makeController(for note: Note) -> NoteWindowController {
        let controller = NoteWindowController(note: note)
        let id = note.id
        controller.onRequestClose = { [weak self] noteID in
            self?.archiveNote(noteID)
        }
        controller.onRequestDelete = { [weak self] noteID in
            self?.confirmDeleteNote(noteID)
        }
        controller.onRequestNewNote = { [weak self] kind in
            self?.createNote(kind: kind)
        }
        controller.onRequestExport = { [weak self] noteID in
            self?.exportNote(noteID)
        }
        controllers[id] = controller
        return controller
    }

    /// Re-registers all global shortcuts from Preferences. Returns false if any
    /// registration failed (for example because another app owns the combination).
    @discardableResult
    func applyHotKeys() -> Bool {
        HotKeyManager.shared.unregisterAll()

        let shortcuts = [
            Preferences.newNoteHotKey,
            Preferences.toggleAllHotKey,
            Preferences.searchHotKey
        ]
        for first in 0..<shortcuts.count {
            for second in (first + 1)..<shortcuts.count where shortcuts[first].conflicts(with: shortcuts[second]) {
                NSLog("TopStickies: duplicate global shortcuts")
                return false
            }
        }

        let newRegistered = HotKeyManager.shared.register(
            keyCode: shortcuts[0].keyCode,
            modifiers: shortcuts[0].modifiers,
            id: HotKeyManager.newNoteID
        ) { [weak self] in
            self?.newNote(nil)
        }

        let toggleRegistered = HotKeyManager.shared.register(
            keyCode: shortcuts[1].keyCode,
            modifiers: shortcuts[1].modifiers,
            id: HotKeyManager.toggleAllID
        ) { [weak self] in
            self?.toggleAllNotes(nil)
        }

        let searchRegistered = HotKeyManager.shared.register(
            keyCode: shortcuts[2].keyCode,
            modifiers: shortcuts[2].modifiers,
            id: HotKeyManager.searchID
        ) { [weak self] in
            self?.openNoteManager(nil)
        }

        return newRegistered && toggleRegistered && searchRegistered
    }

    // MARK: - Actions

    @objc func newNote(_ sender: Any?) {
        createNote(kind: .text)
    }

    @objc func newTodoNote(_ sender: Any?) {
        createNote(kind: .todo)
    }

    @objc func newDrawingNote(_ sender: Any?) {
        createNote(kind: .drawing)
    }

    func createNote(kind: NoteKind) {
        let note = Note.makeNew(
            frame: WindowGeometry.newNoteFrame(existingCount: store.notes.count),
            color: Preferences.colorForNewNote,
            floatMode: Preferences.defaultFloatMode,
            opacity: Preferences.defaultOpacity,
            kind: kind
        )
        store.add(note)
        let controller = makeController(for: note)
        controller.showNote(focus: true, activate: true, animated: true)
    }

    @objc func toggleAllNotes(_ sender: Any?) {
        if allNotesHidden {
            showAllNotes()
        } else {
            hideAllNotes()
        }
    }

    func showAllNotes() {
        for controller in controllers.values {
            controller.showNote(focus: false, activate: false, animated: false)
        }
    }

    private func hideAllNotes() {
        for controller in controllers.values {
            controller.hideNote()
        }
    }

    func focusNote(id: UUID) {
        controllers[id]?.focusForTyping()
    }

    func reopenNote(id: UUID) {
        guard let note = store.reopen(id) else { return }
        let controller = makeController(for: note)
        controller.showNote(focus: true, activate: true, animated: true)
    }

    func setAllFloatModes(_ mode: FloatMode) {
        for controller in controllers.values {
            controller.setFloatMode(mode)
        }
    }

    /// Returns the shared float mode of all open notes, or nil when they differ.
    func commonFloatMode() -> FloatMode? {
        let modes = Set(controllers.values.map { $0.note.floatMode })
        return modes.count == 1 ? modes.first : nil
    }

    func archiveNote(_ id: UUID) {
        guard let controller = controllers[id] else { return }
        controller.saveCurrentState()
        store.close(id)
        controllers.removeValue(forKey: id)
        controller.finalizeClose()
        store.saveNow()
    }

    private func confirmDeleteNote(_ id: UUID) {
        guard let controller = controllers[id] else { return }

        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = L("删除这条便签？", "Delete this note?")
        alert.informativeText = L("内容将被永久删除，此操作无法撤销。", "The content will be permanently deleted. This cannot be undone.")
        alert.addButton(withTitle: L("删除", "Delete"))
        alert.addButton(withTitle: L("取消", "Cancel"))

        NSApp.activate(ignoringOtherApps: true)
        let response = alert.runModal()
        guard response == .alertFirstButtonReturn else { return }

        store.delete(id)
        controllers.removeValue(forKey: id)
        controller.finalizeClose()
        store.saveNow()
    }

    @objc func openSettings(_ sender: Any?) {
        if settingsController == nil {
            settingsController = SettingsWindowController()
        }
        NSApp.activate(ignoringOtherApps: true)
        settingsController?.showWindow(nil)
        settingsController?.window?.makeKeyAndOrderFront(nil)
    }

    @objc func openNoteManager(_ sender: Any?) {
        if noteManagerController == nil {
            noteManagerController = NoteManagerWindowController()
        }
        NSApp.activate(ignoringOtherApps: true)
        noteManagerController?.showAndFocus()
    }

    @objc func showAbout(_ sender: Any?) {
        let alert = NSAlert()
        alert.messageText = "TopStickies"
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.1.0"
        alert.informativeText = """
        \(L("版本 \(version)", "Version \(version)"))

        \(L("一款可以悬浮在其他 App 全屏模式之上的桌面便签。", "A desktop sticky-note app that can float above other apps’ full-screen spaces."))

        \(Preferences.newNoteHotKey.displayString)  \(L("新建便签", "New note"))
        \(Preferences.toggleAllHotKey.displayString)  \(L("显示 / 隐藏全部便签", "Show / hide all notes"))
        \(Preferences.searchHotKey.displayString)  \(L("搜索便签", "Search notes"))

        \(L("点击便签顶部 📌 可切换「浮于全屏」。", "Click the 📌 at the top of a note to switch to “Above Full Screen”."))

        \(L("今天吃到了好好吃的老友粉～", "I had some delicious Laoyou rice noodles today~"))
        """
        alert.addButton(withTitle: L("好", "OK"))
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }

    private func applyLanguageChange() {
        NSApp.mainMenu = MainMenuBuilder.make(appDelegate: self)
        statusController?.refreshLocalization()
        settingsController?.languageDidChange()
        noteManagerController?.languageDidChange()
        for controller in controllers.values {
            controller.languageDidChange()
        }
    }

    @objc func quit(_ sender: Any?) {
        NSApp.terminate(nil)
    }

    // MARK: - Import / export

    @objc func importNote(_ sender: Any?) {
        let panel = NSOpenPanel()
        panel.title = L("导入便签", "Import Note")
        panel.allowedContentTypes = [.rtf, .plainText, .text]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false

        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            let attributed = try NSAttributedString(
                url: url,
                options: [:],
                documentAttributes: nil
            )
            var note = Note.makeNew(
                frame: WindowGeometry.newNoteFrame(existingCount: store.notes.count),
                color: Preferences.colorForNewNote,
                floatMode: Preferences.defaultFloatMode,
                opacity: Preferences.defaultOpacity
            )
            if attributed.length > 0 {
                note.rtfData = attributed.rtf(
                    from: NSRange(location: 0, length: attributed.length),
                    documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf]
                ) ?? Data()
            }
            store.add(note)
            let controller = makeController(for: note)
            controller.showNote(focus: true, activate: true, animated: true)
        } catch {
            let alert = NSAlert()
            alert.messageText = L("无法导入这个文件", "Couldn’t Import This File")
            alert.informativeText = error.localizedDescription
            alert.addButton(withTitle: L("好", "OK"))
            alert.runModal()
        }
    }

    func exportNote(_ id: UUID) {
        guard let controller = controllers[id] else { return }
        guard (store.note(withID: id) ?? controller.note).kind == .text else { return }
        controller.captureContentNow()

        let note = store.note(withID: id) ?? controller.note
        let rawName = note.displayTitle.replacingOccurrences(of: L("空便签", "Untitled"), with: L("便签", "Note"))
        let safeName = rawName
            .components(separatedBy: CharacterSet(charactersIn: "/\\:?%*|\"<>"))
            .joined(separator: "-")
            .prefix(40)

        let panel = NSSavePanel()
        panel.title = L("导出便签", "Export Note")
        panel.nameFieldStringValue = "\(safeName).rtf"
        panel.allowedContentTypes = [.rtf, .plainText]
        panel.canCreateDirectories = true

        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            if url.pathExtension.lowercased() == "txt" {
                let text = controller.fullText()
                try text.write(to: url, atomically: true, encoding: .utf8)
            } else {
                try controller.rtfData().write(to: url, options: .atomic)
            }
        } catch {
            let alert = NSAlert()
            alert.messageText = L("导出失败", "Export Failed")
            alert.informativeText = error.localizedDescription
            alert.addButton(withTitle: L("好", "OK"))
            alert.runModal()
        }
    }
}
