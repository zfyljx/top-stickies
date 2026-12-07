import AppKit

/// Thin, typed wrapper around UserDefaults.
enum Preferences {
    private enum Key {
        static let defaultColor = "note.defaultColor"
        static let defaultFloatMode = "note.defaultFloatMode"
        static let defaultOpacity = "note.defaultOpacity"
        static let fontChoice = "note.fontChoice"
        static let fontSize = "note.fontSize"
        static let lastUsedColor = "note.lastUsedColor"
        static let hasLaunchedBefore = "app.hasLaunchedBefore"
        static let newNoteHotKey = "hotkey.newNote"
        static let toggleAllHotKey = "hotkey.toggleAll"
        static let searchHotKey = "hotkey.search"
    }

    static func registerDefaults() {
        UserDefaults.standard.register(defaults: [
            Key.defaultColor: NoteColor.yellow.rawValue,
            Key.defaultFloatMode: FloatMode.fullscreen.rawValue,
            Key.defaultOpacity: 1.0,
            Key.fontChoice: AppFontChoice.system.rawValue,
            Key.fontSize: 14.0,
            Key.lastUsedColor: "",
            Key.hasLaunchedBefore: false
        ])
    }

    static var defaultColor: NoteColor {
        get { NoteColor(rawValue: UserDefaults.standard.string(forKey: Key.defaultColor) ?? "") ?? .yellow }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: Key.defaultColor) }
    }

    /// The color to use for the next new note (falls back to the configured default).
    static var colorForNewNote: NoteColor {
        guard let raw = UserDefaults.standard.string(forKey: Key.lastUsedColor), !raw.isEmpty,
              let color = NoteColor(rawValue: raw) else {
            return defaultColor
        }
        return color
    }

    static func rememberColor(_ color: NoteColor) {
        UserDefaults.standard.set(color.rawValue, forKey: Key.lastUsedColor)
    }

    static func clearRememberedColor() {
        UserDefaults.standard.set("", forKey: Key.lastUsedColor)
    }

    static var defaultFloatMode: FloatMode {
        get { FloatMode(rawValue: UserDefaults.standard.string(forKey: Key.defaultFloatMode) ?? "") ?? .fullscreen }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: Key.defaultFloatMode) }
    }

    static var defaultOpacity: Double {
        get {
            let value = UserDefaults.standard.double(forKey: Key.defaultOpacity)
            return value > 0 ? value : 1.0
        }
        set { UserDefaults.standard.set(newValue, forKey: Key.defaultOpacity) }
    }

    static var fontChoice: AppFontChoice {
        get { AppFontChoice(rawValue: UserDefaults.standard.string(forKey: Key.fontChoice) ?? "") ?? .noteworthy }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: Key.fontChoice) }
    }

    static var fontSize: CGFloat {
        get {
            let value = UserDefaults.standard.double(forKey: Key.fontSize)
            return value > 0 ? CGFloat(value) : 14
        }
        set { UserDefaults.standard.set(Double(newValue), forKey: Key.fontSize) }
    }

    static var hasLaunchedBefore: Bool {
        get { UserDefaults.standard.bool(forKey: Key.hasLaunchedBefore) }
        set { UserDefaults.standard.set(newValue, forKey: Key.hasLaunchedBefore) }
    }

    static var newNoteHotKey: HotKey {
        get { storedHotKey(forKey: Key.newNoteHotKey, fallback: .defaultNewNote) }
        set { storeHotKey(newValue, forKey: Key.newNoteHotKey) }
    }

    static var toggleAllHotKey: HotKey {
        get { storedHotKey(forKey: Key.toggleAllHotKey, fallback: .defaultToggleAll) }
        set { storeHotKey(newValue, forKey: Key.toggleAllHotKey) }
    }

    static var searchHotKey: HotKey {
        get { storedHotKey(forKey: Key.searchHotKey, fallback: .defaultSearch) }
        set { storeHotKey(newValue, forKey: Key.searchHotKey) }
    }

    private static func storedHotKey(forKey key: String, fallback: HotKey) -> HotKey {
        guard let data = UserDefaults.standard.data(forKey: key),
              let hotKey = try? JSONDecoder().decode(HotKey.self, from: data),
              hotKey.hasActivationModifier else {
            return fallback
        }
        return hotKey
    }

    private static func storeHotKey(_ hotKey: HotKey, forKey key: String) {
        guard let data = try? JSONEncoder().encode(hotKey) else { return }
        UserDefaults.standard.set(data, forKey: key)
    }
}
