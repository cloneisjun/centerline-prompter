import AppKit
import SwiftUI
import PrompterCore

struct ReadingSurface: NSViewRepresentable {
    let cues: [ScriptCue]
    let position: Int
    let fontSize: Double
    let showReadingGuide: Bool
    let showNext: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeNSView(context: Context) -> ReadingCanvas { ReadingCanvas() }

    func updateNSView(_ view: ReadingCanvas, context: Context) {
        view.update(cues: cues, position: position, fontSize: fontSize,
                    showReadingGuide: showReadingGuide, showNext: showNext, reduceMotion: reduceMotion)
    }
}

@MainActor
final class ReadingCanvas: NSView {
    private struct Line {
        let range: NSRange
        let text: NSMutableAttributedString
        let reading: NSAttributedString?
        let top: CGFloat
        let bodyHeight: CGFloat
        let height: CGFloat
    }
    private struct Row {
        let cue: ScriptCue
        let lines: [Line]
        let frame: NSRect
    }

    private var cues: [ScriptCue] = []
    private var rows: [Row] = []
    private var position = 0
    private var currentIndex = 0
    private var fontSize = 38.0
    private var showReadingGuide = false
    private var showNext = true
    private var reduceMotion = false
    private var layoutWidth: CGFloat = -1
    private var timer: Timer?
    private var previousTick: TimeInterval = 0
    private(set) var scroller = ReadingScroller()
    private(set) var layoutPasses = 0

    override var isFlipped: Bool { true }
    override var isOpaque: Bool { false }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func update(cues: [ScriptCue], position: Int, fontSize: Double,
                showReadingGuide: Bool, showNext: Bool, reduceMotion: Bool) {
        let relayout = self.cues != cues || self.fontSize != fontSize || self.showReadingGuide != showReadingGuide
            || layoutWidth != bounds.width
        let reset = relayout || position < self.position || self.showNext != showNext
        self.cues = cues
        self.position = position
        self.fontSize = fontSize
        self.showReadingGuide = showReadingGuide
        self.showNext = showNext
        self.reduceMotion = reduceMotion
        currentIndex = cues.firstIndex(where: { position < $0.end }) ?? max(0, cues.count - 1)
        setAccessibilityElement(true)
        setAccessibilityRole(.staticText)
        setAccessibilityLabel(String(localized: "Prompter script"))
        setAccessibilityValue(cues.dropFirst(currentIndex).prefix(showNext ? 2 : 1).map(\.text).joined(separator: "\n"))
        if relayout { rebuildLayout() }
        updateDestination(reset: reset || !showNext || reduceMotion)
        needsDisplay = true
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        if layoutWidth != newSize.width {
            rebuildLayout()
            updateDestination(reset: true)
        }
        needsDisplay = true
    }

    private func attributed(_ text: String, size: Double, weight: NSFont.Weight, lineSpacing: Double) -> NSMutableAttributedString {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.lineSpacing = lineSpacing
        paragraph.lineBreakMode = .byClipping
        return NSMutableAttributedString(string: text, attributes: [
            .font: NSFont.systemFont(ofSize: size, weight: weight),
            .foregroundColor: NSColor.white,
            .paragraphStyle: paragraph
        ])
    }

    private func height(of text: NSAttributedString, width: CGFloat) -> CGFloat {
        ceil(text.boundingRect(with: NSSize(width: width, height: .greatestFiniteMagnitude),
                               options: [.usesLineFragmentOrigin, .usesFontLeading]).height)
    }

    private func rebuildLayout() {
        layoutWidth = bounds.width
        guard layoutWidth > 60 else { rows = []; return }
        layoutPasses += 1
        let width = layoutWidth - 60
        var top: CGFloat = 0
        rows = cues.map { cue in
            let font = NSFont.systemFont(ofSize: fontSize, weight: .semibold)
            let rubySize = max(16, fontSize * 0.52)
            let rubyFont = showReadingGuide ? NSFont.systemFont(ofSize: rubySize, weight: .medium) : nil
            let wrapped = BalancedLineLayout.lines(cue: cue, font: font, readingFont: rubyFont, width: width - 4)
            var lineTop: CGFloat = 0
            let lines = wrapped.map { wrapped -> Line in
                let text = attributed(wrapped.text, size: fontSize, weight: .semibold, lineSpacing: 0)
                let bodyHeight = ceil(text.size().height)
                let reading = wrapped.reading.map { attributed($0, size: rubySize, weight: .medium, lineSpacing: 0) }
                let height = bodyHeight + (reading.map { 6 + ceil($0.size().height) } ?? 0)
                let line = Line(range: wrapped.range, text: text, reading: reading, top: lineTop, bodyHeight: bodyHeight, height: height)
                lineTop += height + 8
                return line
            }
            let rowHeight = max(1, lineTop - 8)
            let row = Row(cue: cue, lines: lines, frame: NSRect(x: 30, y: top, width: width, height: rowHeight))
            top += rowHeight + max(24, fontSize * 0.8)
            return row
        }
    }

