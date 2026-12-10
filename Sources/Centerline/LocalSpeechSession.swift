import AVFoundation
import Foundation
import Speech
import PrompterCore

/// One continuous on-device analyzer. There is no server fallback or timed rollover.
final class LocalSpeechSession: @unchecked Sendable {
    private let analyzer: SpeechAnalyzer
    private let continuation: AsyncStream<AVAudioPCMBuffer>.Continuation
    private var inputTask: Task<Void, Never>?
    private var resultTask: Task<Void, Never>?
    private let lock = NSLock()
    private var stopped = false

    private init(analyzer: SpeechAnalyzer, continuation: AsyncStream<AVAudioPCMBuffer>.Continuation) {
        self.analyzer = analyzer
        self.continuation = continuation
    }

    static func prepare(language: ScriptLanguage, context: [String],
                        status: @escaping @Sendable (String, Double?) -> Void,
                        result: @escaping @Sendable (String) -> Void,
                        failure: @escaping @Sendable (Error) -> Void) async throws -> LocalSpeechSession {
        guard SpeechTranscriber.isAvailable,
              let locale = await SpeechTranscriber.supportedLocale(equivalentTo: Locale(identifier: language.speechLocaleIdentifier)) else {
            throw NSError(domain: "CenterlineLocalSpeech", code: 1, userInfo: [NSLocalizedDescriptionKey: String(localized: "An on-device speech model for this language is not available on this Mac.")])
        }
        let transcriber = SpeechTranscriber(locale: locale, transcriptionOptions: [],
                                             reportingOptions: [.volatileResults, .fastResults], attributeOptions: [])
        if let installation = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) {
            let progressTask = Task {
                while !Task.isCancelled {
                    status(String(localized: "Downloading the \(language.localizedTitle) speech model"), installation.progress.fractionCompleted)
                    try? await Task.sleep(nanoseconds: 500_000_000)
                }
            }
            defer { progressTask.cancel() }
            try await installation.downloadAndInstall()
        }
        try Task.checkCancellation()
        status(String(localized: "Preparing speech recognition…"), nil)
        guard let format = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [transcriber]) else {
            throw NSError(domain: "CenterlineLocalSpeech", code: 2, userInfo: [NSLocalizedDescriptionKey: String(localized: "Could not prepare the audio input format.")])
        }
        let analyzer = SpeechAnalyzer(modules: [transcriber], options: .init(priority: .userInitiated, modelRetention: .processLifetime))
        let hints = AnalysisContext()
        hints.contextualStrings[.general] = Array(context.prefix(100))
        try await analyzer.setContext(hints)
        try await analyzer.prepareToAnalyze(in: format)
        try Task.checkCancellation()
        let (audio, continuation) = AsyncStream.makeStream(of: AVAudioPCMBuffer.self, bufferingPolicy: .bufferingNewest(400))
        let session = LocalSpeechSession(analyzer: analyzer, continuation: continuation)
        session.resultTask = Task {
            var timeline = SpeechTimeline()
            do {
                for try await update in transcriber.results {
                    try Task.checkCancellation()
                    let text = timeline.replace(start: update.range.start.seconds, end: update.range.end.seconds,
                                                text: String(update.text.characters))
                    result(text)
                }
            } catch { if !Task.isCancelled { failure(error) } }
        }
        session.inputTask = Task {
            let (inputs, inputBuilder) = AsyncStream.makeStream(of: AnalyzerInput.self)
            let conversion = Task {
                do {
                    let converter = PCMConverter(outputFormat: format)
                    for await buffer in audio {
                        try Task.checkCancellation()
                        if let converted = try converter.convert(buffer) { inputBuilder.yield(AnalyzerInput(buffer: converted)) }
                    }
                    if let tail = try converter.finish() { inputBuilder.yield(AnalyzerInput(buffer: tail)) }
                    inputBuilder.finish()
                } catch {
                    inputBuilder.finish()
                    if !Task.isCancelled { failure(error) }
                }
            }
            defer { conversion.cancel() }
            do {
                let last = try await analyzer.analyzeSequence(inputs)
                if let last, !Task.isCancelled { try await analyzer.finalizeAndFinish(through: last) }
            } catch { if !Task.isCancelled { failure(error) } }
        }
        return session
    }

    func append(_ source: AVAudioPCMBuffer) {
        lock.lock(); defer { lock.unlock() }
        guard !stopped, let copy = source.ownedCopy() else { return }
        continuation.yield(copy)
    }

    func finishInput() { continuation.finish() }

    func cancel() {
        lock.lock(); stopped = true; lock.unlock()
        continuation.finish()
        inputTask?.cancel(); resultTask?.cancel()
        Task { await analyzer.cancelAndFinishNow() }
    }
}

/// Resampling runs on the analyzer input task, never on the realtime microphone callback.
private final class PCMConverter {
    private let outputFormat: AVAudioFormat
    private var converter: AVAudioConverter?
    private var sourceFormat: AVAudioFormat?
    init(outputFormat: AVAudioFormat) { self.outputFormat = outputFormat }
    func convert(_ buffer: AVAudioPCMBuffer) throws -> AVAudioPCMBuffer? {
        if buffer.format == outputFormat { return buffer }
        if sourceFormat != buffer.format {
            sourceFormat = buffer.format
            converter = AVAudioConverter(from: buffer.format, to: outputFormat)
        }
        guard let converter,
              let converted = AVAudioPCMBuffer(pcmFormat: outputFormat,
                                               frameCapacity: AVAudioFrameCount(ceil(Double(buffer.frameLength) * outputFormat.sampleRate / buffer.format.sampleRate)) + 256) else {
            throw NSError(domain: "CenterlinePCM", code: 1)
        }
        var supplied = false
        var error: NSError?
        let state = converter.convert(to: converted, error: &error) { _, status in
            if supplied { status.pointee = .noDataNow; return nil }
            supplied = true
            status.pointee = .haveData
            return buffer
        }
        if let error { throw error }
        guard state != .error else { throw NSError(domain: "CenterlinePCM", code: 2) }
        return converted.frameLength > 0 ? converted : nil
    }
    func finish() throws -> AVAudioPCMBuffer? {
        guard let converter, let tail = AVAudioPCMBuffer(pcmFormat: outputFormat, frameCapacity: 2048) else { return nil }
        var error: NSError?
        _ = converter.convert(to: tail, error: &error) { _, status in status.pointee = .endOfStream; return nil }
        if let error { throw error }
        return tail.frameLength > 0 ? tail : nil
    }

}

extension AVAudioPCMBuffer {
    func ownedCopy() -> AVAudioPCMBuffer? {
        guard let copy = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameLength) else { return nil }
        copy.frameLength = frameLength
        let from = UnsafeMutableAudioBufferListPointer(mutableAudioBufferList)
        let to = UnsafeMutableAudioBufferListPointer(copy.mutableAudioBufferList)
        for index in from.indices {
            if let source = from[index].mData, let destination = to[index].mData {
                memcpy(destination, source, Int(from[index].mDataByteSize))
            }
        }
        return copy
    }
}
