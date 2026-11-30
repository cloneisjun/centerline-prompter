import Foundation

/// Replaces revised audio ranges without duplicating finalized text.
public struct SpeechTimeline {
    private struct Segment { let start: Double; let end: Double; let text: String }
    private var segments: [Segment] = []
    public init() {}
    public mutating func replace(start: Double, end: Double, text: String) -> String {
        guard start.isFinite, end.isFinite, end >= start else { return segments.map(\.text).joined(separator: " ") }
        segments.removeAll { $0.start < end - 0.0001 && $0.end > start + 0.0001 || abs($0.start - start) < 0.0001 }
        if !text.isEmpty { segments.append(Segment(start: start, end: end, text: text)) }
        segments.sort { $0.start < $1.start }
        return segments.map(\.text).joined(separator: " ")
    }
}
