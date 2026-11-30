import AppKit
import SwiftUI
import PrompterCore

private final class PromptPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

private final class OverlayControlHostingView: NSHostingView<OverlayTransport> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

@MainActor
final class OverlayController {
    private let model: PrompterModel
    private let panel: NSPanel
    private let controls: NSPanel
    private var timer: Timer?
    private var lastSize = NSSize.zero
    private var hasPosition = false

    init(model: PrompterModel) {
        self.model = model
        panel = PromptPanel(contentRect: NSRect(x: 0, y: 0, width: 680, height: 290),
                            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.title = "Centerline 프롬프터"
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.isMovableByWindowBackground = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.contentView = NSHostingView(rootView: OverlayView(model: model))
        panel.isReleasedWhenClosed = false
        // Keep only the button interactive when the script window passes clicks through.
        controls = PromptPanel(contentRect: NSRect(x: 0, y: 0, width: 144, height: 32),
                               styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        controls.title = "Centerline 프롬프터 음성 제어"
        controls.isOpaque = false
        controls.backgroundColor = .clear
        controls.hasShadow = false
        controls.level = .floating
        controls.hidesOnDeactivate = false
        controls.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        controls.contentView = OverlayControlHostingView(rootView: OverlayTransport(model: model))
        controls.isReleasedWhenClosed = false
        timer = Timer.scheduledTimer(withTimeInterval: 0.4, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.update() }
        }
    }

    func show() {
        update(forceCenter: !hasPosition)
        if controls.parent == nil { panel.addChildWindow(controls, ordered: .above) }
        panel.orderFrontRegardless()
        controls.orderFrontRegardless()
    }
    func hide() { controls.orderOut(nil); panel.orderOut(nil) }
    func center() { update(forceCenter: true) }

    private func update(forceCenter: Bool = false) {
        guard model.overlayVisible || forceCenter else { return }
        panel.ignoresMouseEvents = model.clickThrough
        let target = photoBoothFrame()
        let screen = target.flatMap { frame in NSScreen.screens.max(by: { intersectionArea($0.frame, frame) < intersectionArea($1.frame, frame) }) }
            ?? panel.screen ?? NSScreen.main
        guard let screen else { return }
        let available = screen.visibleFrame
        let width = min(model.overlayWidth, available.width - 32, target?.width ?? 1100)
        let height = model.displaysPinyin
            ? min(720, model.fontSize * 8 + (model.showNext ? 220 : 95))
            : min(540, model.fontSize * 6 + (model.showNext ? 170 : 65))
        let size = NSSize(width: max(300, width), height: min(height, available.height - 32))
        model.reflow(width: size.width)
        let placement = !model.followPhotoBooth ? "직접 배치" : target != nil ? "Photo Booth 중앙" : "화면 중앙 · Photo Booth를 열면 따라갑니다"
        if model.placement != placement { model.placement = placement }
        let shouldMove = forceCenter || model.followPhotoBooth || size != lastSize
        guard shouldMove else { return }
        var center = NSPoint(x: panel.frame.midX, y: panel.frame.midY)
        if forceCenter || model.followPhotoBooth {
            let frame = target ?? available
            center = NSPoint(x: frame.midX, y: frame.midY + model.verticalOffset)
        }
        var origin = NSPoint(x: center.x - size.width / 2, y: center.y - size.height / 2)
        origin.x = min(max(origin.x, available.minX), available.maxX - size.width)
        origin.y = min(max(origin.y, available.minY), available.maxY - size.height)
        let frame = NSRect(origin: origin, size: size)
        if panel.frame != frame { panel.setFrame(frame, display: true) }
        controls.setFrameOrigin(NSPoint(x: frame.minX + 14, y: frame.maxY - 46))
        lastSize = size
        hasPosition = true
    }

    private func photoBoothFrame() -> NSRect? {
        guard model.followPhotoBooth,
              let pid = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.PhotoBooth").first?.processIdentifier,
              let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]],
              let primary = NSScreen.screens.first else { return nil }
        for info in windows {
            guard info[kCGWindowOwnerPID as String] as? Int32 == pid,
                  info[kCGWindowLayer as String] as? Int == 0,
                  let bounds = info[kCGWindowBounds as String] as? [String: CGFloat],
                  let x = bounds["X"], let y = bounds["Y"], let width = bounds["Width"], let height = bounds["Height"],
                  width > 250, height > 200 else { continue }
            return NSRect(x: x, y: primary.frame.maxY - y - height, width: width, height: height)
        }
        return nil
    }

    private func intersectionArea(_ a: NSRect, _ b: NSRect) -> CGFloat {
        let intersection = a.intersection(b)
        return intersection.isNull ? 0 : intersection.width * intersection.height
    }
}

private struct OverlayTransport: View {
    @ObservedObject var model: PrompterModel

    private var title: String {
        model.speech.isStarting ? "준비 취소" : model.speech.isListening ? "일시정지" : model.isFinished ? "다시 시작" : "말하며 시작"
    }

