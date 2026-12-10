import Foundation

public enum SpeechFailure: Equatable {
    case dictationDisabled
    case microphoneDenied

    public static func requiringUserAction(_ error: Error) -> SpeechFailure? {
        var current: NSError? = error as NSError
        // Speech may wrap the local recognizer error in an assistant-service error.
        for _ in 0..<8 {
            guard let failure = current else { break }
            if failure.domain == "kLSRErrorDomain", failure.code == 201 {
                return .dictationDisabled
            }
            current = failure.userInfo[NSUnderlyingErrorKey] as? NSError
        }
        return nil
    }

    public var message: String {
        switch self {
        case .dictationDisabled: return "macOS Dictation is off"
        case .microphoneDenied: return "Microphone access is off"
        }
    }

    public var actionTitle: String {
        switch self {
        case .dictationDisabled: return "Open Dictation Settings"
        case .microphoneDenied: return "Open Microphone Settings"
        }
    }

    public var settingsURL: URL {
        switch self {
        case .dictationDisabled: return URL(string: "x-apple.systempreferences:com.apple.Keyboard-Settings.extension")!
        case .microphoneDenied: return URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone")!
        }
    }
}
