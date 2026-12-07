import AppKit

enum WelcomeNote {
    static func make() -> Note {
        let color = NoteColor.yellow
        var frame = WindowGeometry.newNoteFrame(existingCount: 0)
        frame.size = CGSize(width: 320, height: AppLanguageManager.isEnglish ? 440 : 376)

        var note = Note.makeNew(
            frame: frame,
            color: color,
            floatMode: .fullscreen,
            opacity: 1
        )

        let titleFont = NSFont.systemFont(ofSize: 17, weight: .semibold)
        let bodyFont = NSFont.systemFont(ofSize: 12.5)
        let hintFont = NSFont.systemFont(ofSize: 12, weight: .medium)
        let textColor = color.text

        let bodyStyle = NSMutableParagraphStyle()
        bodyStyle.lineSpacing = 3
        bodyStyle.paragraphSpacing = 5

        let hintStyle = NSMutableParagraphStyle()
        hintStyle.lineSpacing = 3
        hintStyle.paragraphSpacing = 2

        let content = NSMutableAttributedString()

        content.append(NSAttributedString(
            string: L("👋 欢迎使用 TopStickies\n", "👋 Welcome to TopStickies\n"),
            attributes: [
                .font: titleFont,
                .foregroundColor: textColor,
                .paragraphStyle: bodyStyle
            ]
        ))

        content.append(NSAttributedString(
            string: L("可以悬浮在全屏应用之上的桌面便签。\n\n", "A desktop sticky-note app that floats above full-screen apps.\n\n"),
            attributes: [
                .font: bodyFont,
                .foregroundColor: textColor.withAlphaComponent(0.85),
                .paragraphStyle: bodyStyle
            ]
        ))

        let tips = L("""
        • 拖动顶部空白处移动便签
        • 拖动右下角改变大小
        • 双击顶部折叠 / 展开
        • 顶部按钮可切换颜色、层级和文字格式
        • 顶部 ⋯ 菜单可以锁定便签
        • 同一张便签可切换文字 / 待办 / 画板
        • 所有内容都会自动保存

        """, """
        • Drag the empty header to move the note
        • Drag the bottom-right corner to resize
        • Double-click the header to collapse / expand
        • Header buttons switch color, level, and text formatting
        • The ⋯ menu can lock the note
        • One note, three modes: text / to-do / drawing
        • Everything is saved automatically

        """)
        content.append(NSAttributedString(
            string: tips,
            attributes: [
                .font: bodyFont,
                .foregroundColor: textColor,
                .paragraphStyle: bodyStyle
            ]
        ))

        let shortcuts = L("⌃⌥N  新建便签\n⌃⌥H  显示 / 隐藏全部便签\n⌃⌥S  搜索便签（可在设置中修改）", "⌃⌥N  New note\n⌃⌥H  Show / hide all notes\n⌃⌥S  Search notes (editable in Settings)")
        content.append(NSAttributedString(
            string: shortcuts,
            attributes: [
                .font: hintFont,
                .foregroundColor: textColor.withAlphaComponent(0.7),
                .paragraphStyle: hintStyle
            ]
        ))

        note.rtfData = content.rtf(
            from: NSRange(location: 0, length: content.length),
            documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf]
        ) ?? Data()

        return note
    }
}
