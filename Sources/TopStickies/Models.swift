import AppKit

// MARK: - Layout

enum NoteLayout {
    static let headerHeight: CGFloat = 32
    static let footerHeight: CGFloat = 24
    static let cornerRadius: CGFloat = 10
    static let minWidth: CGFloat = 200
    static let minHeight: CGFloat = 150
    /// Drawing notes need enough room for the brush / color / history toolbar.
    static let drawingMinWidth: CGFloat = 260
    static let defaultSize = CGSize(width: 300, height: 280)
    static let collapsedHeight: CGFloat = headerHeight + 2
}

// MARK: - Note color

enum NoteColor: String, Codable, CaseIterable {
    case yellow
    case orange
    case pink
    case purple
    case blue
    case green
    case graphite

    var displayName: String {
        switch self {
        case .yellow: return L("鹅黄", "Butter")
        case .orange: return L("杏橙", "Apricot")
        case .pink: return L("樱粉", "Blossom")
        case .purple: return L("丁香", "Lilac")
        case .blue: return L("雾蓝", "Mist Blue")
        case .green: return L("薄荷", "Mint")
        case .graphite: return L("石墨", "Graphite")
        }
    }

    var background: NSColor {
        switch self {
        case .yellow: return NSColor(srgbRed: 1.000, green: 0.956, blue: 0.706, alpha: 1)
        case .orange: return NSColor(srgbRed: 1.000, green: 0.878, blue: 0.737, alpha: 1)
        case .pink: return NSColor(srgbRed: 1.000, green: 0.816, blue: 0.859, alpha: 1)
        case .purple: return NSColor(srgbRed: 0.906, green: 0.855, blue: 0.965, alpha: 1)
        case .blue: return NSColor(srgbRed: 0.812, green: 0.914, blue: 0.980, alpha: 1)
        case .green: return NSColor(srgbRed: 0.847, green: 0.945, blue: 0.804, alpha: 1)
        case .graphite: return NSColor(srgbRed: 0.898, green: 0.898, blue: 0.914, alpha: 1)
        }
    }

    var header: NSColor {
        background.darker(by: 0.09)
    }

    var text: NSColor {
        switch self {
        case .yellow, .orange, .pink:
            return NSColor(srgbRed: 0.235, green: 0.188, blue: 0.118, alpha: 1)
        case .purple, .blue, .green, .graphite:
            return NSColor(srgbRed: 0.157, green: 0.173, blue: 0.204, alpha: 1)
        }
    }

    /// A bright, saturated version of the note color, useful for small accents.
    var accent: NSColor {
        background.saturated(by: 0.55).darker(by: 0.18)
    }
}

// MARK: - Window mode

enum FloatMode: String, Codable, CaseIterable {
    /// Behaves like a normal window: one Space, can go behind other apps.
    case normal
    /// Floats above other windows on the current Space.
    case onTop
    /// Floats above everything, including other apps' full-screen Spaces.
    case fullscreen

    var title: String {
        switch self {
        case .normal: return L("普通窗口", "Normal")
        case .onTop: return L("置顶", "Always on Top")
        case .fullscreen: return L("浮于全屏", "Above Full Screen")
        }
    }

    var detail: String {
        switch self {
        case .normal: return L("像普通窗口一样，只留在当前桌面", "Stays on the current desktop like a normal window.")
        case .onTop: return L("浮在当前桌面的其他窗口之上", "Floats above other windows on the current desktop.")
        case .fullscreen: return L("在所有桌面、全屏应用之上悬浮", "Appears on all desktops and above full-screen apps.")
        }
    }

    var symbolNames: [String] {
        switch self {
        case .normal: return ["square", "rectangle"]
        case .onTop: return ["pin.fill", "pin"]
        case .fullscreen: return ["pip.fill", "rectangle.inset.filled", "pin.fill"]
        }
    }

    func makeSymbolImage(pointSize: CGFloat = 12, weight: NSFont.Weight = .medium) -> NSImage? {
        let config = NSImage.SymbolConfiguration(pointSize: pointSize, weight: weight)
        for name in symbolNames {
            if let image = NSImage(systemSymbolName: name, accessibilityDescription: title) {
                return image.withSymbolConfiguration(config)
            }
        }
        return nil
    }
}

// MARK: - Note kinds & auxiliary data

enum NoteKind: String, Codable, CaseIterable {
    case text
    case todo
    case drawing

    var displayName: String {
        switch self {
        case .text: return L("便签", "Note")
        case .todo: return L("待办", "To-do")
        case .drawing: return L("画板", "Drawing")
        }
    }

    var symbolName: String {
        switch self {
        case .text: return "note.text"
        case .todo: return "checklist"
        case .drawing: return "scribble"
        }
    }
}

