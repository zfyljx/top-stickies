import AppKit

/// Hidden developer helper: `TopStickies --snapshot <path>` renders the default
/// welcome note to a PNG without showing any UI. Used for design checks.
enum SnapshotTool {
    static func run(path: String) {
        render(path: path, kind: "note")
    }

    static func runPopover(path: String, kind: String) {
        render(path: path, kind: kind)
    }

    static func runTodo(path: String) {
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)
        var note = Note.makeNew(
            frame: CGRect(x: 0, y: 0, width: 320, height: 320),
            color: .pink,
            floatMode: .fullscreen,
            opacity: 1,
            kind: .todo
        )
        note.todos = [
            TodoItem(id: UUID(), text: "整理设计稿", isDone: true),
            TodoItem(id: UUID(), text: "给妈妈打电话", isDone: false),
            TodoItem(id: UUID(), text: "买咖啡豆", isDone: true),
            TodoItem(id: UUID(), text: "周五看展", isDone: false),
            TodoItem(id: UUID(), text: "回复客户邮件", isDone: false)
        ]
        note.modifiedAt = Date()
        renderNote(note: note, size: NSSize(width: 320, height: 340), path: path)
    }

    static func runModeTooltip(path: String) {
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)
        let note = Note.makeNew(
            frame: CGRect(x: 0, y: 0, width: 320, height: 300),
            color: .yellow,
            floatMode: .fullscreen,
            opacity: 1
        )
        let size = NSSize(width: 320, height: 300)
        let container = NSView(frame: NSRect(origin: .zero, size: size))
        container.wantsLayer = true
        container.layer?.cornerRadius = NoteLayout.cornerRadius
        container.layer?.masksToBounds = true
        let window = NSWindow(
            contentRect: NSRect(x: -3000, y: 0, width: size.width, height: size.height),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.isOpaque = false
        window.backgroundColor = note.color.background
        window.contentView = container
        let content = NoteContentView(frame: NSRect(origin: .zero, size: size))
        container.addSubview(content)
        content.configure(note: note)
        content.setLocked(false)
        content.setControlsHighlighted(true)
        window.layoutIfNeeded()
        content.layoutSubtreeIfNeeded()
        content.displayIfNeeded()

        func find<T: NSView>(_ type: T.Type, in view: NSView) -> [T] {
            var result: [T] = []
            for sub in view.subviews {
                if let typed = sub as? T { result.append(typed) }
                result += find(type, in: sub)
            }
            return result
        }
        if let todoButton = find(ModeButton.self, in: content).first(where: { $0.kind == .todo }) {
            todoButton.onHoverChanged?(true)
            RunLoop.current.run(until: Date().addingTimeInterval(0.5))
            content.layoutSubtreeIfNeeded()
        }

        guard let rep = container.bitmapImageRepForCachingDisplay(in: container.bounds) else { return }
        container.cacheDisplay(in: container.bounds, to: rep)
        if let png = rep.representation(using: .png, properties: [:]) {
            try? png.write(to: URL(fileURLWithPath: path))
            print("snapshot: wrote \(path)")
        }
    }

    static func runDrawing(path: String) {
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)
        var note = Note.makeNew(
            frame: CGRect(x: 0, y: 0, width: 320, height: 340),
            color: .blue,
            floatMode: .fullscreen,
            opacity: 1,
            kind: .drawing
        )
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
        var face: [CGPoint] = []
        for i in 0...64 {
            let a = CGFloat(i) / 64 * 2 * .pi
            face.append(CGPoint(x: 0.5 + cos(a) * 0.22, y: 0.52 + sin(a) * 0.22))
        }
        var smile: [CGPoint] = []
        for i in 0...32 {
            let a = CGFloat(i) / 32 * .pi
            smile.append(CGPoint(x: 0.5 + cos(a) * 0.13, y: 0.46 - sin(a) * 0.13))
        }
        var wave: [CGPoint] = []
        for i in 0...40 {
            let t = CGFloat(i) / 40
            wave.append(CGPoint(x: 0.18 + t * 0.64, y: 0.20 + sin(t * .pi * 2) * 0.035))
        }
        var eraseGap: [CGPoint] = []
        for i in 0...8 {
            let t = CGFloat(i) / 8
            eraseGap.append(CGPoint(x: 0.42 + t * 0.08, y: 0.16 + t * 0.06))
        }
        note.strokes = [
            DrawingStroke(points: smile, width: 6, colorRaw: DrawingInkColor.coral.rawValue),
            DrawingStroke(points: face, width: 2.5),
            DrawingStroke(points: [p(0.43, 0.58), p(0.43, 0.62)], width: 6, colorRaw: DrawingInkColor.ocean.rawValue),
            DrawingStroke(points: [p(0.57, 0.58), p(0.57, 0.62)], width: 6, colorRaw: DrawingInkColor.ocean.rawValue),
            DrawingStroke(points: wave, width: 12, colorRaw: DrawingInkColor.marigold.rawValue),
            DrawingStroke(points: eraseGap, width: 12, isEraser: true),
            DrawingStroke(points: [p(0.30, 0.82), p(0.70, 0.82)], width: 2.5, colorRaw: DrawingInkColor.leaf.rawValue)
        ]
        note.modifiedAt = Date()
        renderNote(note: note, size: NSSize(width: 320, height: 340), path: path)
    }

    static func runTooltip(path: String) {
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)
        var note = WelcomeNote.make()
        note.frame = CGRect(x: 0, y: 0, width: 320, height: 376)
        renderNote(note: note, size: NSSize(width: 320, height: 356), path: path, tooltip: "文字格式")
    }

    static func runLocked(path: String) {
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)
        var note = Note.makeNew(
            frame: CGRect(x: 0, y: 0, width: 320, height: 300),
            color: .blue,
            floatMode: .fullscreen,
            opacity: 1
        )
        note.isLocked = true
        renderNote(note: note, size: NSSize(width: 320, height: 300), path: path)
    }

    static func runManager(path: String) {
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)
        let controller = NoteManagerViewController()
        let view = controller.view
        view.frame = NSRect(x: 0, y: 0, width: 580, height: 500)
        view.wantsLayer = true
        view.layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor

        let window = NSWindow(
            contentRect: NSRect(x: -3000, y: 0, width: 580, height: 500),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.contentView = view
        controller.viewDidAppear()
        window.layoutIfNeeded()
        view.layoutSubtreeIfNeeded()
        view.displayIfNeeded()
        writeImage(of: view, path: path)
    }

    static func runNoteSwitch(path: String) {
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)
        AppLanguageManager.current = .chinese
        var note = Note.makeNew(
            frame: CGRect(x: 0, y: 0, width: 320, height: 340),
            color: .pink,
            floatMode: .fullscreen,
            opacity: 1,
            kind: .todo
        )
        note.todos = [
            TodoItem(id: UUID(), text: "整理设计稿", isDone: false),
            TodoItem(id: UUID(), text: "买咖啡豆", isDone: true)
        ]
        note.modifiedAt = Date()
        let controller = NoteWindowController(note: note)
        _ = controller.window
        AppLanguageManager.current = .english
        controller.languageDidChange()
        guard let view = controller.window?.contentView else { return }
        view.frame = NSRect(x: 0, y: 0, width: 320, height: 340)
        view.wantsLayer = true
        view.layer?.backgroundColor = note.color.background.cgColor
        view.layoutSubtreeIfNeeded()
        view.displayIfNeeded()
        writeImage(of: view, path: path)
        controller.window?.close()
    }

    static func runSettingsSwitch(path: String) {
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)
        AppLanguageManager.current = .chinese
        let controller = SettingsWindowController()
        _ = controller.window
        controller.languageDidChange()
        AppLanguageManager.current = .english
        controller.languageDidChange()
        guard let view = controller.window?.contentView else { return }
        view.frame = NSRect(x: 0, y: 0, width: 460, height: 680)
        view.wantsLayer = true
        view.layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
        view.layoutSubtreeIfNeeded()
        view.displayIfNeeded()
        writeImage(of: view, path: path)
    }

    static func runSettings(path: String) {
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)
        let controller = SettingsViewController()
        let view = controller.view
        view.frame = NSRect(x: 0, y: 0, width: 460, height: 680)
        view.wantsLayer = true
        view.layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor

        let window = NSWindow(
            contentRect: NSRect(x: -3000, y: 0, width: 460, height: 680),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.contentView = view
        window.layoutIfNeeded()
        view.layoutSubtreeIfNeeded()
        view.displayIfNeeded()
        writeImage(of: view, path: path)
    }

    static func runSample(path: String, colorRaw: String) {
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)

        let color = NoteColor(rawValue: colorRaw) ?? .yellow
        let (title, body): (String, String)
        switch color {
        case .yellow:
            (title, body) = ("本周待办", "· 整理设计稿\n· 给妈妈打个电话\n· 买一包咖啡豆\n· 周五看展")
        case .blue:
            (title, body) = ("灵感碎片", "看全屏视频时\n也能随时记下想法。\n\n⌃⌥N 一秒新建便签")
        case .pink:
            (title, body) = ("购物清单", "牛奶\n鸡蛋\n全麦面包\n橙子\n\n记得带帆布袋")
        case .purple:
            (title, body) = ("读书笔记", "《设计中的设计》\n\n设计不是造物，\n而是让人重新发现日常。")
        case .green:
            (title, body) = ("今日专注", "09:00–11:00  写方案\n14:00–15:30  评审\n16:00  跑步 5km")
        case .orange:
            (title, body) = ("出行清单", "身份证\n充电宝\n耳机\n雨伞")
        case .graphite:
            (title, body) = ("待整理", "把散落的想法先放在这里，\n晚一点再慢慢归档。")
        }

        let titleFont = NSFont.systemFont(ofSize: 18, weight: .semibold)
        let bodyFont = NSFont.systemFont(ofSize: 13.5)
        let bodyStyle = NSMutableParagraphStyle()
        bodyStyle.lineSpacing = 4
        bodyStyle.paragraphSpacing = 6

        let content = NSMutableAttributedString()
        content.append(NSAttributedString(string: title + "\n\n", attributes: [
            .font: titleFont,
            .foregroundColor: color.text,
            .paragraphStyle: bodyStyle
        ]))
        content.append(NSAttributedString(string: body, attributes: [
            .font: bodyFont,
            .foregroundColor: color.text.withAlphaComponent(0.9),
            .paragraphStyle: bodyStyle
        ]))

        var note = Note.makeNew(
            frame: CGRect(x: 0, y: 0, width: 320, height: 300),
            color: color,
            floatMode: .fullscreen,
            opacity: 1
        )
        note.rtfData = content.rtf(
            from: NSRange(location: 0, length: content.length),
            documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf]
        ) ?? Data()
        note.modifiedAt = Date()

        renderNote(note: note, size: NSSize(width: 320, height: 300), path: path)
    }

    private static func render(path: String, kind: String) {
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)

        if kind == "format" || kind == "color" {
            renderPopover(path: path, kind: kind)
            return
        }

        let note = WelcomeNote.make()
        let size = note.frame.size
        renderNote(note: note, size: size, path: path)
    }

    private static func writeImage(of view: NSView, path: String) {
        guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else {
            fputs("snapshot: could not create bitmap\n", stderr)
            return
        }
        view.cacheDisplay(in: view.bounds, to: rep)
        guard let png = rep.representation(using: .png, properties: [:]) else {
            fputs("snapshot: could not encode png\n", stderr)
            return
        }
        do {
            try png.write(to: URL(fileURLWithPath: path))
            print("snapshot: wrote \(path) (\(rep.pixelsWide)x\(rep.pixelsHigh))")
        } catch {
            fputs("snapshot: \(error)\n", stderr)
        }
    }

    private static func renderNote(note: Note, size: NSSize, path: String, tooltip: String? = nil) {
        let container = NSView(frame: NSRect(origin: .zero, size: size))
        container.wantsLayer = true
        container.layer?.cornerRadius = NoteLayout.cornerRadius
        container.layer?.masksToBounds = true

        let window = NSWindow(
            contentRect: NSRect(x: -3000, y: 0, width: size.width, height: size.height),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.isOpaque = false
        window.backgroundColor = note.color.background
        window.contentView = container

        let content = NoteContentView(frame: NSRect(origin: .zero, size: size))
        container.addSubview(content)
        content.frame = container.bounds
        content.configure(note: note)
        content.textView.textStorage?.setAttributedString(note.attributedContent)
        content.textView.typingAttributes = NoteTypography.attributes(
            font: NoteTypography.defaultFont(),
            color: note.color.text
        )
        content.updatePlaceholder()
        content.setLocked(note.locked)
        content.setControlsHighlighted(true)

        window.layoutIfNeeded()
        content.layoutSubtreeIfNeeded()
        content.displayIfNeeded()
        if let tooltip {
            content.showTooltip(tooltip, from: content.header)
            content.layoutSubtreeIfNeeded()
        }

        guard let rep = container.bitmapImageRepForCachingDisplay(in: container.bounds) else {
            fputs("snapshot: could not create bitmap\n", stderr)
            return
        }
        container.cacheDisplay(in: container.bounds, to: rep)
        guard let png = rep.representation(using: .png, properties: [:]) else {
            fputs("snapshot: could not encode png\n", stderr)
            return
        }

        do {
            try png.write(to: URL(fileURLWithPath: path))
            print("snapshot: wrote \(path) (\(rep.pixelsWide)x\(rep.pixelsHigh))")
        } catch {
            fputs("snapshot: \(error)\n", stderr)
        }
    }

    private static func renderPopover(path: String, kind: String) {
        let sample = NoteTextView(frame: NSRect(x: 0, y: 0, width: 240, height: 80))
        sample.string = "示例文字 Sample"
        sample.themeTextColor = NoteColor.yellow.text
        let controller: NSViewController
        if kind == "format" {
            controller = FormatPopoverViewController(textView: sample, themeColor: NoteColor.yellow.text)
        } else {
            let palette = ColorPaletteViewController()
            palette.selectedColor = .pink
            controller = palette
        }

        let view = controller.view
        let size = controller.preferredContentSize == .zero ? NSSize(width: 260, height: 200) : controller.preferredContentSize
        view.frame = NSRect(origin: .zero, size: size)
        view.wantsLayer = true
        view.layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
        view.layer?.cornerRadius = 10
        view.layer?.masksToBounds = true

        let window = NSWindow(
            contentRect: NSRect(x: -3000, y: 0, width: size.width, height: size.height),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.contentView = view
        window.layoutIfNeeded()
        view.layoutSubtreeIfNeeded()
        view.displayIfNeeded()

        guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: rep)
        guard let png = rep.representation(using: .png, properties: [:]) else { return }
        try? png.write(to: URL(fileURLWithPath: path))
        print("snapshot: wrote \(path) (\(rep.pixelsWide)x\(rep.pixelsHigh))")
    }
}
