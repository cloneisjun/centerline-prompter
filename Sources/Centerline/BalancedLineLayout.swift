import AppKit
import NaturalLanguage
import PrompterCore

/// Chooses explicit, balanced line breaks once, before speech starts.
enum BalancedLineLayout {
    struct Line {
        let text: String
        let range: NSRange
        let pinyin: String?
    }

    static func lines(cue: ScriptCue, font: NSFont, pinyinFont: NSFont?, width: CGFloat) -> [Line] {
        let text = cue.text
        let chars = Array(text)
        guard !chars.isEmpty else { return [] }
        var offsets = [0]
        for char in chars { offsets.append(offsets.last! + String(char).utf16.count) }
        let closing = Set(Array("、。，．.,！？!?)]）］】」』〉》：:：;％%"))
        let opening = Set(Array("([（［【「『〈《"))
        var breaks = TextBreaks.offsets(in: text)
        func line(_ from: Int, _ to: Int) -> Line {
            var start = from, end = to
            while start < end, chars[start].isWhitespace { start += 1 }
            while end > start, chars[end - 1].isWhitespace { end -= 1 }
            let body = String(chars[start..<end])
            let pinyin = pinyinFont.flatMap { _ in cue.pinyinSyllables.map { ChineseReading.format(Array($0[start..<end]), source: body) } }
            return Line(text: body, range: NSRange(location: offsets[start], length: offsets[end] - offsets[start]), pinyin: pinyin)
        }
        func measured(_ line: Line) -> CGFloat {
            let body = (line.text as NSString).size(withAttributes: [.font: font]).width
            let ruby = line.pinyin.flatMap { value in pinyinFont.map { (value as NSString).size(withAttributes: [.font: $0]).width } } ?? 0
            return max(body, ruby)
        }
        // An indivisible token wider than the whole window is the only case that
        // needs a character break. Ordinary words and Japanese particles stay together.
        var extras: [Int] = []
        for pair in zip(breaks, breaks.dropFirst()) where measured(line(pair.0, pair.1)) > width {
            extras += Array((pair.0 + 1)..<pair.1).filter { !closing.contains(chars[$0]) && !opening.contains(chars[$0 - 1]) }
        }
        breaks = Array(Set(breaks + extras)).sorted()
        var costs = [Double](repeating: .infinity, count: breaks.count)
        var next = [Int](repeating: breaks.count - 1, count: breaks.count)
        costs[costs.count - 1] = 0
        for i in stride(from: breaks.count - 2, through: 0, by: -1) {
            for j in (i + 1)..<breaks.count {
                let candidate = line(breaks[i], breaks[j])
                guard !candidate.text.isEmpty else { continue }
                let used = measured(candidate)
                guard used <= width + 0.1 else { continue }
                let slack = Double(max(0, width - used) / width)
                let orphan = j == breaks.count - 1 && i > 0 && ScriptNormalization.characters(candidate.text).count < 3
                let cost = 1000 + 100 * slack * slack + (orphan ? 3000 : 0) + costs[j]
                if cost < costs[i] { costs[i] = cost; next[i] = j }
            }
        }
        guard costs[0].isFinite else { return [line(0, chars.count)] }
        var result: [Line] = [], index = 0
        while index < breaks.count - 1 {
            let following = next[index]
            result.append(line(breaks[index], breaks[following]))
            index = following
        }
        return result
    }
}
