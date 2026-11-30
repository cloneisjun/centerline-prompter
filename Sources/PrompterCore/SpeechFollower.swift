import Foundation

/// Aligns cumulative ASR hypotheses against a bounded, forward-only script window.
/// A new recognition task must call beginUtterance before delivering its hypotheses.
public struct SpeechFollower {
    public let document: ScriptDocument
    public private(set) var position: Int = 0
    public private(set) var confidence: Double = 0
    private var anchor = 0
    private var lastHypothesis: [Character] = []
    private var checkpoints: [(heard: [Character], position: Int)] = []

    public init(document: ScriptDocument) { self.document = document }

    public mutating func seek(to position: Int) {
        self.position = min(max(0, position), document.characters.count)
        beginUtterance()
    }

    public mutating func beginUtterance() {
        anchor = position
        lastHypothesis = []
        checkpoints = []
        confidence = 0
    }

    @discardableResult
    public mutating func consume(_ transcript: String) -> Int {
        let heard = ScriptNormalization.characters(transcript)
        guard !heard.isEmpty, heard != lastHypothesis, position < document.characters.count else { return position }
        lastHypothesis = heard

        // Keep enough shared context to disambiguate repetitions. Old checkpoints
        // are valid only while the recognizer has not revised their prefix.
        let checkpoint = checkpoints.last(where: {
            heard.count - $0.heard.count >= 60 && heard.starts(with: $0.heard)
        })
        let start = checkpoint?.position ?? anchor
        let offset = checkpoint?.heard.count ?? 0
        let input = Array(heard.dropFirst(offset))
        guard input.count <= 600 else { confidence = 0; return position }
        let end = min(document.characters.count, start + input.count + 24)
        guard end > start else { return position }
        let script = Array(document.characters[start..<end])
        let cue = document.cues[document.cueIndex(at: start)]
        let minimum = min(4, max(1, cue.end - start))
        guard input.count >= minimum else { return position }

        var previous = Array(0...script.count)
        for (i, char) in input.enumerated() {
            var row = [Int](repeating: 0, count: script.count + 1)
            row[0] = i + 1
            for j in 1...script.count {
                row[j] = min(previous[j] + 1, row[j - 1] + 1,
                             previous[j - 1] + (char == script[j - 1] ? 0 : 1))
            }
            previous = row
        }

        var bestEnd: Int?
        var bestCost = Int.max
        for j in 1...script.count {
            guard start + j >= position, script[j - 1] == input.last else { continue }
            // Do not credit an unspoken tail just because it is near a match.
            if input.count >= 4 && (j < 2 || script[j - 2] != input[input.count - 2]) { continue }
            let cost = previous[j]
            if cost < bestCost { bestCost = cost; bestEnd = j }
        }
        guard let matched = bestEnd else { confidence = 0; return position }
        let similarity = 1 - Double(bestCost) / Double(max(input.count, matched))
        let threshold = input.count < 8 ? 1.0 : 0.76
        guard similarity >= threshold else { confidence = 0; return position }
        confidence = similarity
        let newPosition = start + matched
        if newPosition > position {
            position = newPosition
            checkpoints.append((heard, position))
            if checkpoints.count > 100 { checkpoints.removeFirst(checkpoints.count - 100) }
        }
        return position
    }
}
