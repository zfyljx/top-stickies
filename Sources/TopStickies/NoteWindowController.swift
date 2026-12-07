import AppKit

final class NoteWindowController: NSWindowController, NSWindowDelegate, NSTextViewDelegate, NoteHeaderViewDelegate, NSPopoverDelegate {
    private(set) var note: Note
    private let store: NoteStore
    private let panel: StickyPanel
    private let contentView: NoteContentView

    private var expandedFrame: CGRect
    private var textStorageObserver: NSObjectProtocol?
    private var pendingCapture: DispatchWorkItem?
    private var colorPopover: NSPopover?
    private var formatPopover: NSPopover?
    private var isProgrammaticClose = false
    private var isAnimatingCollapse = false
    private lazy var noteUndoManager = UndoManager()

    private var textView: NoteTextView { contentView.textView }

    /// Called when the user asks to close (archive) this note.
    var onRequestClose: ((UUID) -> Void)?
    /// Called when the user asks to permanently delete this note.
    var onRequestDelete: ((UUID) -> Void)?
    var onRequestNewNote: ((NoteKind) -> Void)?
    var onRequestExport: ((UUID) -> Void)?

    var noteID: UUID { note.id }
    var isVisible: Bool { panel.isVisible }

    private var minimumWidth: CGFloat {
        note.kind == .drawing ? NoteLayout.drawingMinWidth : NoteLayout.minWidth
    }