struct TodoItem: Codable, Identifiable, Equatable {
    var id: UUID
    var text: String
    var isDone: Bool
}

/// Ink colors offered by the drawing canvas. `.theme` follows the note's text
/// color, which keeps old drawings (and notes whose color changes) coherent.
enum DrawingInkColor: String, Codable, CaseIterable {
    case theme
    case graphite
    case coral
    case marigold
    case leaf
    case ocean
    case violet

    var displayName: String {
        switch self {
        case .theme: return L("跟随便签", "Match Note")
        case .graphite: return L("石墨黑", "Graphite")
        case .coral: return L("珊瑚红", "Coral")
        case .marigold: return L("金盏黄", "Marigold")
        case .leaf: return L("叶绿", "Leaf")
        case .ocean: return L("海蓝", "Ocean")
        case .violet: return L("紫罗兰", "Violet")
        }
    }

    /// `nil` means "use the note's text color".
    var fixedColor: NSColor? {
        switch self {
        case .theme:
            return nil
        case .graphite:
            return NSColor(srgbRed: 0.20, green: 0.20, blue: 0.22, alpha: 1)
        case .coral:
            return NSColor(srgbRed: 0.80, green: 0.20, blue: 0.24, alpha: 1)
        case .marigold:
            return NSColor(srgbRed: 0.78, green: 0.47, blue: 0.04, alpha: 1)
        case .leaf:
            return NSColor(srgbRed: 0.16, green: 0.53, blue: 0.29, alpha: 1)
        case .ocean:
            return NSColor(srgbRed: 0.11, green: 0.40, blue: 0.74, alpha: 1)
        case .violet:
            return NSColor(srgbRed: 0.45, green: 0.27, blue: 0.70, alpha: 1)
        }
    }

    func color(theme: NSColor) -> NSColor {
        fixedColor ?? theme
    }
}

struct DrawingStroke: Codable, Equatable {
    /// Points normalized to the canvas bounds (0...1).
    var points: [CGPoint]
    var width: CGFloat
    /// `nil` for strokes drawn before colors existed: they follow the note color.
    var colorRaw: String? = nil
    /// Eraser strokes paint with the note background and can be undone like any other stroke.
    var isEraser: Bool? = nil

    var ink: DrawingInkColor? {
        colorRaw.flatMap(DrawingInkColor.init(rawValue:))
    }

    var erases: Bool { isEraser ?? false }
}

// MARK: - Note model

struct Note: Codable, Identifiable {
    var id: UUID
    var frame: CGRect
    var colorRaw: String
    var floatModeRaw: String
    var opacity: Double
    var isCollapsed: Bool
    var isLocked: Bool?
    var kindRaw: String?
    var todos: [TodoItem]?
    var drawingData: Data?
    var createdAt: Date
    var modifiedAt: Date
    var rtfData: Data
    var closedAt: Date?

    var color: NoteColor {
        get { NoteColor(rawValue: colorRaw) ?? .yellow }
        set { colorRaw = newValue.rawValue }
    }

    var floatMode: FloatMode {
        get { FloatMode(rawValue: floatModeRaw) ?? .fullscreen }
        set { floatModeRaw = newValue.rawValue }
    }

    var locked: Bool {
        get { isLocked ?? false }
        set { isLocked = newValue }
    }

    var kind: NoteKind {
        get { NoteKind(rawValue: kindRaw ?? "") ?? .text }
        set { kindRaw = newValue.rawValue }
    }

    var todoItems: [TodoItem] {
        get { todos ?? [] }
        set { todos = newValue }
    }

    var completedTodoCount: Int {
        todoItems.filter(\.isDone).count
    }

    var drawingStrokeCount: Int {
        strokes.count
    }

    var strokes: [DrawingStroke] {
        get {
            guard let drawingData else { return [] }
            return (try? JSONDecoder().decode([DrawingStroke].self, from: drawingData)) ?? []
        }
        set {
            drawingData = newValue.isEmpty ? nil : try? JSONEncoder().encode(newValue)
        }
    }

    var searchableText: String {
        var parts: [String] = []
        let text = plainText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !text.isEmpty {
            parts.append(text)
        }
        let todoText = todoItems
            .map { ($0.isDone ? "✓ " : "") + $0.text }
            .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
            .joined(separator: "\n")
        if !todoText.isEmpty {
            parts.append(todoText)
        }
        if !strokes.isEmpty || kind == .drawing {
            parts.append(L("画板", "Drawing"))
        }
        return parts.joined(separator: "\n")
    }

