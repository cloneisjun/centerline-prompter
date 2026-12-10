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
        panel.title = String(localized: "Centerline Prompter")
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
        controls.title = String(localized: "Centerline Prompter Speech Controls")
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
        let height = model.displaysReadingGuide
            ? min(720, model.fontSize * 8 + (model.showNext ? 220 : 95))
            : min(540, model.fontSize * 6 + (model.showNext ? 170 : 65))
        let size = NSSize(width: max(300, width), height: min(height, available.height - 32))
        model.reflow(width: size.width)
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

struct OverlayTransport: View {
    @ObservedObject var model: PrompterModel

    private var title: String {
        model.speech.isStarting ? String(localized: "Cancel Setup") : model.speech.isListening ? String(localized: "Pause")
            : model.isFinished ? String(localized: "Restart") : String(localized: "Start Reading")
    }

    private var icon: String {
        model.speech.isStarting ? "xmark" : model.speech.isListening ? "pause.fill" : model.isFinished ? "arrow.counterclockwise" : "play.fill"
    }

    var body: some View {
        Button(action: model.toggleListening) {
            HStack(spacing: 8) {
                Image(systemName: icon)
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
        .accessibilityLabel("Prompter \(title)")
        .help("Start / Pause Speech Tracking · ⌃⌥ Space")
    }
}

struct OverlayView: View {
    @ObservedObject var model: PrompterModel
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                RoundedRectangle(cornerRadius: 22).fill(.black.opacity(model.shade))
                if model.currentCue != nil {
                    ReadingSurface(cues: model.document.cues, position: model.position,
                                   fontSize: model.fontSize, showReadingGuide: model.displaysReadingGuide,
                                   showNext: model.showNext)
                } else {
                    VStack(spacing: 10) {
                        Image(systemName: "text.page").font(.system(size: 34, weight: .light))
                        Text("Paste your script to begin").font(.title2)
                    }.foregroundStyle(.white)
                }
                // The top band stays clear of the reading text, so status never covers a line.
                VStack {
                    HStack(spacing: 9) {
                        Spacer()
                        if !model.clickThrough {
                            Image(systemName: "arrow.up.and.down.and.arrow.left.and.right")
                                .font(.system(size: 12, weight: .semibold)).foregroundStyle(.white.opacity(0.85))
                                .accessibilityLabel("Unlocked, drag to move")
                        }
                        if model.speech.phase != .ready && model.speech.phase != .paused {
                            SpeechStateIcon(phase: model.speech.phase, tint: Color(red: 0.7, green: 0.85, blue: 0.65), size: 12)
                        }
                        ZStack(alignment: .leading) {
                            Capsule().fill(.white.opacity(0.2))
                            Capsule().fill(.white.opacity(0.8)).frame(width: 64 * model.progress)
                        }
                        .frame(width: 64, height: 4)
                        .animation(.easeOut(duration: 0.3), value: model.progress)
                        Text(verbatim: "\(model.document.cues.isEmpty ? 0 : model.currentIndex + 1) / \(model.document.cues.count)")
                            .font(.system(size: 11, weight: .medium, design: .monospaced)).foregroundStyle(.white.opacity(0.7))
                    }
                    Spacer()
                }.padding(17)
                if !model.clickThrough {
                    RoundedRectangle(cornerRadius: 22).strokeBorder(.white.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [5, 5]))
                }
            }
        }
    }
}