    init(note: Note) {
        self.store = NoteStore.shared
        var note = note
        let minWidth = note.kind == .drawing ? NoteLayout.drawingMinWidth : NoteLayout.minWidth
        let clamped = WindowGeometry.clamped(note.frame, minWidth: minWidth)
        note.frame = clamped
        self.note = note
        self.expandedFrame = clamped

        let initialFrame = note.isCollapsed ? WindowGeometry.collapsedFrame(from: clamped) : clamped
        let panel = StickyPanel(
            contentRect: initialFrame,
            styleMask: [.titled, .closable, .resizable, .fullSizeContentView, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        self.panel = panel
        self.contentView = NoteContentView(frame: NSRect(origin: .zero, size: initialFrame.size))

        super.init(window: panel)

        configureWindow(initialFrame: initialFrame)
        configureContent()
        contentView.onTodosChanged = { [weak self] items in
            self?.todoItemsChanged(items)
        }
        contentView.onDrawingChanged = { [weak self] strokes in
            self?.drawingChanged(strokes)
        }
        contentView.onModeChange = { [weak self] mode in
            self?.switchMode(to: mode)
        }
        applyWindowLevel()
        panel.alphaValue = CGFloat(note.opacity)

        if note.isCollapsed {
            contentView.setCollapsed(true)
            panel.styleMask.remove(.resizable)
            panel.minSize = NSSize(width: minimumWidth, height: NoteLayout.collapsedHeight)
        } else {
            panel.minSize = NSSize(width: minimumWidth, height: NoteLayout.minHeight)
        }

        loadContent()
        contentView.configure(note: note)
        contentView.setCollapsed(note.isCollapsed)
        contentView.setLocked(note.locked)
        textView.isEditable = !note.locked
        if note.locked {
            panel.styleMask.remove(.resizable)
        }
        panel.title = note.displayTitle
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        if let textStorageObserver {
            NotificationCenter.default.removeObserver(textStorageObserver)
        }
    }

    // MARK: - Setup

    private func configureWindow(initialFrame: CGRect) {
        panel.delegate = self
        panel.title = L("便签", "Note")
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        if #available(macOS 11.0, *) {
            panel.titlebarSeparatorStyle = .none
        }
        panel.standardWindowButton(.closeButton)?.isHidden = true
        panel.standardWindowButton(.miniaturizeButton)?.isHidden = true
        panel.standardWindowButton(.zoomButton)?.isHidden = true
        panel.isMovableByWindowBackground = false
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.hasShadow = true
        panel.isOpaque = true
        panel.backgroundColor = note.color.background
        panel.animationBehavior = .utilityWindow
        panel.tabbingMode = .disallowed
        panel.isRestorable = false
        panel.acceptsMouseMovedEvents = true
        panel.contentView = contentView
        contentView.frame = NSRect(origin: .zero, size: initialFrame.size)
        contentView.autoresizingMask = [.width, .height]
        contentView.controller = self
        contentView.header.delegate = self
        panel.setFrame(initialFrame, display: false)
    }

    private func configureContent() {
        textView.delegate = self
        textView.themeTextColor = note.color.text
        textView.font = NoteTypography.defaultFont()
        textView.textColor = note.color.text
        textView.defaultParagraphStyle = NoteTypography.paragraphStyle()
        textView.setSelectedRange(NSRange(location: 0, length: 0))
        contentView.updatePlaceholderFont(NoteTypography.defaultFont())
    }

    private func loadContent() {
        let attributed = note.attributedContent
        if attributed.length > 0 {
            textView.textStorage?.setAttributedString(attributed)
            let end = attributed.length
            textView.setSelectedRange(NSRange(location: end, length: 0))
            textView.typingAttributes = textView.textStorage?.attributes(at: end - 1, effectiveRange: nil)
                ?? typingAttributesForCurrentNote()
        } else {
            textView.string = ""
            textView.typingAttributes = typingAttributesForCurrentNote()
        }
        contentView.updatePlaceholder()

        textStorageObserver = NotificationCenter.default.addObserver(
            forName: NSTextStorage.didProcessEditingNotification,
            object: textView.textStorage,
            queue: .main
        ) { [weak self] _ in
            self?.textStorageDidProcessEditing()
        }
    }

    private func typingAttributesForCurrentNote() -> [NSAttributedString.Key: Any] {
        NoteTypography.attributes(font: NoteTypography.defaultFont(), color: note.color.text)
    }

    // MARK: - Showing / hiding

    func showNote(focus: Bool, activate: Bool, animated: Bool) {
        if focus && note.isCollapsed {
            setCollapsed(false, animated: false)
        }

        let targetAlpha = CGFloat(note.opacity)
        if animated {
            panel.alphaValue = 0
            panel.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.14
                context.timingFunction = CAMediaTimingFunction(name: .easeOut)
                panel.animator().alphaValue = targetAlpha
            }
        } else {
            panel.alphaValue = targetAlpha
            panel.orderFrontRegardless()
        }

        if focus {
            if activate {
                NSApp.activate(ignoringOtherApps: true)
            }
            panel.makeKey()
            if note.kind == .text {
                panel.makeFirstResponder(textView)
                let end = textView.textStorage?.length ?? 0
                let range = NSRange(location: end, length: 0)
                textView.setSelectedRange(range)
                textView.scrollRangeToVisible(range)
            } else {
                contentView.focusPrimary()
            }
        }
    }

    func hideNote() {
        panel.orderOut(nil)
    }

    func focusForTyping() {
        showNote(focus: true, activate: true, animated: false)
    }

    // MARK: - State changes

    func setFloatMode(_ mode: FloatMode) {
        guard note.floatMode != mode else { return }
        note.floatMode = mode
        applyWindowLevel()
        contentView.configure(note: note)
        store.update(note)
    }

    func setColor(_ color: NoteColor) {
        note.color = color
        Preferences.rememberColor(color)
        panel.backgroundColor = color.background
        textView.themeTextColor = color.text
        if textView.string.isEmpty {
            textView.typingAttributes = typingAttributesForCurrentNote()
            textView.font = NoteTypography.defaultFont()
            textView.textColor = color.text
        }
        contentView.configure(note: note)
        store.update(note)
    }

    func setOpacity(_ opacity: Double) {
        note.opacity = min(1, max(0.5, opacity))
        panel.alphaValue = CGFloat(note.opacity)
        store.update(note)
    }

