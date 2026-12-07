import Foundation

enum AppLanguage: String, CaseIterable {
    case chinese = "zh-Hans"
    case english = "en"

    /// Language names are shown in their own language, as macOS does.
    var displayName: String {
        switch self {
        case .chinese: return "中文"
        case .english: return "English"
        }
    }

    var locale: Locale {
        Locale(identifier: self == .chinese ? "zh_CN" : "en_US")
    }
}

enum AppLanguageManager {
    static let didChangeNotification = Notification.Name("TopStickiesLanguageDidChange")
    private static let defaultsKey = "app.language"

    static var current: AppLanguage {
        get {
            if let override = ProcessInfo.processInfo.environment["TOPSTICKIES_LANGUAGE"],
               let language = AppLanguage(rawValue: override) {
                return language
            }
            if let raw = UserDefaults.standard.string(forKey: defaultsKey),
               let language = AppLanguage(rawValue: raw) {
                return language
            }
            let preferred = Locale.preferredLanguages.first ?? "zh-Hans"
            return preferred.lowercased().hasPrefix("zh") ? .chinese : .english
        }
        set {
            guard newValue != current else { return }
            UserDefaults.standard.set(newValue.rawValue, forKey: defaultsKey)
            let notify = { NotificationCenter.default.post(name: didChangeNotification, object: nil) }
            if Thread.isMainThread {
                notify()
            } else {
                DispatchQueue.main.async(execute: notify)
            }
        }
    }

    static var locale: Locale { current.locale }
    static var isEnglish: Bool { current == .english }
}

/// Tiny runtime localization helper. The app only has two languages, so both
/// strings live next to the code they belong to and switching is instantaneous.
func L(_ chinese: String, _ english: String) -> String {
    AppLanguageManager.current == .chinese ? chinese : english
}