    var body: some View {
        Button(action: model.toggleListening) {
            HStack(spacing: 8) {
                Image(systemName: model.speech.isStarting ? "xmark" : model.speech.isListening ? "pause.fill" : "play.fill")
                    .foregroundStyle(model.speech.isListening ? Color(red: 0.7, green: 0.85, blue: 0.65) : .white)
                Text(title)
            }
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 144, height: 32)
            .background(.black.opacity(0.62), in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.white.opacity(0.25)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(model.document.cues.isEmpty)
        .opacity(model.document.cues.isEmpty ? 0.45 : 1)
        .accessibilityLabel("프롬프터 \(title)")
        .help("음성 따라가기 시작 / 일시정지 · ⌃⌥ Space")
    }
}

struct OverlayView: View {
    @ObservedObject var model: PrompterModel
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                RoundedRectangle(cornerRadius: 22).fill(.black.opacity(model.shade))
                if model.currentCue != nil {
                    ReadingTrack(model: model)
                } else {
                    Text("대본을 붙여 넣어 주세요").foregroundStyle(.white).font(.title2)
                }
                VStack {
                    HStack(spacing: 7) {
                        Spacer()
                        Text("\(model.document.cues.isEmpty ? 0 : model.currentIndex + 1) / \(model.document.cues.count)")
                    }.font(.system(size: 11, weight: .medium, design: .monospaced)).foregroundStyle(.white.opacity(0.7))
                    Spacer()
                }.padding(17)
                if !model.clickThrough {
                    RoundedRectangle(cornerRadius: 22).strokeBorder(.white.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [5, 5]))
                }
            }
        }
    }
}

private struct CueHeights: PreferenceKey {
    static let defaultValue: [Int: Double] = [:]
    static func reduce(value: inout [Int: Double], nextValue: () -> [Int: Double]) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}

// Select the property wrapper on SDKs that also expose the newer State macro.
private typealias ViewState<Value> = SwiftUI.State<Value>

private struct ReadingTrack: View {
    @ObservedObject var model: PrompterModel
    @ViewState private var heights: [Int: Double] = [:]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var advance: Double {
        guard model.showNext, let cue = model.currentCue, model.nextCue != nil else { return 0 }
        return ReadingMotion.advance(position: model.position, start: cue.start, end: cue.end)
    }

    private var visibleCues: ArraySlice<ScriptCue> {
        let index = model.currentIndex
        let lower = model.showNext ? max(0, index - 1) : index
        let upper = model.showNext ? min(model.document.cues.count, index + 3) : index + 1
        return model.document.cues[lower..<upper]
    }

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .top) {
                ForEach(visibleCues) { cue in
                    cueView(cue)
                        .padding(.horizontal, 30)
                        .frame(width: geometry.size.width)
                        .fixedSize(horizontal: false, vertical: true)
                        .background(GeometryReader { bounds in
                            Color.clear.preference(key: CueHeights.self, value: [cue.id: bounds.size.height])
                        })
                        .position(x: geometry.size.width / 2,
                                  y: geometry.size.height / 2 + ReadingMotion.offset(
                                    for: cue.id, current: model.currentIndex, advance: advance,
                                    heights: heights, fallbackHeight: model.fontSize * 1.3,
                                    spacing: max(24, model.fontSize * 0.8)))
                }
            }
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.42), value: model.position)
            .onPreferenceChange(CueHeights.self) { measured in
                if measured != heights { heights = measured }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
            .mask(LinearGradient(stops: [
                .init(color: .clear, location: 0),
                .init(color: .clear, location: 48 / geometry.size.height),
                .init(color: .white, location: 76 / geometry.size.height),
                .init(color: .white, location: 0.90),
                .init(color: .clear, location: 1)
            ], startPoint: .top, endPoint: .bottom))
            .clipped()
        }
        .allowsHitTesting(false)
    }

    private func cueView(_ cue: ScriptCue) -> some View {
        let current = cue.id == model.currentIndex
        let parts = cue.split(at: model.position)
        let opacity = cue.id < model.currentIndex ? 0.18 : cue.id > model.currentIndex + 1 ? advance : 1
        return VStack(spacing: 12) {
            (current
             ? Text(parts.read).foregroundColor(.white.opacity(0.38)) + Text(parts.unread).foregroundColor(.white)
             : Text(cue.text).foregroundColor(.white.opacity(opacity)))
                .font(.system(size: model.fontSize, weight: .semibold))
                .multilineTextAlignment(.center).lineSpacing(8)
                .fixedSize(horizontal: false, vertical: true)
                .shadow(color: .black.opacity(0.95), radius: 3, y: 2)
                .shadow(color: .black.opacity(0.8), radius: 10)
            if model.displaysPinyin, let pinyin = cue.pinyin {
                Text(pinyin)
                    .font(.system(size: max(16, model.fontSize * 0.52), weight: .medium))
                    .foregroundStyle(.white.opacity(current ? 0.92 : opacity))
                    .multilineTextAlignment(.center).lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
                    .shadow(color: .black, radius: 4, y: 1)
                    .accessibilityLabel("한어병음: \(pinyin)")
            }
        }
    }
}
