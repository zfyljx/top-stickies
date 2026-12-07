import AppKit

/// A lightweight checklist editor used by `.todo` notes.
///
/// Supports inline editing, a completion summary, drag-to-reorder, and a small
/// keyboard workflow: Return adds the next item, Backspace on an empty row removes it.
final class TodoEditorView: NSView, NSTableViewDataSource, NSTableViewDelegate, NSMenuDelegate {
    private let tableView = NSTableView()
    private let scrollView = NSScrollView()
    private let addButton = NSButton(title: L("＋ 添加待办", "＋ Add To-do"), target: nil, action: nil)
    private let emptyLabel = NSTextField(labelWithString: L("还没有待办", "No to-dos yet"))

    private let summaryBar = NSView()
    private let progressBar = TodoProgressBar()
    private let progressLabel = NSTextField(labelWithString: "0/0")
    private let clearCompletedButton = NSButton(title: L("清除已完成", "Clear Completed"), target: nil, action: nil)
    private var summaryHeight: NSLayoutConstraint!

    private let rowIdentifier = NSUserInterfaceItemIdentifier("TodoRow")
    private let rowPasteboardType = NSPasteboard.PasteboardType("com.topstickies.todo-row")

    private let contextMenu = NSMenu()
    private var contextRow: Int?
    private var moveUpItem: NSMenuItem?
    private var moveDownItem: NSMenuItem?
    private var deleteRowItem: NSMenuItem?

    private var items: [TodoItem] = []
    private var isLocked = false
    private var textColor: NSColor = .black
    private var doneColor: NSColor = .secondaryLabelColor
    var onChange: (([TodoItem]) -> Void)?

