import AppKit
import SwiftUI

private final class PromptPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class OverlayController {
    private let model: PrompterModel
    private let panel: NSPanel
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
        timer = Timer.scheduledTimer(withTimeInterval: 0.4, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.update() }
        }
    }

    func show() { update(forceCenter: !hasPosition); panel.orderFrontRegardless() }
    func hide() { panel.orderOut(nil) }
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
            ? min(580, model.fontSize * 6 + (model.showNext ? 185 : 95))
            : min(440, model.fontSize * 5 + (model.showNext ? 120 : 65))
        let size = NSSize(width: max(300, width), height: height)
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

struct OverlayView: View {
    @ObservedObject var model: PrompterModel
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                RoundedRectangle(cornerRadius: 22).fill(.black.opacity(model.shade))
                if let cue = model.currentCue {
                    let parts = cue.split(at: model.position)
                    VStack(spacing: 12) {
                        (Text(parts.read).foregroundColor(.white.opacity(0.38)) + Text(parts.unread).foregroundColor(.white))
                            .font(.system(size: model.fontSize, weight: .semibold))
                            .multilineTextAlignment(.center)
                            .lineSpacing(8)
                            .fixedSize(horizontal: false, vertical: true)
                            .shadow(color: .black.opacity(0.95), radius: 3, y: 2)
                            .shadow(color: .black.opacity(0.8), radius: 10)
                        if model.displaysPinyin, let pinyin = cue.pinyin {
                            Text(pinyin)
                                .font(.system(size: max(16, model.fontSize * 0.52), weight: .medium))
                                .foregroundStyle(.white.opacity(0.92))
                                .multilineTextAlignment(.center).lineSpacing(4)
                                .fixedSize(horizontal: false, vertical: true)
                                .shadow(color: .black, radius: 4, y: 1)
                                .accessibilityLabel("한어병음: \(pinyin)")
                        }
                    }
                    .padding(.horizontal, 30)
                    .frame(width: geometry.size.width)
                    .position(x: geometry.size.width / 2, y: geometry.size.height * (model.displaysPinyin && model.showNext ? 0.44 : 0.5))
                    if model.showNext, let next = model.nextCue, !model.isFinished {
                        VStack(spacing: 6) {
                            Text(next.text).font(.system(size: model.fontSize * 0.48, weight: .medium))
                                .foregroundStyle(.white.opacity(0.62)).multilineTextAlignment(.center)
                                .lineLimit(2).shadow(color: .black, radius: 3, y: 1)
                            if model.displaysPinyin, let pinyin = next.pinyin {
                                Text(pinyin)
                                    .font(.system(size: max(13, model.fontSize * 0.36), weight: .medium))
                                    .foregroundStyle(.white.opacity(0.62))
                                    .multilineTextAlignment(.center).lineSpacing(3)
                                    .lineLimit(3).minimumScaleFactor(0.75)
                                    .shadow(color: .black, radius: 3, y: 1)
                                    .accessibilityLabel("다음 문장 한어병음: \(pinyin)")
                            }
                        }
                        .padding(.horizontal, 32)
                        .frame(width: geometry.size.width)
                        .position(x: geometry.size.width / 2, y: geometry.size.height * (model.displaysPinyin ? 0.84 : 0.86))
                    }
                } else {
                    Text("대본을 붙여 넣어 주세요").foregroundStyle(.white).font(.title2)
                }
                VStack {
                    HStack(spacing: 7) {
                        Circle().fill(model.speech.isListening ? Color(red: 0.7, green: 0.85, blue: 0.65) : .white.opacity(0.45)).frame(width: 6, height: 6)
                        Text(model.isFinished ? "완료" : model.speech.isListening ? "듣는 중" : "준비")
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
        .animation(.easeOut(duration: 0.15), value: model.currentIndex)
    }
}
