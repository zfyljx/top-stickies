#if DEBUG
import AppKit

/// Hidden developer self-check for the data format and the small state machines
/// behind the todo / drawing notes. Run with `TopStickies --self-test` in a debug build.
enum SelfTest {
    private static var failures: [String] = []

    static func run() -> Int32 {
        NSApplication.shared.setActivationPolicy(.prohibited)
        testLegacyNoteDecoding()
        testDrawingStrokeRoundTrip()
        testDrawingUndoRedo()
        testTodoReorder()
        testTodoClearCompleted()
        testRuntimeLocalization()

        guard failures.isEmpty else {
            for failure in failures {
                fputs("self-test: FAIL \(failure)\n", stderr)
            }
            return 1
        }
        print("self-test: ok")
        return 0
    }

    private static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures.append(message)
        }
    }

    // MARK: - Tests

    /// A v1.1.x note has no kind / todos / drawing / lock fields and must still load.
    private static func testLegacyNoteDecoding() {
        do {
            let note = Note.makeNew(
                frame: CGRect(x: 10, y: 20, width: 300, height: 280),
                color: .yellow,
                floatMode: .onTop,
                opacity: 1
            )
            let data = try JSONEncoder().encode(note)
            guard var object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                failures.append("legacy note: encoded note was not an object")
                return
            }
            for key in ["kindRaw", "todos", "drawingData", "isLocked"] {
                object.removeValue(forKey: key)
            }
            let legacyData = try JSONSerialization.data(withJSONObject: object)
            let decoded = try JSONDecoder().decode(Note.self, from: legacyData)
            check(decoded.kind == .text, "legacy note should default to .text")
            check(decoded.todoItems.isEmpty, "legacy note should have no todos")
            check(decoded.strokes.isEmpty, "legacy note should have no strokes")
            check(!decoded.locked, "legacy note should be unlocked")
        } catch {
            failures.append("legacy note decoding threw: \(error)")
        }
    }

    /// Strokes saved before colors existed must decode, and colored / eraser
    /// strokes must survive a round trip.
    private static func testDrawingStrokeRoundTrip() {
        do {
            let legacy = DrawingStroke(
                points: [CGPoint(x: 0.1, y: 0.2), CGPoint(x: 0.3, y: 0.4)],
                width: 6
            )
            let legacyData = try JSONEncoder().encode([legacy])
            let legacyJSON = String(data: legacyData, encoding: .utf8) ?? ""
            check(!legacyJSON.contains("colorRaw"), "nil color should not be encoded")
            check(!legacyJSON.contains("isEraser"), "nil eraser flag should not be encoded")
            let decodedLegacy = try JSONDecoder().decode([DrawingStroke].self, from: legacyData)
            check(decodedLegacy == [legacy], "legacy stroke should round-trip")
            check(decodedLegacy.first?.ink == nil, "legacy stroke should use the theme color")
            check(decodedLegacy.first?.erases == false, "legacy stroke should not be an eraser")

            let colored = DrawingStroke(
                points: [CGPoint(x: 0.5, y: 0.5)],
                width: 2.5,
                colorRaw: DrawingInkColor.coral.rawValue
            )
            let eraser = DrawingStroke(
                points: [CGPoint(x: 0.6, y: 0.6)],
                width: 12,
                isEraser: true
            )
            let data = try JSONEncoder().encode([colored, eraser])
            let decoded = try JSONDecoder().decode([DrawingStroke].self, from: data)
            check(decoded.first?.ink == .coral, "colored stroke should keep its ink")
            check(decoded.first?.erases == false, "colored stroke should not be an eraser")
            check(decoded.last?.erases == true, "eraser stroke should keep its flag")
        } catch {
            failures.append("drawing stroke round-trip threw: \(error)")
        }
    }

    private static func testDrawingUndoRedo() {
        let canvas = DrawingCanvasView(frame: NSRect(x: 0, y: 0, width: 320, height: 300))
        var observed: [DrawingStroke] = []
        canvas.onChange = { observed = $0 }

        let first = DrawingStroke(points: [CGPoint(x: 0.2, y: 0.2)], width: 2.5)
        let second = DrawingStroke(points: [CGPoint(x: 0.8, y: 0.8)], width: 6)
        canvas.configure(
            strokes: [first, second],
            inkColor: .black,
            backgroundColor: .white,
            isLocked: false
        )

        canvas.undo(nil)
        check(observed.count == 1, "undo should remove one stroke")
        canvas.redo(nil)
        check(observed.count == 2, "redo should restore the stroke")
        canvas.undo(nil)
        canvas.undo(nil)
        check(observed.isEmpty, "undo should be able to remove all strokes")
        canvas.redo(nil)
        check(observed.count == 1, "redo should restore the last undone stroke")
    }

    private static func testTodoReorder() {
        let todo = TodoEditorView(frame: NSRect(x: 0, y: 0, width: 320, height: 300))
        var items = [
            TodoItem(id: UUID(), text: "甲", isDone: false),
            TodoItem(id: UUID(), text: "乙", isDone: false),
            TodoItem(id: UUID(), text: "丙", isDone: false)
        ]
        todo.configure(items: items, textColor: .black, isLocked: false) { updated in
            items = updated
        }

        todo.moveItem(at: 0, to: 2)
        check(items.map(\.text) == ["乙", "丙", "甲"], "moving the first row down should reorder")
        todo.moveItem(at: 2, to: 0)
        check(items.map(\.text) == ["甲", "乙", "丙"], "moving the last row up should restore order")
        todo.moveItem(at: 1, to: 1)
        check(items.map(\.text) == ["甲", "乙", "丙"], "moving a row onto itself should be a no-op")
    }

    private static func testRuntimeLocalization() {
        let previous = AppLanguageManager.current
        defer { AppLanguageManager.current = previous }

        AppLanguageManager.current = .english
        check(L("中文", "English") == "English", "English localization should be active")
        check(NoteColor.yellow.displayName == "Butter", "color names should be localized")
        check(NoteKind.text.displayName == "Note", "note kinds should be localized")
        check(AppDate.noteTimestamp(Date()).contains("Today"), "dates should use English")
        let note = Note.makeNew(
            frame: CGRect(x: 0, y: 0, width: 300, height: 280),
            color: .yellow,
            floatMode: .normal,
            opacity: 1
        )
        check(note.displayTitle == "Untitled", "empty note title should be localized")

        let content = NoteContentView(frame: NSRect(x: 0, y: 0, width: 300, height: 280))
        content.configure(note: note)
        content.refreshLocalization()
        check(labels(in: content).contains("Write something…"), "note placeholder should refresh to English")

        let settings = SettingsViewController()
        _ = settings.view
        settings.rebuildForLanguageChange()
        let englishLabels = labels(in: settings.view)
        check(englishLabels.contains("General"), "settings should rebuild in English")
        check(englishLabels.contains("Language"), "language row should be localized")

        AppLanguageManager.current = .chinese
        content.refreshLocalization()
        check(labels(in: content).contains("写点什么…"), "note placeholder should switch back to Chinese")
        settings.rebuildForLanguageChange()
        check(labels(in: settings.view).contains("通用"), "settings should rebuild in Chinese")
    }

    private static func labels(in view: NSView) -> [String] {
        var result: [String] = []
        for subview in view.subviews {
            if let field = subview as? NSTextField {
                result.append(field.stringValue)
            }
            result += labels(in: subview)
        }
        return result
    }

    private static func testTodoClearCompleted() {
        let todo = TodoEditorView(frame: NSRect(x: 0, y: 0, width: 320, height: 300))
        var items = [
            TodoItem(id: UUID(), text: "甲", isDone: true),
            TodoItem(id: UUID(), text: "乙", isDone: false),
            TodoItem(id: UUID(), text: "丙", isDone: true)
        ]
        todo.configure(items: items, textColor: .black, isLocked: false) { updated in
            items = updated
        }
        check(todo.hasCompletedItems, "completed items should be detected")

        todo.clearCompleted()
        check(items.count == 1, "clear completed should remove done items")
        check(items.first?.text == "乙", "clear completed should keep open items")
        check(!todo.hasCompletedItems, "no completed items should remain")
    }
}
#endif
