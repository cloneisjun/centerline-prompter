import Foundation

public enum ReadingMotion {
    public static func advance(position: Int, start: Int, end: Int) -> Double {
        guard end > start else { return 0 }
        let progress = Double(position - start) / Double(end - start)
        let t = min(1, max(0, (progress - 0.5) * 2))
        return t * t * (3 - 2 * t)
    }

    public static func offset(for index: Int, current: Int, advance: Double,
                              heights: [Int: Double], fallbackHeight: Double, spacing: Double) -> Double {
        func distance(_ left: Int) -> Double {
            ((heights[left] ?? fallbackHeight) + (heights[left + 1] ?? fallbackHeight)) / 2 + spacing
        }
        var offset = 0.0
        if index > current {
            for i in current..<index { offset += distance(i) }
        } else if index < current {
            for i in index..<current { offset -= distance(i) }
        }
        // At a cue boundary, the next cue has already reached the reading position.
        return offset - advance * distance(current)
    }
}
