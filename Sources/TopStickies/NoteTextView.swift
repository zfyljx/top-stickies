import AppKit

/// Rich-text view used inside every sticky note.
final class NoteTextView: NSTextView {
    var themeTextColor: NSColor = .black {
        didSet { insertionPointColor = themeTextColor }
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override var acceptsFirstResponder: Bool {
        true
    }

    // MARK: - Editing helpers

    private var effectiveAttributes: [NSAttributedString.Key: Any] {
        let range = selectedRange()
        if range.length > 0, let storage = textStorage, range.location < storage.length {
            return storage.attributes(at: range.location, effectiveRange: nil)
        }
        return typingAttributes
    }

    struct FormatState {
        var isBold = false
        var isItalic = false
        var isUnderlined = false
        var isStruckThrough = false
        var fontSize: CGFloat = 14
        var alignment: NSTextAlignment = .left
        var textColor: NSColor?
    }

    var formatState: FormatState {
        makeFormatState(from: effectiveAttributes)
    }

    /// State for a specific range without touching the current selection.
    func formatState(in range: NSRange) -> FormatState {
        let attributes: [NSAttributedString.Key: Any]
        if range.length > 0, let storage = textStorage, range.location < storage.length {
            attributes = storage.attributes(at: range.location, effectiveRange: nil)
        } else {
            attributes = typingAttributes
        }
        return makeFormatState(from: attributes)
    }

    private func makeFormatState(from attributes: [NSAttributedString.Key: Any]) -> FormatState {
        let font = (attributes[.font] as? NSFont) ?? self.font ?? NSFont.systemFont(ofSize: 14)
        let traits = NSFontManager.shared.traits(of: font)
        let underline = (attributes[.underlineStyle] as? Int) ?? 0
        let strike = (attributes[.strikethroughStyle] as? Int) ?? 0
        let paragraph = (attributes[.paragraphStyle] as? NSParagraphStyle)
        let obliqueness = (attributes[.obliqueness] as? NSNumber)?.doubleValue ?? 0

        return FormatState(
            isBold: traits.contains(.boldFontMask),
            isItalic: traits.contains(.italicFontMask) || obliqueness > 0.01,
            isUnderlined: underline != 0,
            isStruckThrough: strike != 0,
            fontSize: font.pointSize,
            alignment: paragraph?.alignment ?? .left,
            textColor: attributes[.foregroundColor] as? NSColor
        )
    }

    // MARK: - Actions (also reachable from the main menu / keyboard shortcuts)

    @objc func toggleBold(_ sender: Any?) {
        toggleFontTrait(.boldFontMask)
    }

    @objc func toggleItalic(_ sender: Any?) {
        toggleItalicTrait()
    }

    @objc func toggleUnderline(_ sender: Any?) {
        toggleAttribute(.underlineStyle, enabledValue: NSUnderlineStyle.single.rawValue)
    }

    @objc func toggleStrikethrough(_ sender: Any?) {
        toggleAttribute(.strikethroughStyle, enabledValue: NSUnderlineStyle.single.rawValue)
    }

    @objc func showFontPanel(_ sender: Any?) {
        NSFontManager.shared.target = self
        NSFontManager.shared.orderFrontFontPanel(sender)
    }

    @objc func increaseFontSize(_ sender: Any?) {
        changeFontSize(by: 1)
    }

    @objc func decreaseFontSize(_ sender: Any?) {
        changeFontSize(by: -1)
    }

    // MARK: - Formatting primitives

    private func toggleFontTrait(_ trait: NSFontTraitMask) {
        guard isEditable else { NSSound.beep(); return }
        let manager = NSFontManager.shared
        let range = selectedRange()

        if range.length > 0, let storage = textStorage, shouldChangeText(in: range, replacementString: nil) {
            storage.beginEditing()
            storage.enumerateAttribute(.font, in: range, options: []) { value, subrange, _ in
                let current = (value as? NSFont) ?? self.font ?? NSFont.systemFont(ofSize: 14)
                let hasTrait = manager.traits(of: current).contains(trait)
                let converted = hasTrait
                    ? manager.convert(current, toNotHaveTrait: trait)
                    : manager.convert(current, toHaveTrait: trait)
                storage.addAttribute(.font, value: converted, range: subrange)
            }
            storage.endEditing()
            didChangeText()
            syncTypingAttributes(to: range)
        } else {
            var attributes = typingAttributes
            let current = (attributes[.font] as? NSFont) ?? font ?? NSFont.systemFont(ofSize: 14)
            let hasTrait = manager.traits(of: current).contains(trait)
            let converted = hasTrait
                ? manager.convert(current, toNotHaveTrait: trait)
                : manager.convert(current, toHaveTrait: trait)
            attributes[.font] = converted
            typingAttributes = attributes
        }
    }

    /// Some fonts (Noteworthy, PingFang SC, …) have no italic face. Fall back to
    /// a synthetic oblique so the button always has a visible effect; RTF keeps
    /// the obliqueness attribute.
    private func toggleItalicTrait() {
        guard isEditable else { NSSound.beep(); return }
        let manager = NSFontManager.shared
        let range = selectedRange()
        let syntheticObliqueness = 0.2

        if range.length > 0, let storage = textStorage, shouldChangeText(in: range, replacementString: nil) {
            storage.beginEditing()
            storage.enumerateAttribute(.font, in: range, options: []) { value, subrange, _ in
                let current = (value as? NSFont) ?? self.font ?? NSFont.systemFont(ofSize: 14)
                let hasItalicFont = manager.traits(of: current).contains(.italicFontMask)
                let currentOblique = (storage.attribute(.obliqueness, at: subrange.location, effectiveRange: nil) as? NSNumber)?.doubleValue ?? 0
                let isItalic = hasItalicFont || currentOblique > 0.01

                if isItalic {
                    if hasItalicFont {
                        storage.addAttribute(
                            .font,
                            value: manager.convert(current, toNotHaveTrait: .italicFontMask),
                            range: subrange
                        )
                    }
                    storage.removeAttribute(.obliqueness, range: subrange)
                } else {
                    let converted = manager.convert(current, toHaveTrait: .italicFontMask)
                    if manager.traits(of: converted).contains(.italicFontMask) {
                        storage.addAttribute(.font, value: converted, range: subrange)
                        storage.removeAttribute(.obliqueness, range: subrange)
                    } else {
                        storage.addAttribute(.obliqueness, value: syntheticObliqueness, range: subrange)
                    }
                }
            }
            storage.endEditing()
            didChangeText()
            syncTypingAttributes(to: range)
        } else {
            var attributes = typingAttributes
            let current = (attributes[.font] as? NSFont) ?? font ?? NSFont.systemFont(ofSize: 14)
            let hasItalicFont = manager.traits(of: current).contains(.italicFontMask)
            let currentOblique = (attributes[.obliqueness] as? NSNumber)?.doubleValue ?? 0
            let isItalic = hasItalicFont || currentOblique > 0.01

            if isItalic {
                if hasItalicFont {
                    attributes[.font] = manager.convert(current, toNotHaveTrait: .italicFontMask)
                }
                attributes.removeValue(forKey: .obliqueness)
            } else {
                let converted = manager.convert(current, toHaveTrait: .italicFontMask)
                if manager.traits(of: converted).contains(.italicFontMask) {
                    attributes[.font] = converted
                    attributes.removeValue(forKey: .obliqueness)
                } else {
                    attributes[.obliqueness] = syntheticObliqueness
                }
            }
            typingAttributes = attributes
        }
    }

    /// Make continued typing use the formatting of the just-formatted run. Without
    /// this, the caret can keep the old color/weight and the next characters look
    /// unchanged after closing the format popover.
    private func syncTypingAttributes(to range: NSRange) {
        guard let storage = textStorage,
              range.length > 0,
              range.location + range.length <= storage.length else { return }
        typingAttributes = storage.attributes(at: range.location + range.length - 1, effectiveRange: nil)
    }

    private func toggleAttribute(_ key: NSAttributedString.Key, enabledValue: Int) {
        guard isEditable else { NSSound.beep(); return }
        let range = selectedRange()
        if range.length > 0, let storage = textStorage, shouldChangeText(in: range, replacementString: nil) {
            let current = (storage.attribute(key, at: range.location, effectiveRange: nil) as? Int) ?? 0
            storage.addAttribute(key, value: current == 0 ? enabledValue : 0, range: range)
            didChangeText()
            syncTypingAttributes(to: range)
        } else {
            var attributes = typingAttributes
            let current = (attributes[key] as? Int) ?? 0
            attributes[key] = current == 0 ? enabledValue : 0
            typingAttributes = attributes
        }
    }

    private func changeFontSize(by delta: CGFloat) {
        let state = formatState
        let newSize = min(48, max(9, state.fontSize + delta))
        applyFontSize(newSize)
    }

    func applyFontSize(_ size: CGFloat) {
        guard isEditable else { NSSound.beep(); return }
        let manager = NSFontManager.shared
        let range = selectedRange()
        let clamped = min(48, max(9, size))

        if range.length > 0, let storage = textStorage, shouldChangeText(in: range, replacementString: nil) {
            storage.beginEditing()
            storage.enumerateAttribute(.font, in: range, options: []) { value, subrange, _ in
                let current = (value as? NSFont) ?? self.font ?? NSFont.systemFont(ofSize: 14)
                storage.addAttribute(.font, value: manager.convert(current, toSize: clamped), range: subrange)
            }
            storage.endEditing()
            didChangeText()
            syncTypingAttributes(to: range)
        } else {
            var attributes = typingAttributes
            let current = (attributes[.font] as? NSFont) ?? font ?? NSFont.systemFont(ofSize: 14)
            attributes[.font] = manager.convert(current, toSize: clamped)
            typingAttributes = attributes
        }
    }

    func applyTextColor(_ color: NSColor) {
        guard isEditable else { NSSound.beep(); return }
        let range = selectedRange()
        if range.length > 0, let storage = textStorage, shouldChangeText(in: range, replacementString: nil) {
            storage.addAttribute(.foregroundColor, value: color, range: range)
            didChangeText()
            syncTypingAttributes(to: range)
            typingAttributes[.foregroundColor] = color
        } else {
            var attributes = typingAttributes
            attributes[.foregroundColor] = color
            typingAttributes = attributes
        }
    }

    func applyAlignment(_ alignment: NSTextAlignment) {
        guard isEditable else { NSSound.beep(); return }
        let range = selectedRange()
        if range.length > 0, let storage = textStorage, shouldChangeText(in: range, replacementString: nil) {
            storage.beginEditing()
            storage.enumerateAttribute(.paragraphStyle, in: range, options: []) { value, subrange, _ in
                let style = (value as? NSParagraphStyle)?.mutableCopy() as? NSMutableParagraphStyle
                    ?? NSMutableParagraphStyle()
                style.alignment = alignment
                storage.addAttribute(.paragraphStyle, value: style, range: subrange)
            }
            storage.endEditing()
            didChangeText()
            syncTypingAttributes(to: range)
        } else {
            var attributes = typingAttributes
            let style = (attributes[.paragraphStyle] as? NSParagraphStyle)?.mutableCopy() as? NSMutableParagraphStyle
                ?? NSMutableParagraphStyle()
            style.alignment = alignment
            attributes[.paragraphStyle] = style
            typingAttributes = attributes
        }
    }
}