    func lineTexts(forCue index: Int) -> [String] { rows[index].lines.map { $0.text.string } }
    func lineWidths(forCue index: Int) -> [CGFloat] { rows[index].lines.map { max($0.text.size().width, $0.reading?.size().width ?? 0) } }

    private func updateDestination(reset: Bool) {
        guard rows.indices.contains(currentIndex) else { stopTimer(); return }
        let row = rows[currentIndex]
        var destination = row.frame.midY
        if showNext, rows.indices.contains(currentIndex + 1) {
            let progress = ReadingMotion.advance(position: position, start: row.cue.start, end: row.cue.end)
            destination += progress * (rows[currentIndex + 1].frame.midY - destination)
        }
        if reset {
            scroller.reset(to: destination)
            stopTimer()
        } else {
            scroller.follow(destination)
            startTimerIfNeeded()
        }
    }

    private func startTimerIfNeeded() {
        guard timer == nil, scroller.target > scroller.offset else { return }
        previousTick = ProcessInfo.processInfo.systemUptime
        let timer = Timer(timeInterval: 1 / 60, repeats: true) { [weak self] timer in
            MainActor.assumeIsolated {
                guard let self else { timer.invalidate(); return }
                let now = ProcessInfo.processInfo.systemUptime
                self.advanceFrame(seconds: now - self.previousTick)
                self.previousTick = now
            }
        }
        self.timer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    func advanceFrame(seconds: Double) {
        let moving = scroller.step(seconds: seconds)
        needsDisplay = true
        if !moving { stopTimer() }
    }

    private func stopTimer() { timer?.invalidate(); timer = nil }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil { stopTimer() }
        else { startTimerIfNeeded() }
    }

    func frame(forCue index: Int) -> NSRect? {
        guard rows.indices.contains(index) else { return nil }
        return rows[index].frame.offsetBy(dx: 0, dy: bounds.midY - scroller.offset)
    }

    override func draw(_ dirtyRect: NSRect) {
        NSGraphicsContext.saveGraphicsState()
        // Clip only at the window edges; upcoming text never fades out on a cue change.
        NSBezierPath(rect: NSRect(x: 0, y: 52, width: bounds.width, height: max(0, bounds.height - 52))).addClip()
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.9)
        shadow.shadowBlurRadius = 5
        shadow.shadowOffset = NSSize(width: 0, height: -1)
        shadow.set()
        for (index, row) in rows.enumerated() {
            guard showNext || index == currentIndex,
                  let frame = frame(forCue: index), frame.intersects(bounds) else { continue }
            let readLength = (row.cue.split(at: position).read as NSString).length
            for line in row.lines {
                let fullRange = NSRange(location: 0, length: line.text.length)
                line.text.addAttribute(.foregroundColor, value: NSColor.white, range: fullRange)
                let read = max(0, min(line.text.length, readLength - line.range.location))
                if read > 0 {
                    line.text.addAttribute(.foregroundColor, value: NSColor.white.withAlphaComponent(0.38), range: NSRange(location: 0, length: read))
                }
                line.text.draw(in: NSRect(x: frame.minX, y: frame.minY + line.top, width: frame.width, height: line.bodyHeight))
                if let reading = line.reading {
                    reading.draw(in: NSRect(x: frame.minX, y: frame.minY + line.top + line.bodyHeight + 6,
                                          width: frame.width, height: line.height - line.bodyHeight - 6))
                }
            }
        }

        NSGraphicsContext.restoreGraphicsState()
    }
}
