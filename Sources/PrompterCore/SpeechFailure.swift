import Foundation

public enum SpeechFailure: Equatable {
    case dictationDisabled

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
        "macOS 받아쓰기가 꺼져 있습니다. 시스템 설정 → 키보드 → 받아쓰기를 켠 뒤 다시 시작하세요."
    }

    public var settingsURL: URL {
        URL(string: "x-apple.systempreferences:com.apple.Keyboard-Settings.extension")!
    }
}
