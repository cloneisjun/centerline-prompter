import Foundation

public enum ScriptLanguage: String, CaseIterable, Codable, Identifiable {
    case korean = "ko-KR", english = "en-US", japanese = "ja-JP", chinese = "zh-CN"
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .korean: return "한국어"
        case .japanese: return "日本語"
        case .english: return "English"
        case .chinese: return "中文 · 简体"
        }
    }
    public var sample: String {
        guard let url = PrompterResources.url(named: rawValue, extension: "txt", folder: "Samples"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return "" }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    public static func restoring(_ identifier: String?) -> ScriptLanguage {
        if identifier == "zh-TW" { return .chinese }
        return identifier.flatMap(Self.init(rawValue:)) ?? .korean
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
    public let pinyin: String?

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

    public init(_ text: String, visualWidth: Int = 78, language: ScriptLanguage? = nil) {
        var parts: [String] = []
        var buffer = ""
        let source = language == .chinese ? ChineseReading.simplified(text) : text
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

        var chunks: [(text: String, pinyin: String?)] = []
        for part in parts {
            var remaining = part.trimmingCharacters(in: .whitespacesAndNewlines)
            // Resolve polyphonic characters before wrapping so a narrow overlay
            // does not change the reading of a word split across two cues.
            let readings = language == .chinese ? ChineseReading.syllables(for: remaining) : nil
            var sourceOffset = 0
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
                if !ScriptNormalization.characters(chunk).isEmpty {
                    let reading: String?
                    if let readings {
                        reading = ChineseReading.format(Array(readings.dropFirst(sourceOffset).prefix(chunk.count)), source: chunk)
                    } else {
                        reading = language == .chinese ? ChineseReading.pinyin(for: chunk) : nil
                    }
                    chunks.append((chunk, reading))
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
            result.append(ScriptCue(id: result.count, text: chunk.text, start: start, end: stream.count, pinyin: chunk.pinyin))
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
