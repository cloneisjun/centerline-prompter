import Foundation

public enum ReadingMotion {
    public static func advance(position: Int, start: Int, end: Int) -> Double {
        guard end > start else { return 0 }
        let progress = Double(position - start) / Double(end - start)
        let t = min(1, max(0, (progress - 0.5) * 2))
        return t * t * (3 - 2 * t)
    }

}

/// A single, forward-only scroll position. New recognition results update the
/// destination without restarting the animation or replacing visible rows.
public struct ReadingScroller {
    public private(set) var offset: Double = 0
    public private(set) var target: Double = 0

    public init() {}

    public mutating func reset(to offset: Double) {
        self.offset = offset
        target = offset
    }

    public mutating func follow(_ destination: Double) {
        guard destination.isFinite else { return }
        target = max(target, destination)
    }

    @discardableResult
    public mutating func step(seconds: Double) -> Bool {
        let remaining = target - offset
        guard remaining > 0 else { return false }
        if remaining < 0.05 { offset = target; return false }
        let dt = min(0.05, max(0, seconds))
        let step = min(remaining * (1 - exp(-dt / 0.18)), 480 * dt)
        offset += min(remaining, step)
        return true
    }
}
