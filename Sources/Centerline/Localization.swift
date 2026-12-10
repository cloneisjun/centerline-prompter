import AppKit
import PrompterCore

// Interface text is keyed by its English wording. Translations live in
// Localization/<language>.lproj and are copied into the app by build-app.sh.

extension ScriptLanguage {
    /// The language's name in the interface language, e.g. 영어 for English in Korean.
    var localizedTitle: String {
        switch self {
        case .english: return String(localized: "English")
        case .korean: return String(localized: "Korean")
        case .japanese: return String(localized: "Japanese")
        case .chinese: return String(localized: "Chinese (Simplified)")
        case .chineseTraditional: return String(localized: "Chinese (Traditional)")
        }
    }

    /// The interface localization written in this language, offered under App Language.
    var interfaceLocalization: String {
        switch self {
        case .english: return "en"
        case .korean: return "ko"
        case .japanese: return "ja"
        case .chinese: return "zh-Hans"
        case .chineseTraditional: return "zh-Hant"
        }
    }
}

extension ChineseReadingStyle {
    var localizedTitle: String {
        switch self {
        case .pinyin: return String(localized: "Pinyin")
        case .zhuyin: return String(localized: "Zhuyin (注音)")
        }
    }
}

extension SpeechFailure {
    var localizedMessage: String {
        switch self {
        case .dictationDisabled: return String(localized: "macOS Dictation is off")
        case .microphoneDenied: return String(localized: "Microphone access is off")
        }
    }

    var localizedActionTitle: String {
        switch self {
        case .dictationDisabled: return String(localized: "Open Dictation Settings")
        case .microphoneDenied: return String(localized: "Open Microphone Settings")
        }
    }
}

/// The interface follows the Mac's language unless one is chosen under App Language.
/// A choice is stored the same way as System Settings › Language & Region › Applications.
enum InterfaceLanguage {
    /// The chosen localization, or nil when following the Mac.
    static var choice: String? {
        guard let domain = Bundle.main.bundleIdentifier else { return nil }
        return (UserDefaults.standard.persistentDomain(forName: domain)?["AppleLanguages"] as? [String])?.first
    }

    /// Stores the choice and reopens Centerline, since the interface language is read at launch.
    static func choose(_ localization: String?) {
        guard localization != choice else { return }
        if let localization { UserDefaults.standard.set([localization], forKey: "AppleLanguages") }
        else { UserDefaults.standard.removeObject(forKey: "AppleLanguages") }
        UserDefaults.standard.synchronize()
        let reopen = Process()
        reopen.executableURL = URL(fileURLWithPath: "/bin/sh")
        reopen.arguments = ["-c", "while /bin/kill -0 \"$1\" 2>/dev/null; do sleep 0.2; done; /usr/bin/open \"$0\"",
                            Bundle.main.bundlePath, String(ProcessInfo.processInfo.processIdentifier)]
        try? reopen.run()
        NSApplication.shared.terminate(nil)
    }
}