    func setLocked(_ locked: Bool) {
        guard note.locked != locked else { return }
        note.locked = locked
        contentView.setLocked(locked)
        textView.isEditable = !locked
        panel.isMovableByWindowBackground = false

        if locked {
            panel.makeFirstResponder(nil)
            panel.styleMask.remove(.resizable)
        } else if !note.isCollapsed {
            panel.styleMask.insert(.resizable)
            panel.minSize = NSSize(width: minimumWidth, height: NoteLayout.minHeight)
        }
        store.update(note)
    }

    func toggleLock() {
        setLocked(!note.locked)
    }

    private func applyWindowLevel() {
        switch note.floatMode {
        case .normal:
            panel.level = .normal
            panel.collectionBehavior = [.managed, .participatesInCycle]
        case .onTop:
            panel.level = .floating
            panel.collectionBehavior = [.managed, .participatesInCycle]
        case .fullscreen:
            // The critical combination for floating above other apps' full-screen Spaces.
            panel.level = .floating
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        }

        if panel.isVisible {
            panel.orderFrontRegardless()
        }
    }

    // MARK: - Collapse

    func toggleCollapse() {
        setCollapsed(!note.isCollapsed)
    }

    private func setCollapsed(_ collapsed: Bool, animated: Bool = true) {
        guard collapsed != note.isCollapsed else { return }

        if collapsed {
            expandedFrame = panel.frame
        } else {
            expandedFrame = WindowGeometry.clamped(expandedFrame, minWidth: minimumWidth)
        }

        note.isCollapsed = collapsed
        isAnimatingCollapse = true

        if collapsed {
            panel.styleMask.remove(.resizable)
            panel.minSize = NSSize(width: minimumWidth, height: NoteLayout.collapsedHeight)
            panel.makeFirstResponder(nil)
            contentView.setCollapsed(true)
            panel.setFrame(WindowGeometry.collapsedFrame(from: expandedFrame), display: true, animate: animated)
        } else {
            if !note.locked {
                panel.styleMask.insert(.resizable)
            }
            panel.minSize = NSSize(width: minimumWidth, height: NoteLayout.minHeight)
            contentView.setCollapsed(false)
            panel.setFrame(expandedFrame, display: true, animate: animated)
        }

        note.frame = expandedFrame
        store.update(note)

        DispatchQueue.main.asyncAfter(deadline: .now() + (animated ? 0.32 : 0.02)) { [weak self] in
            guard let self else { return }
            self.isAnimatingCollapse = false
            self.note.frame = self.expandedFrame
            self.store.update(self.note)
            if !collapsed && !self.note.locked {
                self.contentView.focusPrimary()
                if self.note.kind == .text {
                    let end = self.textView.textStorage?.length ?? 0
                    self.textView.setSelectedRange(NSRange(location: end, length: 0))
                }
            }
        }
    }

    // MARK: - Content capture

    /// NSTextView occasionally leaves the insertion point just outside the clip
    /// view after a newline at the end; force it into view and redraw the caret.
    private func keepCaretVisible() {
        DispatchQueue.main.async { [weak self] in
            guard let self,
                  self.panel.firstResponder === self.textView else { return }
            if let container = self.textView.textContainer {
                self.textView.layoutManager?.ensureLayout(for: container)
            }
            self.textView.scrollRangeToVisible(self.textView.selectedRange())
            self.textView.needsDisplay = true
        }
    }

