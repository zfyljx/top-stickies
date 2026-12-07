import AppKit

final class NoteManagerWindowController: NSWindowController {
    private let manager = NoteManagerViewController()

    init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 580, height: 500),
            styleMask: [.titled, .closable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = L("搜索便签", "Search Notes")
        window.isReleasedWhenClosed = false
        window.level = .modalPanel
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        window.minSize = NSSize(width: 440, height: 320)
        window.contentViewController = manager
        window.center()
        super.init(window: window)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func languageDidChange() {
        window?.title = L("搜索便签", "Search Notes")
        manager.languageDidChange()
    }

    func showAndFocus() {
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
        manager.focusSearch()
    }
}

final class NoteManagerViewController: NSViewController, NSTableViewDataSource, NSTableViewDelegate, NSSearchFieldDelegate {
    private let store = NoteStore.shared
    private let searchField = NSSearchField()
    private let tableView = NoteManagerTableView()
    private let scrollView = NSScrollView()
    private let emptyLabel = NSTextField(labelWithString: "")
    private let countLabel = NSTextField(labelWithString: "")
    private let openButton = NSButton(title: L("打开", "Open"), target: nil, action: nil)
    private let newButton = NSButton(title: L("新建便签", "New Note"), target: nil, action: nil)
    private let closeButton = NSButton(title: L("关闭", "Close"), target: nil, action: nil)
    private var notes: [Note] = []
    private var storeObserver: NSObjectProtocol?

    override func loadView() {
        let root = NSView(frame: NSRect(x: 0, y: 0, width: 580, height: 500))

        searchField.placeholderString = L("搜索便签内容…", "Search notes…")
        searchField.font = NSFont.systemFont(ofSize: 13)
        searchField.delegate = self
        searchField.sendsWholeSearchString = false
        searchField.sendsSearchStringImmediately = true
        searchField.translatesAutoresizingMaskIntoConstraints = false

        tableView.headerView = nil
        tableView.rowHeight = 56
        tableView.intercellSpacing = NSSize(width: 0, height: 1)
        tableView.backgroundColor = .clear
        tableView.selectionHighlightStyle = .regular
        tableView.usesAlternatingRowBackgroundColors = false
        tableView.allowsEmptySelection = true
        tableView.dataSource = self
        tableView.delegate = self
        tableView.target = self
        tableView.doubleAction = #selector(openSelected)
        tableView.onReturn = { [weak self] in self?.openSelected() }
        tableView.onCancel = { [weak self] in self?.closeWindow() }

        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("note"))
        column.resizingMask = .autoresizingMask
        tableView.addTableColumn(column)

        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.documentView = tableView
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.borderType = .noBorder
        scrollView.drawsBackground = true
        scrollView.backgroundColor = .textBackgroundColor
        scrollView.wantsLayer = true
        scrollView.layer?.cornerRadius = 8
        scrollView.layer?.masksToBounds = true
        scrollView.layer?.borderWidth = 1
        scrollView.layer?.borderColor = NSColor.separatorColor.withAlphaComponent(0.55).cgColor

        emptyLabel.stringValue = L("还没有便签", "No notes yet")
        emptyLabel.font = NSFont.systemFont(ofSize: 12)
        emptyLabel.textColor = .tertiaryLabelColor
        emptyLabel.translatesAutoresizingMaskIntoConstraints = false
        emptyLabel.isHidden = true

        countLabel.font = NSFont.systemFont(ofSize: 11)
        countLabel.textColor = .secondaryLabelColor
        countLabel.translatesAutoresizingMaskIntoConstraints = false

        newButton.target = self
        newButton.action = #selector(newNote)
        newButton.bezelStyle = .rounded
        newButton.controlSize = .small
        newButton.translatesAutoresizingMaskIntoConstraints = false

        openButton.target = self
        openButton.action = #selector(openSelected)
        openButton.bezelStyle = .rounded
        openButton.controlSize = .small
        openButton.keyEquivalent = "\r"
        openButton.translatesAutoresizingMaskIntoConstraints = false

        closeButton.target = self
        closeButton.action = #selector(closeWindowAction)
        closeButton.bezelStyle = .rounded
        closeButton.controlSize = .small
        closeButton.translatesAutoresizingMaskIntoConstraints = false

