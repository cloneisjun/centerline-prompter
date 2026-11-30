import Foundation

public enum ScriptLanguage: String, CaseIterable, Codable, Identifiable {
    case korean = "ko-KR", japanese = "ja-JP", english = "en-US"
    case chinese = "zh-CN", chineseTraditional = "zh-TW"
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .korean: return "한국어"
        case .japanese: return "日本語"
        case .english: return "English"
        case .chinese: return "中文 · 简体"
        case .chineseTraditional: return "中文 · 繁體"
        }
    }
    public var sample: String {
        switch self {
        case .korean: return "안녕하세요. 오늘은 제 이야기를 자연스럽게 전해 보려고 합니다.\n화면 속 제 모습을 보면서 편안하게 읽어 보세요.\n제가 읽은 부분은 흐려지고, 다음 문장은 자동으로 나타납니다.\n잠깐 쉬어도 괜찮습니다. 준비되면 다시 이어서 말해 주세요."
        case .japanese: return "こんにちは。今日は私の考えをお伝えします。\n画面に映る自分を見ながら、自然な速さで読んでください。\n読み終わると、次の文章が自動的に表示されます。\n少し休んでも大丈夫です。準備ができたら、続きを話してください。"
        case .english: return "Hello, and welcome. Today I want to share a story with you.\nLook at the camera and speak at your own pace.\nAs you read, the next line will appear automatically.\nTake a breath whenever you need to. The words will wait for you."
        case .chinese: return "大家好，今天我想和大家分享我的想法。\n看着画面中的自己，用自然的速度朗读。\n读完以后，下一句话会自动显示。\n中途可以停下来休息，准备好了再继续说。"
        case .chineseTraditional: return "大家好，今天我想和大家分享我的想法。\n看著畫面中的自己，用自然的速度朗讀。\n讀完以後，下一句話會自動顯示。\n中途可以停下來休息，準備好了再繼續說。"
        }
    }
}

public enum ScriptNormalization {
    public static func characters(_ text: String) -> [Character] {
        let simplified = text.applyingTransform(StringTransform("Traditional-Simplified"), reverse: false) ?? text
        let folded = simplified.precomposedStringWithCanonicalMapping
            .folding(options: [.caseInsensitive, .widthInsensitive], locale: Locale(identifier: "en_US_POSIX"))
        return Array(folded.filter { $0.isLetter || $0.isNumber })
    }
}

public struct ScriptCue: Identifiable, Equatable {
    public let id: Int
    public let text: String
    public let start: Int
    public let end: Int

    public func split(at position: Int) -> (read: String, unread: String) {
        let target = max(0, position - start)
        var count = 0
        var boundary = text.startIndex
        for index in text.indices {
            guard count < target else { break }
            count += ScriptNormalization.characters(String(text[index])).count
            boundary = text.index(after: index)
        }
        return (String(text[..<boundary]), String(text[boundary...]))
    }
}

public struct ScriptDocument {
    public let cues: [ScriptCue]
    public let characters: [Character]

    public init(_ text: String, visualWidth: Int = 78) {
        var parts: [String] = []
        var buffer = ""
        let chars = Array(text)
        for (index, char) in chars.enumerated() {
            if char == "\n" {
                if !buffer.trimmingCharacters(in: .whitespaces).isEmpty { parts.append(buffer) }
                buffer = ""
                continue
            }
            buffer.append(char)
            let decimal = char == "." && index > 0 && index + 1 < chars.count && chars[index - 1].isNumber && chars[index + 1].isNumber
            if "。！？!?．.".contains(char) && !decimal {
                parts.append(buffer)
                buffer = ""
            }
        }
        if !buffer.isEmpty { parts.append(buffer) }

        var chunks: [String] = []
        for part in parts {
            var remaining = part.trimmingCharacters(in: .whitespacesAndNewlines)
            while !remaining.isEmpty {
                var width = 0
                var cut = remaining.endIndex
                var lastSpace: String.Index?
                for i in remaining.indices {
                    let ch = remaining[i]
                    width += ch.isASCII ? 1 : 2
                    if ch.isWhitespace { lastSpace = i }
                    if width > max(12, visualWidth) {
                        cut = lastSpace ?? i
                        break
                    }
                }
                if cut == remaining.startIndex { cut = remaining.index(after: cut) }
                let chunk = String(remaining[..<cut]).trimmingCharacters(in: .whitespaces)
                if !ScriptNormalization.characters(chunk).isEmpty { chunks.append(chunk) }
                remaining = String(remaining[cut...]).trimmingCharacters(in: .whitespaces)
            }
        }
        var stream: [Character] = []
        var result: [ScriptCue] = []
        for chunk in chunks {
            let start = stream.count
            stream += ScriptNormalization.characters(chunk)
            result.append(ScriptCue(id: result.count, text: chunk, start: start, end: stream.count))
        }
        cues = result
        characters = stream
    }

    public func cueIndex(at position: Int) -> Int {
        cues.firstIndex(where: { position < $0.end }) ?? max(0, cues.count - 1)
    }
}

private extension Character {
    var isASCII: Bool { unicodeScalars.allSatisfy { $0.isASCII } }
}
