import Foundation
import PrompterCore

final class LanguageDetectionTests {
    func testBundledSamplesDetectTheirOwnLanguage() {
        for language in ScriptLanguage.allCases {
            expectEqual(ScriptLanguage.detect(in: language.sample), language, language.rawValue)
        }
    }

    func testShortAndMixedScriptsFollowTheDominantLanguage() {
        let cases: [(String, ScriptLanguage)] = [
            ("Hello, I'm 김민수 from Seoul. Today we talk about practice.", .english),
            ("오늘은 Swift와 SwiftUI로 macOS 앱을 만드는 방법을 알려드릴게요.", .korean),
            ("今日はiPhone 16 Proを紹介します。", .japanese),
            ("東京駅の案内", .japanese),
            ("今天我们用 iPhone 拍一段视频。", .chinese),
            ("大家好，歡迎來到我的頻道。", .chineseTraditional),
            ("你好", .chinese),
            ("我們用 Clone 幫你帶著 agents 往前走。", .chineseTraditional),
            ("我们用 Clone 帮你带着 agents 往前走。", .chinese),
            ("我们一起玩ポケモン游戏，然后去公园散步，最后回家吃饭。", .chinese),
            ("안녕", .korean),
            ("ありがとう", .japanese),
            ("Thanks!", .english),
            ("Ça va très bien, merci.", .english)
        ]
        for (text, language) in cases {
            expectEqual(ScriptLanguage.detect(in: text), language, text)
        }
    }

    func testScriptsWithoutLettersKeepTheCurrentChoice() {
        for text in ["", "   \n", "2026. 12. 10.", "… !?", "🎬🎤"] {
            expectEqual(ScriptLanguage.detect(in: text), nil, text)
        }
    }
}
