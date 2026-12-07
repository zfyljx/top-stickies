import AppKit
import Carbon.HIToolbox

/// A persisted global hot key. `modifiers` uses Carbon modifier bits, which map
/// one-to-one to RegisterEventHotKey.
struct HotKey: Codable, Equatable {
    var keyCode: UInt32
    var modifiers: UInt32
    var keyLabel: String

    var displayString: String {
        Self.displayModifiers(modifiers) + (keyLabel.isEmpty ? "?" : keyLabel)
    }

    var hasActivationModifier: Bool {
        let mask = UInt32(controlKey | optionKey | cmdKey)
        return (modifiers & mask) != 0
    }

    func conflicts(with other: HotKey) -> Bool {
        keyCode == other.keyCode && modifiers == other.modifiers
    }

    static func displayModifiers(_ modifiers: UInt32) -> String {
        var result = ""
        if modifiers & UInt32(controlKey) != 0 { result += "⌃" }
        if modifiers & UInt32(optionKey) != 0 { result += "⌥" }
        if modifiers & UInt32(shiftKey) != 0 { result += "⇧" }
        if modifiers & UInt32(cmdKey) != 0 { result += "⌘" }
        return result
    }

    static func carbonModifiers(from flags: NSEvent.ModifierFlags) -> UInt32 {
        var modifiers: UInt32 = 0
        if flags.contains(.control) { modifiers |= UInt32(controlKey) }
        if flags.contains(.option) { modifiers |= UInt32(optionKey) }
        if flags.contains(.shift) { modifiers |= UInt32(shiftKey) }
        if flags.contains(.command) { modifiers |= UInt32(cmdKey) }
        return modifiers
    }

    static func keyLabel(for event: NSEvent) -> String {
        switch Int(event.keyCode) {
        case kVK_Space: return "Space"
        case kVK_Return, kVK_ANSI_KeypadEnter: return "↩"
        case kVK_Tab: return "⇥"
        case kVK_Delete: return "⌫"
        case kVK_ForwardDelete: return "⌦"
        case kVK_Escape: return "Esc"
        case kVK_LeftArrow: return "←"
        case kVK_RightArrow: return "→"
        case kVK_UpArrow: return "↑"
        case kVK_DownArrow: return "↓"
        case kVK_Home: return "↖"
        case kVK_End: return "↘"
        case kVK_PageUp: return "⇞"
        case kVK_PageDown: return "⇟"
        case kVK_F1: return "F1"
        case kVK_F2: return "F2"
        case kVK_F3: return "F3"
        case kVK_F4: return "F4"
        case kVK_F5: return "F5"
        case kVK_F6: return "F6"
        case kVK_F7: return "F7"
        case kVK_F8: return "F8"
        case kVK_F9: return "F9"
        case kVK_F10: return "F10"
        case kVK_F11: return "F11"
        case kVK_F12: return "F12"
        default:
            let characters = event.charactersIgnoringModifiers ?? ""
            let trimmed = characters.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { return "Key\(event.keyCode)" }
            return characters.uppercased()
        }
    }

    static let defaultNewNote = HotKey(
        keyCode: UInt32(kVK_ANSI_N),
        modifiers: UInt32(controlKey | optionKey),
        keyLabel: "N"
    )

    static let defaultToggleAll = HotKey(
        keyCode: UInt32(kVK_ANSI_H),
        modifiers: UInt32(controlKey | optionKey),
        keyLabel: "H"
    )

    static let defaultSearch = HotKey(
        keyCode: UInt32(kVK_ANSI_S),
        modifiers: UInt32(controlKey | optionKey),
        keyLabel: "S"
    )
}
