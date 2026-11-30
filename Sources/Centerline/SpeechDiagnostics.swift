import AppKit
import AVFoundation
import Foundation
import Speech
import PrompterCore

@MainActor
enum SpeechDiagnostics {
    private static var window: NSWindow?
    static func runIfRequested() -> Bool {
        let args = CommandLine.arguments
        guard let index = args.firstIndex(of: "--check-speech-file") else { return false }
        guard args.count >= index + 4,
              let language = ScriptLanguage(rawValue: args[index + 1]) else {
            print("Usage: --check-speech-file locale audio-file script-file [rotation-seconds]")
            exit(2)
        }
        // Capture evidence without LaunchServices stdout redirection.
        freopen(args[index + 3] + ".jsonl", "w", stdout)
        print("START silent file recognition auth=\(SFSpeechRecognizer.authorizationStatus().rawValue) bundle=\(Bundle.main.bundleIdentifier ?? "unknown")"); fflush(stdout)
        let panel = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 420, height: 130), styleMask: [.titled], backing: .buffered, defer: false)
        panel.title = "Centerline · 무음 음성 인식 검사"
        let label = NSTextField(wrappingLabelWithString: "스피커와 마이크를 사용하지 않습니다.\nmacOS 음성 인식 허용 후 자동으로 검사합니다.")
        label.frame = NSRect(x: 24, y: 32, width: 372, height: 60)
        panel.contentView?.addSubview(label)
        panel.center()
        panel.makeKeyAndOrderFront(nil)
        window = panel
        Task { @MainActor in
            do {
                let audioURL = URL(fileURLWithPath: args[index + 2])
                let script = try String(contentsOfFile: args[index + 3], encoding: .utf8)
                let document = ScriptDocument(script, language: language)
                var follower = SpeechFollower(document: document)
                let file = try AVAudioFile(forReading: audioURL)
                let duration = Double(file.length) / file.processingFormat.sampleRate
                let service = SpeechService()
                var started = ProcessInfo.processInfo.systemUptime
                var boundaries = 0
                var updates = 0
                service.onBoundary = { follower.beginUtterance(); boundaries += 1 }
                service.onTranscript = { text in
                    updates += 1
                    let before = follower.position
                    let position = follower.consume(text)
                    let event: [String: Any] = ["seconds": ProcessInfo.processInfo.systemUptime - started,
                                              "text": text, "position": position, "advanced": position - before,
                                              "boundary": boundaries]
                    if let json = try? JSONSerialization.data(withJSONObject: event, options: [.sortedKeys]),
                       let line = String(data: json, encoding: .utf8) { print(line); fflush(stdout) }
                }
                let rotation = args.count > index + 4 ? Double(args[index + 4]) ?? 50 : 50
                try await service.startFileCheck(language: language, url: audioURL, context: document.cues.map(\.text), rotationInterval: rotation)
                started = ProcessInfo.processInfo.systemUptime
                while service.isListening, follower.position < document.characters.count,
                      ProcessInfo.processInfo.systemUptime - started < duration + 12 {
                    try await Task.sleep(nanoseconds: 100_000_000)
                }
                print("RESULT language=\(language.rawValue) position=\(follower.position)/\(document.characters.count) updates=\(updates) tasks=\(boundaries) route=\(service.route) elapsed=\(ProcessInfo.processInfo.systemUptime - started) status=\(service.status)")
                service.stop()
                exit(follower.position == document.characters.count ? 0 : 1)
            } catch { print("ERROR \(error)"); exit(2) }
        }
        return true
    }
}