    var hasCompletedItems: Bool {
        items.contains(where: \.isDone)
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setup()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setup() {
        tableView.headerView = nil
        tableView.rowHeight = 34
        tableView.intercellSpacing = NSSize(width: 0, height: 2)
        tableView.backgroundColor = .clear
        tableView.selectionHighlightStyle = .none
        tableView.allowsEmptySelection = true
        tableView.usesAlternatingRowBackgroundColors = false
        tableView.dataSource = self
        tableView.delegate = self
        tableView.columnAutoresizingStyle = .lastColumnOnlyAutoresizingStyle
        tableView.registerForDraggedTypes([rowPasteboardType])
        tableView.setDraggingSourceOperationMask(.move, forLocal: true)
        tableView.setDraggingSourceOperationMask([], forLocal: false)
        tableView.draggingDestinationFeedbackStyle = .regular
        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("todo"))
        column.resizingMask = .autoresizingMask
        tableView.addTableColumn(column)
        setUpContextMenu()

        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.documentView = tableView
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.scrollerStyle = .overlay

        emptyLabel.font = NSFont.systemFont(ofSize: 12)
        emptyLabel.textColor = .tertiaryLabelColor
        emptyLabel.alignment = .center
        emptyLabel.translatesAutoresizingMaskIntoConstraints = false
        emptyLabel.isHidden = true

        addButton.target = self
        addButton.action = #selector(addTapped)
        addButton.isBordered = false
        addButton.font = NSFont.systemFont(ofSize: 12, weight: .medium)
        addButton.contentTintColor = .linkColor
        addButton.translatesAutoresizingMaskIntoConstraints = false

        summaryBar.translatesAutoresizingMaskIntoConstraints = false
        summaryBar.isHidden = true

        progressBar.translatesAutoresizingMaskIntoConstraints = false
        progressBar.tint = textColor
        progressBar.setAccessibilityRole(.progressIndicator)
        progressBar.setAccessibilityLabel(L("待办完成进度", "To-do completion progress"))

        progressLabel.font = NSFont.monospacedDigitSystemFont(ofSize: 10.5, weight: .medium)
        progressLabel.textColor = .secondaryLabelColor
        progressLabel.translatesAutoresizingMaskIntoConstraints = false

        clearCompletedButton.target = self
        clearCompletedButton.action = #selector(clearCompletedTapped)
        clearCompletedButton.isBordered = false
        clearCompletedButton.font = NSFont.systemFont(ofSize: 10.5)
        clearCompletedButton.contentTintColor = .secondaryLabelColor
        clearCompletedButton.toolTip = L("移除所有已勾选的待办", "Remove all checked to-dos")
        clearCompletedButton.translatesAutoresizingMaskIntoConstraints = false
        clearCompletedButton.setContentHuggingPriority(.required, for: .horizontal)
        clearCompletedButton.setContentCompressionResistancePriority(.required, for: .horizontal)

        summaryBar.addSubview(progressBar)
        summaryBar.addSubview(progressLabel)
        summaryBar.addSubview(clearCompletedButton)

        addSubview(summaryBar)
        addSubview(scrollView)
        addSubview(emptyLabel)
        addSubview(addButton)

        summaryHeight = summaryBar.heightAnchor.constraint(equalToConstant: 0)

        NSLayoutConstraint.activate([
            summaryBar.topAnchor.constraint(equalTo: topAnchor, constant: 4),
            summaryBar.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            summaryBar.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            summaryHeight,

            progressBar.leadingAnchor.constraint(equalTo: summaryBar.leadingAnchor),
            progressBar.centerYAnchor.constraint(equalTo: summaryBar.centerYAnchor),
            progressBar.widthAnchor.constraint(equalToConstant: 54),
            progressBar.heightAnchor.constraint(equalToConstant: 5),

            progressLabel.leadingAnchor.constraint(equalTo: progressBar.trailingAnchor, constant: 6),
            progressLabel.centerYAnchor.constraint(equalTo: summaryBar.centerYAnchor),
            progressLabel.trailingAnchor.constraint(lessThanOrEqualTo: clearCompletedButton.leadingAnchor, constant: -8),

            clearCompletedButton.trailingAnchor.constraint(equalTo: summaryBar.trailingAnchor),
            clearCompletedButton.centerYAnchor.constraint(equalTo: summaryBar.centerYAnchor),

            scrollView.topAnchor.constraint(equalTo: summaryBar.bottomAnchor, constant: 2),
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
            scrollView.bottomAnchor.constraint(equalTo: addButton.topAnchor, constant: -4),

            addButton.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            addButton.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -2),
            addButton.heightAnchor.constraint(equalToConstant: 24),

            emptyLabel.centerXAnchor.constraint(equalTo: scrollView.centerXAnchor),
            emptyLabel.centerYAnchor.constraint(equalTo: scrollView.centerYAnchor)
        ])
    }

    private func setUpContextMenu() {
        contextMenu.delegate = self
        let up = NSMenuItem(title: L("上移", "Move Up"), action: #selector(moveContextRowUp), keyEquivalent: "")
        up.target = self
        let down = NSMenuItem(title: L("下移", "Move Down"), action: #selector(moveContextRowDown), keyEquivalent: "")
        down.target = self
        let delete = NSMenuItem(title: L("删除待办", "Delete To-do"), action: #selector(deleteContextRow), keyEquivalent: "")
        delete.target = self
        contextMenu.addItem(up)
        contextMenu.addItem(down)
        contextMenu.addItem(.separator())
        contextMenu.addItem(delete)
        moveUpItem = up
        moveDownItem = down
        deleteRowItem = delete
        tableView.menu = contextMenu
    }

    func menuWillOpen(_ menu: NSMenu) {
        guard menu === contextMenu else { return }
        let row = tableView.clickedRow
        contextRow = row
        let valid = row >= 0 && row < items.count && !isLocked
        moveUpItem?.isEnabled = valid && row > 0
        moveDownItem?.isEnabled = valid && row < items.count - 1
        deleteRowItem?.isEnabled = valid
    }

    func configure(items: [TodoItem], textColor: NSColor, isLocked: Bool, onChange: @escaping ([TodoItem]) -> Void) {
        self.items = items
        self.textColor = textColor
        self.doneColor = textColor.withAlphaComponent(0.45)
        self.isLocked = isLocked
        self.onChange = onChange
        addButton.isEnabled = !isLocked
        addButton.alphaValue = isLocked ? 0.4 : 1
        addButton.contentTintColor = isLocked ? textColor.withAlphaComponent(0.35) : .linkColor
        progressBar.tint = textColor
        progressLabel.textColor = textColor.withAlphaComponent(0.6)
        clearCompletedButton.contentTintColor = textColor.withAlphaComponent(0.6)
        tableView.reloadData()
        updateSummary()
        updateEmptyState()
    }

    func setLocked(_ locked: Bool) {
        isLocked = locked
        addButton.isEnabled = !locked
        addButton.alphaValue = locked ? 0.4 : 1
        addButton.contentTintColor = locked ? textColor.withAlphaComponent(0.35) : .linkColor
        clearCompletedButton.isEnabled = !locked
        clearCompletedButton.alphaValue = locked ? 0.4 : 1
        tableView.reloadData()
        updateSummary()
    }

    func refreshLocalization() {
        addButton.title = L("＋ 添加待办", "＋ Add To-do")
        emptyLabel.stringValue = L("还没有待办", "No to-dos yet")
        clearCompletedButton.title = L("清除已完成", "Clear Completed")
        clearCompletedButton.toolTip = L("移除所有已勾选的待办", "Remove all checked to-dos")
        progressBar.setAccessibilityLabel(L("待办完成进度", "To-do completion progress"))
        moveUpItem?.title = L("上移", "Move Up")
        moveDownItem?.title = L("下移", "Move Down")
        deleteRowItem?.title = L("删除待办", "Delete To-do")
        updateSummary()
        tableView.reloadData()
    }

    func focusFirstItem() {
        guard !isLocked else { return }
        if items.isEmpty {
            addTapped()
            return
        }
        focusRow(0)
    }

    func commitEditing() {
        window?.makeFirstResponder(nil)
    }

    func clearCompleted() {
        guard !isLocked, hasCompletedItems else { return }
        items.removeAll(where: \.isDone)
        notifyChange()
        tableView.reloadData()
        updateSummary()
        updateEmptyState()
    }

    private func updateEmptyState() {
        emptyLabel.isHidden = !items.isEmpty
    }

    private func updateSummary() {
        let total = items.count
        let done = items.filter(\.isDone).count
        summaryBar.isHidden = total == 0
        summaryHeight.constant = total == 0 ? 0 : 18

        progressBar.progress = total == 0 ? 0 : CGFloat(done) / CGFloat(total)
        progressLabel.stringValue = "\(done)/\(total)"
        progressLabel.toolTip = L("已完成 \(done) 项，共 \(total) 项", "\(done) of \(total) completed")
        progressBar.setAccessibilityValue("\(done)/\(total)")

        clearCompletedButton.isHidden = done == 0
        clearCompletedButton.isEnabled = !isLocked
        clearCompletedButton.alphaValue = isLocked ? 0.4 : 1
    }

    private func notifyChange() {
        onChange?(items)
    }

    private func focusRow(_ row: Int) {
        guard row >= 0, row < items.count else { return }
        layoutSubtreeIfNeeded()
        tableView.layoutSubtreeIfNeeded()
        tableView.scrollRowToVisible(row)
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            if let rowView = self.tableView.view(atColumn: 0, row: row, makeIfNecessary: true) as? TodoRowView {
                rowView.beginEditing()
            }
        }
    }

    // MARK: - Actions

    @objc private func addTapped() {
        guard !isLocked else { return }
        items.append(TodoItem(id: UUID(), text: "", isDone: false))
        notifyChange()
        tableView.reloadData()
        updateSummary()
        updateEmptyState()
        focusRow(items.count - 1)
    }

    @objc private func clearCompletedTapped() {
        clearCompleted()
    }

    private func toggle(id: UUID) {
        guard !isLocked, let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].isDone.toggle()
        notifyChange()
        tableView.reloadData(forRowIndexes: IndexSet(integer: index), columnIndexes: IndexSet(integer: 0))
        updateSummary()
    }

    private func commit(text: String, id: UUID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard items[index].text != trimmed else { return }
        items[index].text = trimmed
        notifyChange()
    }

    private func commitAndInsertAfter(text: String, id: UUID) {
        guard !isLocked else { return }
        commit(text: text, id: id)
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items.insert(TodoItem(id: UUID(), text: "", isDone: false), at: index + 1)
        notifyChange()
        tableView.reloadData()
        updateSummary()
        updateEmptyState()
        focusRow(index + 1)
    }

    private func delete(id: UUID) {
        guard !isLocked, let index = items.firstIndex(where: { $0.id == id }) else { return }
        items.remove(at: index)
        notifyChange()
        tableView.reloadData()
        updateSummary()
        updateEmptyState()
        if !items.isEmpty {
            focusRow(max(0, index - 1))
        }
    }

    @objc private func moveContextRowUp() {
        guard let row = contextRow else { return }
        moveItem(at: row, to: row - 1)
    }

    @objc private func moveContextRowDown() {
        guard let row = contextRow else { return }
        moveItem(at: row, to: row + 1)
    }

    @objc private func deleteContextRow() {
        guard let row = contextRow, row >= 0, row < items.count else { return }
        delete(id: items[row].id)
    }

    /// Moves a row to a final index in the resulting list. Shared by drag & drop
    /// and the context menu so both paths behave identically.
    func moveItem(at source: Int, to destination: Int) {
        guard !isLocked,
              source >= 0, source < items.count,
              destination >= 0, destination < items.count,
              source != destination else { return }
        let item = items.remove(at: source)
        items.insert(item, at: destination)
        notifyChange()
        tableView.reloadData()
        updateSummary()
    }

    private func deleteEmpty(id: UUID) {
        guard let index = items.firstIndex(where: { $0.id == id }),
              items[index].text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        delete(id: id)
    }

    // MARK: - Table

    func numberOfRows(in tableView: NSTableView) -> Int {
        items.count
    }

    func tableView(_ tableView: NSTableView, heightOfRow row: Int) -> CGFloat {
        34
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard row >= 0, row < items.count else { return nil }
        let cell: TodoRowView
        if let reused = tableView.makeView(withIdentifier: rowIdentifier, owner: self) as? TodoRowView {
            cell = reused
        } else {
            cell = TodoRowView(frame: .zero)
            cell.identifier = rowIdentifier
        }

        let item = items[row]
        cell.configure(
            item: item,
            textColor: textColor,
            doneColor: doneColor,
            isLocked: isLocked
        )
        cell.onToggle = { [weak self] in self?.toggle(id: item.id) }
        cell.onTextCommit = { [weak self] text in self?.commit(text: text, id: item.id) }
        cell.onReturn = { [weak self] text in self?.commitAndInsertAfter(text: text, id: item.id) }
        cell.onDeleteEmpty = { [weak self] in self?.deleteEmpty(id: item.id) }
        cell.onDelete = { [weak self] in self?.delete(id: item.id) }
        return cell
    }

    // MARK: - Drag & drop reorder

    func tableView(_ tableView: NSTableView, pasteboardWriterForRow row: Int) -> NSPasteboardWriting? {
        guard !isLocked, row >= 0, row < items.count else { return nil }
        let pasteboardItem = NSPasteboardItem()
        pasteboardItem.setString(items[row].id.uuidString, forType: rowPasteboardType)
        return pasteboardItem
    }

    func tableView(
        _ tableView: NSTableView,
        validateDrop info: NSDraggingInfo,
        proposedRow row: Int,
        proposedDropOperation dropOperation: NSTableView.DropOperation
    ) -> NSDragOperation {
        guard !isLocked, draggedItemID(from: info) != nil else { return [] }
        tableView.setDropRow(row, dropOperation: .above)
        return .move
    }

    func tableView(
        _ tableView: NSTableView,
        acceptDrop info: NSDraggingInfo,
        row: Int,
        dropOperation: NSTableView.DropOperation
    ) -> Bool {
        guard !isLocked,
              let id = draggedItemID(from: info),
              let source = items.firstIndex(where: { $0.id == id }) else { return false }

        let destination = source < row ? row - 1 : row
        moveItem(at: source, to: destination)
        return true
    }

    private func draggedItemID(from info: NSDraggingInfo) -> UUID? {
        guard let string = info.draggingPasteboard.string(forType: rowPasteboardType) else { return nil }
        return UUID(uuidString: string)
    }
}

