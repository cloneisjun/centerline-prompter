import AppKit
import PrompterCore

@main
struct ReadingSurfaceChecks {
    @MainActor static func main() {
        _ = NSApplication.shared
        var cases = 0
        var frames = 0
        func require(_ condition: Bool, _ message: String) {
            if !condition { print("FAIL \(message)"); exit(1) }
        }
        for language in ScriptLanguage.allCases {
            let presentations: [(Bool, ChineseReadingStyle, Bool)] = language == .chinese
                ? [(false, .pinyin, true), (true, .pinyin, true), (true, .zhuyin, true), (false, .zhuyin, true), (true, .zhuyin, false)]
                : language == .chineseTraditional ? [(true, .zhuyin, true), (true, .zhuyin, false)] : [(false, .pinyin, false)]
            for (preserve, style, guide) in presentations {
                for width in [360.0, 680.0] {
                    for font in [24.0, 38.0, 64.0] {
                        let visualWidth = max(16, Int((width - 60) / font * (guide ? 3.5 : 5)))
                        let sample = preserve ? (language.sample.applyingTransform(StringTransform("Simplified-Traditional"), reverse: false) ?? language.sample) : language.sample
                        let document = ScriptDocument(sample, visualWidth: visualWidth, language: language,
                                                      preserveChineseCharacters: preserve, chineseReadingStyle: style)
                        require(!document.cues.isEmpty, "Missing sample: \(language)")
                        let height = guide ? min(720, font * 8 + 220) : min(540, font * 6 + 170)
                        let view = ReadingCanvas(frame: NSRect(x: 0, y: 0, width: width, height: height))
                        let window = NSWindow(contentRect: view.bounds, styleMask: .borderless, backing: .buffered, defer: false)
                        window.contentView = view
                        func update(_ position: Int) {
                            view.update(cues: document.cues, position: position, fontSize: font,
                                        showReadingGuide: guide, showNext: true, reduceMotion: false)
                        }
                        update(0)
                        for cue in document.cues {
                            let lines = view.lineTexts(forCue: cue.id)
                            require(ScriptNormalization.characters(lines.joined()) == ScriptNormalization.characters(cue.text), "Wrapping lost content")
                            require(view.lineWidths(forCue: cue.id).allSatisfy { $0 <= width - 60 + 0.2 }, "Text or reading guide overflow")
                            if lines.count > 1, let last = lines.last {
                                require(ScriptNormalization.characters(last).count >= 2, "Orphaned sentence ending: \(last), cue=\(cue.text), lines=\(lines)")
                            }
                        }
                        let layoutPasses = view.layoutPasses
                        let initialCenters = document.cues.map { view.frame(forCue: $0.id)!.midY }
                        var lastPosition = 0
                        while lastPosition < document.characters.count {
                            let position = min(document.characters.count, lastPosition + [1, 7, 3, 11][lastPosition % 4])
                            update(position)
                            require(view.layoutPasses == layoutPasses, "Relayout while speaking")
                            for _ in 0..<5 {
                                let previous = view.scroller.offset
                                view.advanceFrame(seconds: 1 / 60)
                                frames += 1
                                require(view.scroller.offset >= previous, "Downward frame at \(language) / \(position)")
                                require(view.scroller.offset - previous <= 8.000001, "Unbounded frame jump")
                                let firstY = view.frame(forCue: 0)!.midY
                                for cue in document.cues {
                                    guard let frame = view.frame(forCue: cue.id) else {
                                        require(false, "Removed a sentence during animation"); return
                                    }
                                    let spacing = frame.midY - firstY
                                    require(abs(spacing - (initialCenters[cue.id] - initialCenters[0])) < 0.001,
                                            "Rows moved independently")
                                }
                            }
                            lastPosition = position
                        }
                        let settleFrames = Int(ceil((view.scroller.target - view.scroller.offset) / 8)) + 300
                        for _ in 0..<settleFrames { view.advanceFrame(seconds: 1 / 60) }
                        require(abs(view.scroller.offset - view.scroller.target) < 0.05, "Scroll did not settle")
                        // Render the final frame offscreen; a valid text tree alone is not enough.
                        if let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) {
                            view.cacheDisplay(in: view.bounds, to: bitmap)
                            var visiblePixels = 0
                            for y in stride(from: 60, to: bitmap.pixelsHigh, by: 8) {
                                for x in stride(from: 0, to: bitmap.pixelsWide, by: 8) {
                                    if (bitmap.colorAt(x: x, y: y)?.alphaComponent ?? 0) > 0.1 { visiblePixels += 1 }
                                }
                            }
                            require(visiblePixels > 5, "Blank rendered frame")
                        } else { require(false, "Could not render frame") }
                        update(0)
                        require(abs(view.frame(forCue: 0)!.midY - view.bounds.midY) < 0.001, "Manual reset missed center")
                        cases += 1
                        print("PASS \(language.rawValue) original=\(preserve) style=\(style) guide=\(guide) width=\(Int(width)) font=\(Int(font)) cachedRows=\(document.cues.count)")
                        window.contentView = nil
                    }
                }
            }
        }
        print("\(cases) native layout cases; \(frames) monotonic frames; no removed rows or blank final frames")
    }
}
