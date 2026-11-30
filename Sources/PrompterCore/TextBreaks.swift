import Foundation
import NaturalLanguage

public enum TextBreaks {
    /// Character offsets at word or phrase boundaries, excluding hanging punctuation and particles.
    public static func offsets(in text: String) -> [Int] {
        let chars = Array(text)
        guard !chars.isEmpty else { return [0] }
        let tokenizer = NLTokenizer(unit: .word)
        tokenizer.string = text
        var ends = Set<Int>(), words: [Int: String] = [:]
        tokenizer.enumerateTokens(in: text.startIndex..<text.endIndex) { range, _ in
            let start = text.distance(from: text.startIndex, to: range.lowerBound)
            let end = text.distance(from: text.startIndex, to: range.upperBound)
            ends.insert(end); words[start] = String(text[range])
            return true
        }
        let closing = Set(Array("、。，．.,！？!?)]）］】」』〉》：:；;％%"))
        let opening = Set(Array("([（［【「『〈《"))
        let attached = Set(["は", "が", "を", "に", "へ", "と", "で", "の", "も", "や", "ね", "よ", "か", "です", "ます", "でした", "ました", "て", "た", "だ", "ない", "ん", "れば", "なら", "たち", "ら", "すら", "たい", "だっ", "まし", "な", "れ", "られ", "し", "して", "らしい", "から", "まで", "しか", "こそ", "さえ", "ほど", "など", "的", "了", "吗", "呢", "吧", "着", "过", "地", "得"])
        var result = [0]
        for index in 1..<chars.count {
            guard !closing.contains(chars[index]), !opening.contains(chars[index - 1]) else { continue }
            let leftHangul = chars[index - 1].unicodeScalars.contains { (0xAC00...0xD7A3).contains($0.value) }
            let rightHangul = chars[index].unicodeScalars.contains { (0xAC00...0xD7A3).contains($0.value) }
            if leftHangul && rightHangul { continue }
            if let word = words[index], attached.contains(word) { continue }
            if chars[index - 1].isNumber && "年月日個".contains(chars[index]) { continue }
            if ends.contains(index) || chars[index - 1].isWhitespace || chars[index].isWhitespace || "、，,;；:：".contains(chars[index - 1]) { result.append(index) }
        }
        result.append(chars.count)
        return result
    }

    public static func balancedPrefix(in text: String, visualWidth: Int) -> Int {
        let chars = Array(text)
        var widths = [0]
        for char in chars { widths.append(widths.last! + (char.unicodeScalars.allSatisfy { $0.isASCII } ? 1 : 2)) }
        let limit = max(12, visualWidth)
        guard widths.last! > limit else { return chars.count }
        let count = Int(ceil(Double(widths.last!) / Double(limit)))
        let target = Double(widths.last!) / Double(count)
        let choices = offsets(in: text).filter { $0 > 0 && widths[$0] <= limit }
        if let best = choices.min(by: { abs(Double(widths[$0]) - target) < abs(Double(widths[$1]) - target) }) { return best }
        return widths.lastIndex(where: { $0 <= limit }) ?? 1
    }
}
