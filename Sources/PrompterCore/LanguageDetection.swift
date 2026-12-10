import Foundation

public extension ScriptLanguage {
    /// Picks the supported language whose writing system dominates the script.
    /// The four languages use distinct scripts, so counting characters is
    /// deterministic and works offline for a single word or a long draft.
    static func detect(in text: String) -> ScriptLanguage? {
        var hangul = 0.0, hiragana = 0.0, kana = 0.0, han = 0.0, latin = 0.0
        for scalar in text.unicodeScalars.prefix(20_000) {
            switch scalar.value {
            case 0xAC00...0xD7A3, 0x1100...0x11FF, 0x3130...0x318F: hangul += 1
            case 0x3040...0x309F: hiragana += 1; kana += 1
            case 0x30A0...0x30FF, 0x31F0...0x31FF, 0xFF66...0xFF9F: kana += 1
            case 0x4E00...0x9FFF, 0x3400...0x4DBF, 0xF900...0xFAFF, 0x20000...0x2FA1F: han += 1
            case 0x41...0x5A, 0x61...0x7A, 0xC0...0x24F, 0xFF21...0xFF3A, 0xFF41...0xFF5A: latin += 1
            default: break
            }
        }
        // Japanese grammar needs hiragana between kanji. Chinese text may borrow
        // katakana brand names, but practically never hiragana particles.
        let japanese = hiragana >= max(1, 0.05 * (kana + han)) || (kana > 0 && kana >= han)
        // Weight Latin letters by roughly one spoken syllable per three letters,
        // so a few English names do not outweigh a Korean or Chinese script.
        let scores: [(ScriptLanguage, Double)] = [
            (.english, latin * 0.35),
            (.korean, hangul),
            (.japanese, japanese ? kana + han : kana),
            (.chinese, japanese ? 0 : han)
        ]
        guard let best = scores.max(by: { $0.1 < $1.1 }), best.1 > 0 else { return nil }
        guard best.0 == .chinese else { return best.0 }
        // Compare only Han characters: punctuation/Latin must not decide the variant.
        // Shared characters and ties default to Simplified; the badge can correct it.
        let source = String(text.unicodeScalars.prefix(20_000).filter {
            (0x3400...0x9FFF).contains($0.value) || (0xF900...0xFAFF).contains($0.value)
        })
        let simplified = ChineseReading.simplified(source)
        let traditional = source.applyingTransform(StringTransform("Simplified-Traditional"), reverse: false) ?? source
        let traditionalCount = zip(source, simplified).filter { $0 != $1 }.count
        let simplifiedCount = zip(source, traditional).filter { $0 != $1 }.count
        return traditionalCount > simplifiedCount ? .chineseTraditional : .chinese
    }
}