final class TodoRowView: NSTableCellView, NSTextFieldDelegate {
    private let dragHandle = TodoDragHandleView()
    private let checkbox = NSButton(checkboxWithTitle: "", target: nil, action: nil)
    private let todoField = NSTextField()
    private let deleteButton = NSButton()
    private var itemID: UUID?

    var onToggle: (() -> Void)?
    var onTextCommit: ((String) -> Void)?
    var onReturn: ((String) -> Void)?
    var onDeleteEmpty: (() -> Void)?
    var onDelete: (() -> Void)?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setup()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setup() {
        checkbox.target = self
        checkbox.action = #selector(toggleTapped)
        checkbox.translatesAutoresizingMaskIntoConstraints = false
        checkbox.setAccessibilityLabel(L("完成", "Done"))

        todoField.isBordered = false
        todoField.drawsBackground = false
        todoField.focusRingType = .none
        todoField.font = NSFont.systemFont(ofSize: 13)
        todoField.placeholderString = L("待办内容", "To-do")
        todoField.lineBreakMode = .byTruncatingTail
        todoField.usesSingleLineMode = true
        todoField.delegate = self
        todoField.target = self
        todoField.action = #selector(textAction)
        todoField.translatesAutoresizingMaskIntoConstraints = false

        deleteButton.image = NSImage(systemSymbolName: "xmark.circle.fill", accessibilityDescription: L("删除待办", "Delete to-do"))
        deleteButton.isBordered = false
        deleteButton.imageScaling = .scaleProportionallyDown
        deleteButton.contentTintColor = .tertiaryLabelColor
        deleteButton.toolTip = L("删除待办", "Delete to-do")
        deleteButton.target = self
        deleteButton.action = #selector(deleteTapped)
        deleteButton.translatesAutoresizingMaskIntoConstraints = false

        let handleConfig = NSImage.SymbolConfiguration(pointSize: 8, weight: .semibold)
        dragHandle.image = NSImage(systemSymbolName: "line.3.horizontal", accessibilityDescription: L("拖动排序", "Drag to reorder"))?
            .withSymbolConfiguration(handleConfig)
        dragHandle.imageScaling = .scaleProportionallyDown
        dragHandle.contentTintColor = .tertiaryLabelColor
        dragHandle.toolTip = L("拖动排序", "Drag to reorder")
        dragHandle.translatesAutoresizingMaskIntoConstraints = false

        addSubview(dragHandle)
        addSubview(checkbox)
        addSubview(todoField)
        addSubview(deleteButton)

        NSLayoutConstraint.activate([
            dragHandle.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 3),
            dragHandle.centerYAnchor.constraint(equalTo: centerYAnchor),
            dragHandle.widthAnchor.constraint(equalToConstant: 12),
            dragHandle.heightAnchor.constraint(equalToConstant: 14),

            checkbox.leadingAnchor.constraint(equalTo: dragHandle.trailingAnchor, constant: 3),
            checkbox.centerYAnchor.constraint(equalTo: centerYAnchor),
            checkbox.widthAnchor.constraint(equalToConstant: 18),
            checkbox.heightAnchor.constraint(equalToConstant: 18),

            todoField.leadingAnchor.constraint(equalTo: checkbox.trailingAnchor, constant: 8),
            todoField.trailingAnchor.constraint(equalTo: deleteButton.leadingAnchor, constant: -8),
            todoField.centerYAnchor.constraint(equalTo: centerYAnchor),
            todoField.heightAnchor.constraint(equalToConstant: 22),

            deleteButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
            deleteButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            deleteButton.widthAnchor.constraint(equalToConstant: 20),
            deleteButton.heightAnchor.constraint(equalToConstant: 20)
        ])
    }

    func configure(item: TodoItem, textColor: NSColor, doneColor: NSColor, isLocked: Bool) {
        itemID = item.id
        checkbox.setAccessibilityLabel(L("完成", "Done"))
        todoField.placeholderString = L("待办内容", "To-do")
        deleteButton.toolTip = L("删除待办", "Delete to-do")
        dragHandle.toolTip = L("拖动排序", "Drag to reorder")
        checkbox.state = item.isDone ? .on : .off
        checkbox.isEnabled = !isLocked
        todoField.isEditable = !isLocked
        todoField.isSelectable = true
        todoField.textColor = item.isDone ? doneColor : textColor
        todoField.stringValue = item.text
        deleteButton.isEnabled = !isLocked
        deleteButton.alphaValue = isLocked ? 0.25 : 0.7

        if item.isDone, !item.text.isEmpty {
            todoField.attributedStringValue = NSAttributedString(
                string: item.text,
                attributes: [
                    .font: NSFont.systemFont(ofSize: 13),
                    .foregroundColor: doneColor,
                    .strikethroughStyle: NSUnderlineStyle.single.rawValue
                ]
            )
        } else {
            todoField.attributedStringValue = NSAttributedString(
                string: item.text,
                attributes: [
                    .font: NSFont.systemFont(ofSize: 13),
                    .foregroundColor: textColor
                ]
            )
        }
    }

    func beginEditing() {
        window?.makeFirstResponder(todoField)
        todoField.selectText(nil)
    }

    @objc private func toggleTapped() {
        onToggle?()
    }

    @objc private func textAction() {
        onTextCommit?(todoField.stringValue)
    }

    @objc private func deleteTapped() {
        onDelete?()
    }

    func controlTextDidEndEditing(_ obj: Notification) {
        onTextCommit?(todoField.stringValue)
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        if commandSelector == #selector(NSResponder.insertNewline(_:)) {
            let value = todoField.stringValue
            // End editing before the table reloads so the old field editor is
            // not left first responder on a removed / reused row.
            window?.makeFirstResponder(nil)
            onReturn?(value)
            return true
        }
        if commandSelector == #selector(NSResponder.deleteBackward(_:)) {
            let isEmpty = todoField.stringValue
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .isEmpty
            if isEmpty {
                window?.makeFirstResponder(nil)
                onDeleteEmpty?()
                return true
            }
        }
        return false
    }
}

/// A purely decorative drag affordance. Returning `nil` from `hitTest` lets the
/// table view start a row drag from the handle instead of swallowing the mouse.
final class TodoDragHandleView: NSImageView {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

/// A slim rounded progress track shown above the checklist.
final class TodoProgressBar: NSView {
    var progress: CGFloat = 0 {
        didSet { needsDisplay = true }
    }
    var tint: NSColor = .black {
        didSet { needsDisplay = true }
    }

    override func draw(_ dirtyRect: NSRect) {
        let trackRect = NSRect(
            x: 0,
            y: bounds.midY - 2.5,
            width: bounds.width,
            height: 5
        )
        let radius: CGFloat = 2.5
        tint.withAlphaComponent(0.16).setFill()
        NSBezierPath(roundedRect: trackRect, xRadius: radius, yRadius: radius).fill()

        let clamped = max(0, min(1, progress))
        guard clamped > 0 else { return }
        let fillRect = NSRect(
            x: 0,
            y: trackRect.minY,
            width: max(4, bounds.width * clamped),
            height: trackRect.height
        )
        tint.withAlphaComponent(0.72).setFill()
        NSBezierPath(roundedRect: fillRect, xRadius: radius, yRadius: radius).fill()
    }
}
