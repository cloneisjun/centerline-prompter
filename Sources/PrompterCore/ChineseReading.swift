import Foundation
import JavaScriptCore

enum PrompterResources {
    static func url(named name: String, extension ext: String, folder: String? = nil) -> URL? {
        let subdirectory = ["PrompterResources", folder].compactMap { $0 }.joined(separator: "/")
        if let url = Bundle.main.url(forResource: name, withExtension: ext, subdirectory: subdirectory) { return url }
        let packageDirectory = ["Resources", folder].compactMap { $0 }.joined(separator: "/")
        return Bundle.module.url(forResource: name, withExtension: ext, subdirectory: packageDirectory)
    }
}

/// Uses a bundled, version-pinned dictionary. No script text leaves the device.
public enum ChineseReading {
    private static let engine = PinyinEngine()

    public static var isAvailable: Bool { engine.isAvailable }

    public static func simplified(_ text: String) -> String {
        text.applyingTransform(StringTransform("Traditional-Simplified"), reverse: false) ?? text
    }

    public static func pinyin(for text: String) -> String? {
        guard let syllables = syllables(for: text) else { return nil }
        return format(syllables, source: text)
    }

    static func syllables(for text: String) -> [String]? {
        guard text.unicodeScalars.contains(where: isHan) else { return nil }
        return engine.syllables(for: simplified(text))
    }

    public static func format(_ syllables: [String], source: String) -> String {
        let characters = Array(source)
        var result = ""
        var previous: Character?
        for (index, syllable) in syllables.enumerated() {
            guard index < characters.count else { break }
            let char = characters[index]
            if char.isWhitespace {
                if !result.hasSuffix(" ") { result += " " }
            } else if "，。！？、；：,.!?;:）)]}".contains(char) {
                result = result.trimmingCharacters(in: .whitespaces) + syllable
            } else {
                let joinsLatinWord = previous.map { prior in
                    !prior.unicodeScalars.contains(where: isHan) && !char.unicodeScalars.contains(where: isHan)
                        && (prior.isLetter || prior.isNumber) && (char.isLetter || char.isNumber)
                } ?? false
                if !result.isEmpty && !result.hasSuffix(" ") && !joinsLatinWord { result += " " }
                result += syllable
            }
            previous = char
        }
        return result.trimmingCharacters(in: .whitespaces)
    }

    private static func isHan(_ scalar: Unicode.Scalar) -> Bool {
        (0x3400...0x4DBF).contains(scalar.value) || (0x4E00...0x9FFF).contains(scalar.value)
            || (0xF900...0xFAFF).contains(scalar.value) || (0x20000...0x323AF).contains(scalar.value)
    }
}

private final class PinyinEngine {
    private let lock = NSLock()
    private let context: JSContext?
    private let function: JSValue?
    var isAvailable: Bool { function != nil }

    init() {
        guard let url = PrompterResources.url(named: "pinyin-pro", extension: "js"),
              let source = try? String(contentsOf: url, encoding: .utf8),
              let context = JSContext() else { self.context = nil; function = nil; return }
        context.evaluateScript(source, withSourceURL: url)
        let candidate = context.objectForKeyedSubscript("pinyinPro")?.objectForKeyedSubscript("pinyin")
        self.context = context
        function = context.exception == nil && candidate?.isObject == true ? candidate : nil
    }

    func syllables(for text: String) -> [String]? {
        lock.lock(); defer { lock.unlock() }
        context?.exception = nil
        // Pass user text as a value, never as executable JavaScript.
        let options: [String: Any] = ["type": "array", "toneType": "symbol", "nonZh": "spaced", "toneSandhi": true]
        guard let result = function?.call(withArguments: [text, options])?.toArray() as? [String],
              context?.exception == nil else { return nil }
        // The library indexes Unicode code points. Fold multiple code points
        // back into a single Swift grapheme for emoji and combining characters.
        var offset = 0
        var aligned: [String] = []
        for char in text {
            let length = char.unicodeScalars.count
            guard offset + length <= result.count else { return nil }
            aligned.append(result[offset..<(offset + length)].joined())
            offset += length
        }
        return offset == result.count ? aligned : nil
    }
}