    var attributedContent: NSAttributedString {
        guard !rtfData.isEmpty,
              let attributed = NSAttributedString(rtf: rtfData, documentAttributes: nil) else {
            return NSAttributedString(string: "")
        }
        return attributed
    }

    var plainText: String {
        attributedContent.string
    }

    var displayTitle: String {
        let trimmed = plainText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            let firstLine = trimmed
                .components(separatedBy: .newlines)
                .first(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty })?
                .trimmingCharacters(in: .whitespaces) ?? ""
            if !firstLine.isEmpty {
                return firstLine.truncatedForTitle()
            }
        }

        let firstTodo = todoItems
            .map { $0.text.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first(where: { !$0.isEmpty })
        if let firstTodo {
            return firstTodo.truncatedForTitle()
        }

        if !strokes.isEmpty {
            return L("画板", "Drawing")
        }

        switch kind {
        case .text: return L("空便签", "Untitled")
        case .todo: return L("待办", "To-do")
        case .drawing: return L("画板", "Drawing")
        }
    }

    static func makeNew(
        frame: CGRect,
        color: NoteColor,
        floatMode: FloatMode,
        opacity: Double,
        kind: NoteKind = .text
    ) -> Note {
        Note(
            id: UUID(),
            frame: frame,
            colorRaw: color.rawValue,
            floatModeRaw: floatMode.rawValue,
            opacity: opacity,
            isCollapsed: false,
            isLocked: false,
            kindRaw: kind.rawValue,
            todos: kind == .todo ? [TodoItem(id: UUID(), text: "", isDone: false)] : nil,
            drawingData: nil,
            createdAt: Date(),
            modifiedAt: Date(),
            rtfData: Data(),
            closedAt: nil
        )
    }
}

private extension String {
    func truncatedForTitle(limit: Int = 26) -> String {
        count > limit ? String(prefix(limit)) + "…" : self
    }
}

// MARK: - Colors & fonts

extension NSColor {
    func darker(by amount: CGFloat) -> NSColor {
        guard let c = usingColorSpace(.sRGB) else { return self }
        let f = max(0, 1 - amount)
        return NSColor(
            srgbRed: c.redComponent * f,
            green: c.greenComponent * f,
            blue: c.blueComponent * f,
            alpha: c.alphaComponent
        )
    }

    func saturated(by amount: CGFloat) -> NSColor {
        guard let c = usingColorSpace(.sRGB) else { return self }
        let gray = 0.299 * c.redComponent + 0.587 * c.greenComponent + 0.114 * c.blueComponent
        let f = 1 + max(-1, amount)
        func blend(_ v: CGFloat) -> CGFloat { min(1, max(0, gray + (v - gray) * f)) }
        return NSColor(srgbRed: blend(c.redComponent), green: blend(c.greenComponent), blue: blend(c.blueComponent), alpha: c.alphaComponent)
    }
}

enum AppFontChoice: String, CaseIterable {
    case system
    case noteworthy
    case markerFelt
    case pingfang
    case yuanti
    case menlo

    var displayName: String {
        switch self {
        case .system: return L("系统字体", "System Font")
        case .noteworthy: return L("手写体 Noteworthy", "Noteworthy")
        case .markerFelt: return L("马克笔 Marker Felt", "Marker Felt")
        case .pingfang: return L("苹方 PingFang SC", "PingFang SC")
        case .yuanti: return L("圆体 Yuanti SC", "Yuanti SC")
        case .menlo: return L("等宽 Menlo", "Menlo")
        }
    }

    var postScriptName: String? {
        switch self {
        case .system: return nil
        case .noteworthy: return "Noteworthy"
        case .markerFelt: return "Marker Felt"
        case .pingfang: return "PingFang SC"
        case .yuanti: return "Yuanti SC"
        case .menlo: return "Menlo"
        }
    }
}

enum NoteTypography {
    static func paragraphStyle(alignment: NSTextAlignment = .left) -> NSParagraphStyle {
        let style = NSMutableParagraphStyle()
        style.alignment = alignment
        style.lineSpacing = 2
        style.paragraphSpacing = 5
        style.lineHeightMultiple = 1.04
        return style
    }

    static func font(for choice: AppFontChoice, size: CGFloat) -> NSFont {
        if let name = choice.postScriptName, let font = NSFont(name: name, size: size) {
            return font
        }
        return NSFont.systemFont(ofSize: size)
    }

    static func defaultFont() -> NSFont {
        font(for: Preferences.fontChoice, size: Preferences.fontSize)
    }

    static func attributes(font: NSFont, color: NSColor) -> [NSAttributedString.Key: Any] {
        [
            .font: font,
            .foregroundColor: color,
            .paragraphStyle: paragraphStyle()
        ]
    }
}
