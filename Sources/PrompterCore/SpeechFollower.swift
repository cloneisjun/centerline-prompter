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

        typealias Match = (end: Int, heardCount: Int, similarity: Double)
        func match(_ costs: [Int], count: Int, threshold: Double) -> Match? {
            var bestEnd: Int?
            var bestCost = Int.max
            for j in 1...script.count {
                guard start + j >= position, script[j - 1] == input[count - 1] else { continue }
                // Anchor on spoken characters, never infer an unspoken sentence ending.
                if count >= 4 && (j < 2 || script[j - 2] != input[count - 2]) { continue }
                if costs[j] < bestCost { bestCost = costs[j]; bestEnd = j }
            }
            guard let matched = bestEnd else { return nil }
            let similarity = 1 - Double(bestCost) / Double(max(count, matched))
            guard similarity >= threshold else { return nil }
            return (matched, count, similarity)
        }

        var previous = Array(0...script.count)
        var stablePrefix: Match?
        let prefixFloor = max(8, input.count - min(12, input.count / 2))
        for (i, char) in input.enumerated() {
            var row = [Int](repeating: 0, count: script.count + 1)
            row[0] = i + 1
            for j in 1...script.count {
                row[j] = min(previous[j] + 1, row[j - 1] + 1,
                             previous[j - 1] + (char == script[j - 1] ? 0 : 1))
            }
            previous = row
            let count = i + 1
            if count >= prefixFloor, count < input.count,
               let candidate = match(row, count: count, threshold: 0.90) {
                stablePrefix = candidate
            }
        }

        let threshold = input.count < 8 ? 1.0 : 0.76
        // A provisional ASR suffix can be wrong while the preceding words are
        // already reliable. Credit that prefix instead of waiting for a revision.
        guard let matched = match(previous, count: input.count, threshold: threshold) ?? stablePrefix else {
            confidence = 0; return position
        }
        confidence = matched.similarity
        let newPosition = start + matched.end
        if newPosition > position {
            position = newPosition
            checkpoints.append((Array(heard.prefix(offset + matched.heardCount)), position))
            if checkpoints.count > 100 { checkpoints.removeFirst(checkpoints.count - 100) }
        }
        return position
    }
}