    private func textStorageDidProcessEditing() {
        guard note.kind == .text else { return }
        contentView.updatePlaceholder()
        if let font = textView.typingAttributes[.font] as? NSFont {
            contentView.updatePlaceholderFont(font)
        }
        keepCaretVisible()
        pendingCapture?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.captureContent(updateTimestamp: true)
        }
        pendingCapture = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: work)
    }

    private func captureContent(updateTimestamp: Bool) {
        guard note.kind == .text, let storage = textView.textStorage else { return }
        let range = NSRange(location: 0, length: storage.length)
        guard let rtf = storage.rtf(
            from: range,
            documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf]
        ) else {
            return
        }

        guard note.rtfData != rtf else { return }
        note.rtfData = rtf
        if updateTimestamp {
            note.modifiedAt = Date()
            contentView.updateFooter(note.modifiedAt)
        }
        panel.title = note.displayTitle
        store.update(note)
    }

    func captureContentNow() {
        pendingCapture?.cancel()
        captureContent(updateTimestamp: false)
    }

    func languageDidChange() {
        closePopovers()
        contentView.refreshLocalization()
        contentView.updateFooter(note.modifiedAt)
        panel.title = note.displayTitle
    }

    private func switchMode(to mode: NoteKind) {
        guard mode != note.kind else { return }
        if note.kind == .text {
            captureContent(updateTimestamp: false)
        }
        note.kind = mode
        if mode == .todo && note.todoItems.isEmpty && !note.locked {
            note.todoItems = [TodoItem(id: UUID(), text: "", isDone: false)]
        }
        store.update(note)
        contentView.configure(note: note)
        panel.title = note.displayTitle
        contentView.focusPrimary()
    }

    private func todoItemsChanged(_ items: [TodoItem]) {
        note.todoItems = items
        note.modifiedAt = Date()
        contentView.updateFooter(note.modifiedAt)
        panel.title = note.displayTitle
        store.update(note)
    }

    private func drawingChanged(_ strokes: [DrawingStroke]) {
        note.strokes = strokes
        note.modifiedAt = Date()
        contentView.updateFooter(note.modifiedAt)
        panel.title = note.displayTitle
        store.update(note)
    }

    func fullText() -> String {
        switch note.kind {
        case .text:
            return textView.string
        case .todo:
            return note.todoItems
                .map { "- [\($0.isDone ? "x" : " ")] \($0.text)" }
                .joined(separator: "\n")
        case .drawing:
            return ""
        }
    }

    func rtfData() -> Data {
        captureContentNow()
        return note.rtfData
    }

    // MARK: - Saving

    func repositionIfOffscreen() {
        let clamped = WindowGeometry.clamped(expandedFrame, minWidth: minimumWidth)
        guard clamped != expandedFrame else { return }
        expandedFrame = clamped
        note.frame = clamped
        panel.setFrame(note.isCollapsed ? WindowGeometry.collapsedFrame(from: clamped) : clamped, display: true)
        store.update(note)
    }

    func saveCurrentState() {
        contentView.commitPendingEdits()
        pendingCapture?.cancel()
        captureContent(updateTimestamp: false)

        if note.isCollapsed {
            var frame = expandedFrame
            frame.origin.x = panel.frame.minX
            frame.origin.y = panel.frame.maxY - frame.height
            frame.size.width = panel.frame.width
            expandedFrame = frame
        } else {
            expandedFrame = panel.frame
        }
        note.frame = expandedFrame
        store.update(note)
    }

    func finalizeClose() {
        isProgrammaticClose = true
        saveCurrentState()
        if let textStorageObserver {
            NotificationCenter.default.removeObserver(textStorageObserver)
            self.textStorageObserver = nil
        }
        panel.orderOut(nil)
        panel.close()
    }

    // MARK: - NSWindowDelegate

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        if isProgrammaticClose { return true }
        guard !note.locked else {
            NSSound.beep()
            return false
        }
        saveCurrentState()
        onRequestClose?(note.id)
        return false
    }

    func windowDidMove(_ notification: Notification) {
        persistFrame()
    }

    func windowDidResize(_ notification: Notification) {
        persistFrame()
    }

    func windowDidEndLiveResize(_ notification: Notification) {
        persistFrame()
    }

    func windowDidResignKey(_ notification: Notification) {
        contentView.hideTooltip()
        contentView.commitPendingEdits()
        captureContent(updateTimestamp: false)
    }

    func windowWillReturnUndoManager(_ window: NSWindow) -> UndoManager? {
        noteUndoManager
    }

    private func persistFrame() {
        guard !isAnimatingCollapse, !isProgrammaticClose else { return }
        if note.isCollapsed {
            var frame = expandedFrame
            frame.origin.x = panel.frame.minX
            frame.origin.y = panel.frame.maxY - frame.height
            frame.size.width = panel.frame.width
            expandedFrame = frame
            note.frame = frame
        } else {
            expandedFrame = panel.frame
            note.frame = panel.frame
        }
        store.update(note)
    }

    // MARK: - NSTextViewDelegate

    func textDidChange(_ notification: Notification) {
        contentView.updatePlaceholder()
        scheduleNewlineCaretRefresh()
    }

    /// AppKit sometimes leaves the insertion point invisible after a newline at
    /// the very end of a note until the next mouse move. Re-asserting the same
    /// selection restarts the caret and brings it back into view.
    private func scheduleNewlineCaretRefresh() {
        guard textView.string.hasSuffix("\n") else { return }
        let stringLength = (textView.string as NSString).length
        guard textView.selectedRange().length == 0,
              textView.selectedRange().location == stringLength else { return }

        let refresh = { [weak self] in
            guard let self, self.panel.firstResponder === self.textView else { return }
            let current = self.textView.selectedRange()
            self.textView.setSelectedRange(current)
            self.textView.scrollRangeToVisible(current)
            self.textView.needsDisplay = true
        }
        DispatchQueue.main.async(execute: refresh)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15, execute: refresh)
    }

    // MARK: - NoteHeaderViewDelegate

    func headerRequestedClose() {
        guard !note.locked else {
            NSSound.beep()
            return
        }
        saveCurrentState()
        onRequestClose?(note.id)
    }

    func headerRequestedToggleCollapse() {
        toggleCollapse()
    }

    func headerRequestedModeMenu(from view: NSView) {
        showModeMenu(from: view)
    }

    func headerRequestedColorMenu(from view: NSView) {
        showColorPopover(from: view)
    }

    func headerRequestedFormatMenu(from view: NSView) {
        guard note.kind == .text, !note.locked else {
            NSSound.beep()
            return
        }
        showFormatPopover(from: view)
    }

    func headerRequestedToggleLock() {
        toggleLock()
    }

    func headerRequestedMoreMenu(from view: NSView) {
        showMoreMenu(from: view)
    }

    func headerRequestedTooltip(_ text: String?, from view: NSView) {
        contentView.showTooltip(text, from: view)
    }

    // MARK: - Menus

    private func showModeMenu(from view: NSView) {
        contentView.hideTooltip()
        closePopovers()
        let menu = NSMenu()
        menu.autoenablesItems = false

        for mode in FloatMode.allCases {
            let item = NSMenuItem(title: mode.title, action: #selector(changeModeFromMenu(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = mode.rawValue
            item.state = note.floatMode == mode ? .on : .off
            item.image = mode.makeSymbolImage(pointSize: 11)
            item.toolTip = mode.detail
            menu.addItem(item)
        }

        menu.addItem(.separator())
        let hint = NSMenuItem(title: L("浮于全屏会出现在所有桌面", "Above Full Screen appears on every desktop"), action: nil, keyEquivalent: "")
        hint.isEnabled = false
        menu.addItem(hint)

        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: view.bounds.minY - 4), in: view)
    }

    @objc private func changeModeFromMenu(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let mode = FloatMode(rawValue: raw) else { return }
        setFloatMode(mode)
    }

    private func showMoreMenu(from view: NSView) {
        contentView.hideTooltip()
        closePopovers()
        let menu = NSMenu()
        menu.autoenablesItems = false

        let collapseTitle = note.isCollapsed ? L("展开便签", "Expand Note") : L("折叠便签", "Collapse Note")
        let collapseItem = NSMenuItem(title: collapseTitle, action: #selector(toggleCollapseFromMenu), keyEquivalent: "")
        collapseItem.target = self
        menu.addItem(collapseItem)

        let lockItem = NSMenuItem(
            title: note.locked ? L("解锁便签", "Unlock Note") : L("锁定便签", "Lock Note"),
            action: #selector(toggleLockFromMenu),
            keyEquivalent: ""
        )
        lockItem.target = self
        lockItem.image = NSImage(
            systemSymbolName: note.locked ? "lock.open" : "lock",
            accessibilityDescription: note.locked ? L("解锁", "Unlock") : L("锁定", "Lock")
        )
        lockItem.toolTip = note.locked ? L("允许移动、缩放和编辑", "Allow moving, resizing, and editing") : L("防止误移动、误编辑和误删除", "Prevent accidental moving, editing, and deletion")
        menu.addItem(lockItem)

        let opacityItem = NSMenuItem(title: L("不透明度", "Opacity"), action: nil, keyEquivalent: "")
        let opacityMenu = NSMenu()
        for value in [1.0, 0.9, 0.8, 0.7, 0.6] {
            let item = NSMenuItem(
                title: "\(Int(value * 100))%",
                action: #selector(changeOpacityFromMenu(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.representedObject = NSNumber(value: value)
            item.state = abs(note.opacity - value) < 0.03 ? .on : .off
            opacityMenu.addItem(item)
        }
        opacityItem.submenu = opacityMenu
        menu.addItem(opacityItem)

        if note.kind == .text {
            menu.addItem(.separator())

            let exportItem = NSMenuItem(title: L("导出…", "Export…"), action: #selector(exportFromMenu), keyEquivalent: "")
            exportItem.target = self
            menu.addItem(exportItem)

            let copyItem = NSMenuItem(title: L("复制全文", "Copy All Text"), action: #selector(copyTextFromMenu), keyEquivalent: "")
            copyItem.target = self
            menu.addItem(copyItem)

            let printItem = NSMenuItem(title: L("打印…", "Print…"), action: #selector(printFromMenu), keyEquivalent: "")
            printItem.target = self
            menu.addItem(printItem)

            if !note.isCollapsed && !note.locked {
                let fontsItem = NSMenuItem(title: L("字体面板…", "Font Panel…"), action: #selector(showFontsFromMenu), keyEquivalent: "")
                fontsItem.target = self
                menu.addItem(fontsItem)
            }
        } else if note.kind == .todo {
            menu.addItem(.separator())
            let doneCount = note.completedTodoCount
            let clearCompletedItem = NSMenuItem(
                title: L("清除已完成待办", "Clear Completed To-dos"),
                action: #selector(clearCompletedTodosFromMenu),
                keyEquivalent: ""
            )
            clearCompletedItem.target = self
            clearCompletedItem.isEnabled = !note.locked && doneCount > 0
            clearCompletedItem.toolTip = doneCount > 0 ? L("移除 \(doneCount) 项已完成的待办", "Remove \(doneCount) completed to-dos") : L("还没有已完成的待办", "No completed to-dos yet")
            menu.addItem(clearCompletedItem)

            let copyListItem = NSMenuItem(title: L("复制清单", "Copy Checklist"), action: #selector(copyTodoListFromMenu), keyEquivalent: "")
            copyListItem.target = self
            menu.addItem(copyListItem)
        } else if note.kind == .drawing {
            menu.addItem(.separator())
            let clearDrawingItem = NSMenuItem(title: L("清空画板…", "Clear Drawing…"), action: #selector(clearDrawingFromMenu), keyEquivalent: "")
            clearDrawingItem.target = self
            clearDrawingItem.isEnabled = !note.locked && note.drawingStrokeCount > 0
            clearDrawingItem.toolTip = L("清除画板上的全部笔迹", "Remove all strokes from the drawing")
            menu.addItem(clearDrawingItem)
        }

        menu.addItem(.separator())

        let newRoot = NSMenuItem(title: L("新建", "New"), action: nil, keyEquivalent: "")
        let newMenu = NSMenu()
        for kind in NoteKind.allCases {
            let item = NSMenuItem(title: kind.displayName, action: #selector(newKindFromMenu(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = kind.rawValue
            item.image = NSImage(systemSymbolName: kind.symbolName, accessibilityDescription: kind.displayName)
            newMenu.addItem(item)
        }
        newRoot.submenu = newMenu
        menu.addItem(newRoot)

        let deleteItem = NSMenuItem(title: L("删除便签…", "Delete Note…"), action: #selector(deleteFromMenu), keyEquivalent: "")
        deleteItem.target = self
        deleteItem.isEnabled = !note.locked
        deleteItem.toolTip = note.locked ? L("请先解锁便签", "Unlock the note first") : nil
        menu.addItem(deleteItem)

        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: view.bounds.minY - 4), in: view)
    }

    @objc private func toggleCollapseFromMenu() {
        toggleCollapse()
    }

    @objc private func toggleLockFromMenu() {
        toggleLock()
    }

    @objc private func changeOpacityFromMenu(_ sender: NSMenuItem) {
        guard let number = sender.representedObject as? NSNumber else { return }
        setOpacity(number.doubleValue)
    }

    @objc private func exportFromMenu() {
        onRequestExport?(note.id)
    }

    @objc private func copyTextFromMenu() {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(fullText(), forType: .string)
    }

    @objc private func showFontsFromMenu() {
        textView.showFontPanel(nil)
    }

    @objc private func printFromMenu() {
        let printInfo = NSPrintInfo.shared
        printInfo.topMargin = 36
        printInfo.bottomMargin = 36
        printInfo.leftMargin = 36
        printInfo.rightMargin = 36
        let operation = NSPrintOperation(view: textView, printInfo: printInfo)
        operation.showsPrintPanel = true
        operation.showsProgressPanel = true
        operation.run()
    }

    @objc private func newKindFromMenu(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let kind = NoteKind(rawValue: raw) else { return }
        onRequestNewNote?(kind)
    }

    @objc private func copyTodoListFromMenu() {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(fullText(), forType: .string)
    }

    @objc private func clearCompletedTodosFromMenu() {
        guard !note.locked else {
            NSSound.beep()
            return
        }
        contentView.clearCompletedTodos()
    }

    @objc private func clearDrawingFromMenu() {
        guard !note.locked else {
            NSSound.beep()
            return
        }
        contentView.clearDrawing()
    }

    @objc private func deleteFromMenu() {
        guard !note.locked else {
            NSSound.beep()
            return
        }
        onRequestDelete?(note.id)
    }

    // MARK: - Popovers

    private func closePopovers() {
        colorPopover?.close()
        formatPopover?.close()
        colorPopover = nil
        formatPopover = nil
    }

    private func showColorPopover(from view: NSView) {
        contentView.hideTooltip()
        closePopovers()
        let controller = ColorPaletteViewController()
        controller.selectedColor = note.color
        controller.onSelect = { [weak self] color in
            self?.setColor(color)
        }
        controller.onDismiss = { [weak self] in
            self?.colorPopover?.close()
            self?.colorPopover = nil
        }

        let popover = NSPopover()
        popover.behavior = .transient
        popover.animates = true
        popover.delegate = self
        popover.contentViewController = controller
        popover.show(relativeTo: view.bounds, of: view, preferredEdge: .minY)
        colorPopover = popover
    }

    func popoverDidClose(_ notification: Notification) {
        guard let popover = notification.object as? NSPopover else { return }
        if colorPopover === popover {
            colorPopover = nil
        }
        if formatPopover === popover {
            formatPopover = nil
        }
    }

    private func showFormatPopover(from view: NSView) {
        contentView.hideTooltip()
        closePopovers()
        let controller = FormatPopoverViewController(
            textView: textView,
            themeColor: note.color.text,
            selection: textView.selectedRange()
        )
        controller.onDismiss = { [weak self] in
            self?.formatPopover?.close()
            self?.formatPopover = nil
        }

        let popover = NSPopover()
        popover.behavior = .transient
        popover.animates = true
        popover.delegate = self
        popover.contentViewController = controller
        popover.show(relativeTo: view.bounds, of: view, preferredEdge: .minY)
        formatPopover = popover
    }
}
