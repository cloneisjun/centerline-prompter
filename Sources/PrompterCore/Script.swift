import Foundation

public enum ScriptLanguage: String, CaseIterable, Codable, Identifiable {
    case english = "en-US", korean = "ko-KR", japanese = "ja-JP", chinese = "zh-CN", chineseTraditional = "zh-TW"
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .korean: return "Korean"
        case .japanese: return "Japanese"
        case .english: return "English"
        case .chinese: return "Chinese (Simplified)"
        case .chineseTraditional: return "Chinese (Traditional)"
        }
    }
    /// A character from the language's own writing system, used as its badge.
    public var glyph: String {
        switch self {
        case .english: return "A"
        case .korean: return "가"
        case .japanese: return "あ"
        case .chinese, .chineseTraditional: return "中"
        }
    }
    public var nativeName: String {
        switch self {
        case .english: return "English"
        case .korean: return "한국어"
        case .japanese: return "日本語"
        case .chinese: return "简体中文"
        case .chineseTraditional: return "繁體中文"
        }
    }
    public var isChinese: Bool { self == .chinese || self == .chineseTraditional }
    public var readingStyle: ChineseReadingStyle { self == .chineseTraditional ? .zhuyin : .pinyin }
    /// Both writing systems use the same Mandarin recognition model.
    public var speechLocaleIdentifier: String { isChinese ? "zh-CN" : rawValue }

    public var sample: String {
        guard let url = PrompterResources.url(named: rawValue, extension: "txt", folder: "Samples"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return "" }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    public static func restoring(_ identifier: String?) -> ScriptLanguage {
        return identifier.flatMap(Self.init(rawValue:)) ?? .english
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
    public let reading: String?
    public let readingSyllables: [String]?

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

    public init(_ text: String, visualWidth: Int = 78, language: ScriptLanguage? = nil,
                preserveChineseCharacters: Bool? = nil, chineseReadingStyle: ChineseReadingStyle? = nil) {
        let preserveChineseCharacters = preserveChineseCharacters ?? (language == .chineseTraditional)
        let chineseReadingStyle = chineseReadingStyle ?? language?.readingStyle ?? .pinyin
        var parts: [String] = []
        var buffer = ""
        let source = language?.isChinese == true && !preserveChineseCharacters ? ChineseReading.simplified(text) : text
        let chars = Array(source)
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

        var chunks: [(text: String, reading: String?, syllables: [String]?)] = []
        for part in parts {
            var remaining = part.trimmingCharacters(in: .whitespacesAndNewlines)
            // Resolve polyphonic characters before wrapping so a narrow overlay
            // does not change the reading of a word split across two cues.
            let readings = language?.isChinese == true ? ChineseReading.syllables(for: remaining, style: chineseReadingStyle) : nil
            var sourceOffset = 0
            while !remaining.isEmpty {
                let count = TextBreaks.balancedPrefix(in: remaining, visualWidth: visualWidth)
                let cut = remaining.index(remaining.startIndex, offsetBy: max(1, count))
                let chunk = String(remaining[..<cut]).trimmingCharacters(in: .whitespaces)
                if !ScriptNormalization.characters(chunk).isEmpty {
                    let reading: String?
                    if let readings {
                        reading = ChineseReading.format(Array(readings.dropFirst(sourceOffset).prefix(chunk.count)), source: chunk)
                    } else {
                        reading = language?.isChinese == true ? ChineseReading.reading(for: chunk, style: chineseReadingStyle) : nil
                    }
                    chunks.append((chunk, reading, readings.map { Array($0.dropFirst(sourceOffset).prefix(chunk.count)) }))
                }
                let consumed = remaining.distance(from: remaining.startIndex, to: cut)
                let tail = String(remaining[cut...])
                remaining = tail.trimmingCharacters(in: .whitespaces)
                sourceOffset += consumed + tail.prefix(while: { $0.isWhitespace }).count
            }
        }
        var stream: [Character] = []
        var result: [ScriptCue] = []
        for chunk in chunks {
            let start = stream.count
            stream += ScriptNormalization.characters(chunk.text)
            result.append(ScriptCue(id: result.count, text: chunk.text, start: start, end: stream.count, reading: chunk.reading, readingSyllables: chunk.syllables))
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
