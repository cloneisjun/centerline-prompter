import Foundation

/// Aligns cumulative ASR hypotheses against a bounded, forward-only script window.
/// A new recognition task must call beginUtterance before delivering its hypotheses.
public struct SpeechFollower {
    public private(set) var document: ScriptDocument
    public private(set) var position: Int = 0
    public private(set) var confidence: Double = 0
    private var anchor = 0
    private var misses = 0
    private var lastHypothesis: [Character] = []
    private var recoveredCheckpoint: (heard: [Character], position: Int)?
    private var checkpoints: [(heard: [Character], position: Int)] = []

    public init(document: ScriptDocument) { self.document = document }

    public mutating func seek(to position: Int) {
        self.position = min(max(0, position), document.characters.count)
        beginUtterance()
    }

    public mutating func beginUtterance() {
        anchor = position
        misses = 0
        lastHypothesis = []
        checkpoints = []
        recoveredCheckpoint = nil
        confidence = 0
    }

    public mutating func updateDocumentLayout(_ updated: ScriptDocument) {
        guard updated.characters == document.characters else { return }
        document = updated
    }

    @discardableResult
    public mutating func consume(_ transcript: String) -> Int {
        let heard = ScriptNormalization.characters(transcript)
        guard !heard.isEmpty, heard != lastHypothesis, position < document.characters.count else { return position }
        lastHypothesis = heard

        // Keep enough shared context to disambiguate repetitions. Old checkpoints
        // are valid only while the recognizer has not revised their prefix.
        let resumed = recoveredCheckpoint.flatMap { heard.starts(with: $0.heard) ? $0 : nil }
        let checkpoint = resumed ?? checkpoints.last(where: {
            heard.count - $0.heard.count >= 60 && heard.starts(with: $0.heard)
        })
        let start = checkpoint?.position ?? anchor
        let offset = checkpoint?.heard.count ?? 0
        let input = Array(heard.dropFirst(offset))
        guard input.count <= 600 else { return recover(using: heard) }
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
            return recover(using: heard)
        }
        confidence = matched.similarity
        let newPosition = start + matched.end
        if newPosition > position {
            position = newPosition
            misses = 0
            checkpoints.append((Array(heard.prefix(offset + matched.heardCount)), position))
            if checkpoints.count > 100 { checkpoints.removeFirst(checkpoints.count - 100) }
            return position
        }
        if input.count >= 12 { return recover(using: heard) }
        return position
    }

    /// Match recent speech near the current cue after omissions or a corrupted ASR prefix.
    /// Search earlier text too, so replayed words cannot advance a repeated sentence.
    private mutating func recover(using heard: [Character]) -> Int {
        guard !document.cues.isEmpty, heard.count >= 8 else { confidence = 0; return position }
        misses += 1
        let index = document.cueIndex(at: position)
        let lower = max(0, document.cues[index].start - 48)
        let upper = min(document.characters.count, document.cues[min(index + min(6, 2 + misses / 4), document.cues.count - 1)].end)
        let window = Array(document.characters[lower..<upper])
        guard window.count >= 2 else { confidence = 0; return position }
        for tailTrim in 0...min(4, heard.count - 8) {
            let usable = Array(heard.dropLast(tailTrim))
            for requested in [40, 28, 20, 14, 10, 8] where usable.count >= requested {
                let phrase = Array(usable.suffix(requested))
                var previous = [Int](repeating: 0, count: window.count + 1)
                var starts = Array(0...window.count)
                for (i, char) in phrase.enumerated() {
                    var row = [Int](repeating: 0, count: window.count + 1)
                    var newStarts = [Int](repeating: 0, count: window.count + 1)
                    row[0] = i + 1
                    for j in 1...window.count {
                        let choices = [(previous[j - 1] + (char == window[j - 1] ? 0 : 1), starts[j - 1]),
                                       (previous[j] + 1, starts[j]), (row[j - 1] + 1, newStarts[j - 1])]
                        let choice = choices.min { $0.0 < $1.0 }!
                        row[j] = choice.0; newStarts[j] = choice.1
                    }
                    previous = row; starts = newStarts
                }
                let tolerance = requested >= 14 ? max(1, requested / 10) : 0
                var best: (end: Int, cost: Int)?
                for end in 2...window.count {
                    guard window[end - 1] == phrase.last, window[end - 2] == phrase[phrase.count - 2],
                          previous[end] <= tolerance, end - starts[end] >= requested - tolerance else { continue }
                    if best == nil || previous[end] < best!.cost { best = (end, previous[end]) }
                }
                guard let best else { continue }
                let destination = lower + best.end
                // The best evidence was already read; do not choose a later duplicate.
                if destination <= position { return position }
                position = destination
                misses = 0
                confidence = 1 - Double(best.cost) / Double(requested)
                recoveredCheckpoint = (usable, position)
                return position
            }
        }
        confidence = 0
        return position
    }
}