        root.addSubview(searchField)
        root.addSubview(scrollView)
        root.addSubview(emptyLabel)
        root.addSubview(countLabel)
        root.addSubview(newButton)
        root.addSubview(openButton)
        root.addSubview(closeButton)

        NSLayoutConstraint.activate([
            searchField.topAnchor.constraint(equalTo: root.topAnchor, constant: 14),
            searchField.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 16),
            searchField.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -16),
            searchField.heightAnchor.constraint(equalToConstant: 26),

            scrollView.topAnchor.constraint(equalTo: searchField.bottomAnchor, constant: 12),
            scrollView.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 16),
            scrollView.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -16),
            scrollView.bottomAnchor.constraint(equalTo: countLabel.topAnchor, constant: -12),

            emptyLabel.centerXAnchor.constraint(equalTo: scrollView.centerXAnchor),
            emptyLabel.centerYAnchor.constraint(equalTo: scrollView.centerYAnchor),

            countLabel.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 18),
            countLabel.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -16),

            closeButton.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -16),
            closeButton.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -12),

            openButton.trailingAnchor.constraint(equalTo: closeButton.leadingAnchor, constant: -8),
            openButton.centerYAnchor.constraint(equalTo: closeButton.centerYAnchor),

            newButton.trailingAnchor.constraint(equalTo: openButton.leadingAnchor, constant: -8),
            newButton.centerYAnchor.constraint(equalTo: closeButton.centerYAnchor)
        ])

        view = root

        storeObserver = NotificationCenter.default.addObserver(
            forName: .topStickiesNotesDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.reload()
        }
    }

    override func viewDidAppear() {
        super.viewDidAppear()
        reload()
        focusSearch()
    }

    func languageDidChange() {
        searchField.placeholderString = L("搜索便签内容…", "Search notes…")
        openButton.title = L("打开", "Open")
        newButton.title = L("新建便签", "New Note")
        closeButton.title = L("关闭", "Close")
        reload()
    }

    func focusSearch() {
        searchField.becomeFirstResponder()
        searchField.currentEditor()?.selectAll(nil)
    }

    private func closeWindow() {
        view.window?.close()
    }

    // MARK: - Filtering

    private func reload() {
        guard isViewLoaded else { return }
        let query = searchField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)

        var filtered = store.notes
        if !query.isEmpty {
            filtered = filtered.filter {
                $0.searchableText.localizedCaseInsensitiveContains(query)
            }
        }
        filtered.sort { $0.modifiedAt > $1.modifiedAt }
        notes = filtered

        let previousID = selectedNoteID()
        tableView.reloadData()

        if let previousID, let index = notes.firstIndex(where: { $0.id == previousID }) {
            tableView.selectRowIndexes(IndexSet(integer: index), byExtendingSelection: false)
        } else if !notes.isEmpty {
            tableView.selectRowIndexes(IndexSet(integer: 0), byExtendingSelection: false)
        } else {
            tableView.deselectAll(nil)
        }

        countLabel.stringValue = L(notes.isEmpty ? "0 张便签" : "\(notes.count) 张便签", notes.isEmpty ? "0 notes" : "\(notes.count) note\(notes.count == 1 ? "" : "s")")
        openButton.isEnabled = !notes.isEmpty
        emptyLabel.stringValue = query.isEmpty ? L("还没有便签", "No notes yet") : L("没有匹配的便签", "No matching notes")
        emptyLabel.isHidden = !notes.isEmpty
    }

    private func selectedNoteID() -> UUID? {
        let row = tableView.selectedRow
        guard row >= 0, row < notes.count else { return nil }
        return notes[row].id
    }

    private func selectedNote() -> Note? {
        let row = tableView.selectedRow
        guard row >= 0, row < notes.count else {
            return notes.first
        }
        return notes[row]
    }

    // MARK: - Actions

    @objc private func openSelected() {
        guard let note = selectedNote() else { return }
        closeWindow()
        (NSApp.delegate as? AppDelegate)?.focusNote(id: note.id)
    }

    @objc private func newNote() {
        closeWindow()
        (NSApp.delegate as? AppDelegate)?.newNote(nil)
    }

    @objc private func closeWindowAction() {
        closeWindow()
    }

    // MARK: - Search field

    func controlTextDidChange(_ obj: Notification) {
        reload()
    }

    // MARK: - Table

    func numberOfRows(in tableView: NSTableView) -> Int {
        notes.count
    }

    func tableView(_ tableView: NSTableView, heightOfRow row: Int) -> CGFloat {
        56
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard row >= 0, row < notes.count else { return nil }
        let identifier = NSUserInterfaceItemIdentifier("NoteManagerRow")
        let cell: NoteManagerRowView
        if let reused = tableView.makeView(withIdentifier: identifier, owner: self) as? NoteManagerRowView {
            cell = reused
        } else {
            cell = NoteManagerRowView(frame: .zero)
            cell.identifier = identifier
        }
        cell.configure(with: notes[row])
        return cell
    }
}

