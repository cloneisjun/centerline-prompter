import AVFoundation
import Foundation
import PrompterCore

@main
struct LocalSpeechChecks {
    @MainActor static func main() async {
        let args = CommandLine.arguments
        guard args.count >= 4, args[1] == "auto" || ScriptLanguage(rawValue: args[1]) != nil else {
            print("Usage: LocalSpeechChecks locale|auto audio-file script-file [recovery-seconds]"); exit(2)
        }
        do {
            let audio = URL(fileURLWithPath: args[2])
            let script = try String(contentsOfFile: args[3], encoding: .utf8)
            // "auto" picks the language from the script, as the app does.
            guard let language = ScriptLanguage(rawValue: args[1]) ?? ScriptLanguage.detect(in: script) else {
                print("ERROR no language detected in the script"); exit(2)
            }
            let document = ScriptDocument(script, language: language)
            var follower = SpeechFollower(document: document)
            let file = try AVAudioFile(forReading: audio)
            let duration = Double(file.length) / file.processingFormat.sampleRate
            let service = SpeechService()
            var boundaries = 0, updates = 0
            var started = ProcessInfo.processInfo.systemUptime
            var lastAdvance = 0.0, maxGap = 0.0
            service.onBoundary = { follower.beginUtterance(); boundaries += 1 }
            service.onTranscript = { text in
                updates += 1
                let before = follower.position
                let after = follower.consume(text)
                let elapsed = ProcessInfo.processInfo.systemUptime - started
                if after > before { maxGap = max(maxGap, elapsed - lastAdvance); lastAdvance = elapsed }
                let event: [String: Any] = ["seconds": elapsed, "position": after, "total": document.characters.count, "text": text, "tasks": boundaries]
                if let data = try? JSONSerialization.data(withJSONObject: event, options: .sortedKeys), let line = String(data: data, encoding: .utf8) { print(line); fflush(stdout) }
            }
            try await service.startFileCheck(language: language, url: audio, context: document.cues.map(\.text), rotationInterval: args.count > 4 ? Double(args[4]) ?? 50 : 50)
            started = ProcessInfo.processInfo.systemUptime
            while service.isListening, follower.position < document.characters.count, ProcessInfo.processInfo.systemUptime - started < duration + 12 {
                try await Task.sleep(nanoseconds: 100_000_000)
            }
            print("RESULT locale=\(language.rawValue) selection=\(args[1] == "auto" ? "detected" : "explicit") position=\(follower.position)/\(document.characters.count) updates=\(updates) tasks=\(boundaries) elapsed=\(ProcessInfo.processInfo.systemUptime - started) audioSeconds=\(duration) maxProgressGap=\(maxGap) route=\(service.route)")
            service.stop()
            exit(follower.position == document.characters.count ? 0 : 1)
        } catch { print("ERROR \(error)"); exit(2) }
    }
}