// MARK: - Table & row

final class NoteManagerTableView: NSTableView {
    var onReturn: (() -> Void)?
    var onCancel: (() -> Void)?

    override func keyDown(with event: NSEvent) {
        switch Int(event.keyCode) {
        case 36, 76: // Return / keypad Enter
            onReturn?()
        case 53: // Escape
            onCancel?()
        default:
            super.keyDown(with: event)
        }
    }
}

final class NoteManagerRowView: NSTableCellView {
    private let colorDot = NSImageView()
    private let titleLabel = NSTextField(labelWithString: "")
    private let snippetLabel = NSTextField(labelWithString: "")
    private let dateLabel = NSTextField(labelWithString: "")
    private let lockView = NSImageView()

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setup()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setup() {
        colorDot.translatesAutoresizingMaskIntoConstraints = false
        colorDot.imageScaling = .scaleProportionallyDown

        titleLabel.font = NSFont.systemFont(ofSize: 13, weight: .semibold)
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.usesSingleLineMode = true
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        snippetLabel.font = NSFont.systemFont(ofSize: 11)
        snippetLabel.textColor = .secondaryLabelColor
        snippetLabel.lineBreakMode = .byTruncatingTail
        snippetLabel.usesSingleLineMode = true
        snippetLabel.translatesAutoresizingMaskIntoConstraints = false

        dateLabel.font = NSFont.monospacedDigitSystemFont(ofSize: 9.5, weight: .regular)
        dateLabel.textColor = .tertiaryLabelColor
        dateLabel.alignment = .right
        dateLabel.translatesAutoresizingMaskIntoConstraints = false

        lockView.translatesAutoresizingMaskIntoConstraints = false
        lockView.imageScaling = .scaleProportionallyDown
        lockView.contentTintColor = .tertiaryLabelColor
        lockView.image = NSImage(systemSymbolName: "lock.fill", accessibilityDescription: L("已锁定", "Locked"))

        addSubview(colorDot)
        addSubview(titleLabel)
        addSubview(snippetLabel)
        addSubview(dateLabel)
        addSubview(lockView)

        NSLayoutConstraint.activate([
            colorDot.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            colorDot.centerYAnchor.constraint(equalTo: centerYAnchor),
            colorDot.widthAnchor.constraint(equalToConstant: 14),
            colorDot.heightAnchor.constraint(equalToConstant: 14),

            lockView.trailingAnchor.constraint(equalTo: dateLabel.leadingAnchor, constant: -8),
            lockView.centerYAnchor.constraint(equalTo: centerYAnchor),
            lockView.widthAnchor.constraint(equalToConstant: 12),
            lockView.heightAnchor.constraint(equalToConstant: 12),

            dateLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            dateLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            dateLabel.widthAnchor.constraint(equalToConstant: 105),

            titleLabel.leadingAnchor.constraint(equalTo: colorDot.trailingAnchor, constant: 10),
            titleLabel.topAnchor.constraint(equalTo: topAnchor, constant: 9),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: lockView.leadingAnchor, constant: -8),

            snippetLabel.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            snippetLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 2),
            snippetLabel.trailingAnchor.constraint(lessThanOrEqualTo: lockView.leadingAnchor, constant: -8)
        ])
    }

    func configure(with note: Note) {
        colorDot.image = AppImages.colorDot(note.color.background, diameter: 9)
        titleLabel.stringValue = note.displayTitle

        let lines = note.searchableText
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        let body = lines.dropFirst().joined(separator: " · ")
        snippetLabel.stringValue = body.isEmpty ? L("空便签", "Untitled") : String(body.prefix(140))

        dateLabel.stringValue = AppDate.menuTimestamp(note.modifiedAt)
        lockView.isHidden = !note.locked
        lockView.image = NSImage(systemSymbolName: "lock.fill", accessibilityDescription: L("已锁定", "Locked"))
    }
}
