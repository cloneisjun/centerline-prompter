import AVFoundation
import Speech
import SwiftUI
import PrompterCore
import OSLog

@MainActor
final class SpeechService: ObservableObject {
    @Published private(set) var isListening = false
    @Published private(set) var isStarting = false
    @Published private(set) var status = "Prepare your script"
    @Published private(set) var transcript = ""
    @Published private(set) var level: Double = 0
    @Published private(set) var route = "On-device · Offline"
    @Published private(set) var actionRequired: SpeechFailure?
    var onTranscript: ((String) -> Void)?
    var onBoundary: (() -> Void)?

    private let engine = AVAudioEngine()
    private let relay = SpeechAudioRelay()
    private var localSession: LocalSpeechSession?
    private var retryTask: Task<Void, Never>?
    private var fileTask: Task<Void, Never>?
    private var monitor: Timer?
    private var engineObserver: NSObjectProtocol?
    private var tapInstalled = false
    private var generation = UUID()
    private var recognitionID = UUID()
    private var language = ScriptLanguage.korean
    private var context: [String] = []
    private var failures = 0
    private var lastAudioAt = ProcessInfo.processInfo.systemUptime
    private var lastResultAt = ProcessInfo.processInfo.systemUptime
    private var voicedDuration: Double = 0
    private var fileMode = false
    private let logger = Logger(subsystem: "dev.hyeongjun.centerline", category: "speech")

    func capability(for language: ScriptLanguage) -> String {
        "\(language.title) · Apple on-device model · Continuous offline recognition"
    }

    func start(language: ScriptLanguage, context: [String]) async {
        guard !isListening, !isStarting else { return }
        generation = UUID()
        let token = generation
        self.language = language; self.context = context
        isStarting = true; fileMode = false; failures = 0
        status = "Checking microphone permission…"
        let microphone = await AVCaptureDevice.requestAccess(for: .audio)
        guard token == generation else { return }
        guard microphone else {
            isStarting = false
            status = "Microphone permission is required. Enable it in System Settings → Privacy & Security → Microphone."
            return
        }
        do {
            try await prepareRecognition(token: token)
            guard token == generation else { return }
            isListening = true
            try connectMicrophone()
            isStarting = false
            status = "Listening · Continuous on-device recognition"
            let observer = NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main) { [weak self] _ in
                Task { @MainActor in
                    guard let self, self.isListening, self.generation == token else { return }
                    self.reconnectMicrophone()
                }
            }
            engineObserver = observer
            startMonitor()
        } catch {
            guard token == generation else { return }
            stop(message: "Could not prepare on-device speech recognition: \(error.localizedDescription)")
        }
    }

    private func prepareRecognition(token: UUID) async throws {
        recognitionID = UUID()
        let identifier = recognitionID
        localSession?.cancel(); localSession = nil
        let session = try await LocalSpeechSession.prepare(language: language, context: context,
            status: { [weak self] message in
                Task { @MainActor in
                    guard let self, self.generation == token, self.recognitionID == identifier else { return }
                    self.status = message
                }
            }, result: { [weak self] text in
                Task { @MainActor in
                    guard let self, self.generation == token, self.recognitionID == identifier, self.isListening else { return }
                    self.lastResultAt = ProcessInfo.processInfo.systemUptime
                    self.voicedDuration = 0
                    self.failures = 0
                    self.transcript = text
                    self.status = "Listening · Continuous on-device recognition"
                    self.onTranscript?(text)
                }
            }, failure: { [weak self] error in
                Task { @MainActor in
                    guard let self, self.generation == token, self.recognitionID == identifier, self.isListening else { return }
                    self.logger.error("Local analyzer failed: \(error.localizedDescription, privacy: .public)")
                    self.recoverRecognition()
                }
            })
        guard token == generation, identifier == recognitionID else { session.cancel(); throw CancellationError() }
        localSession = session
        onBoundary?()
        lastResultAt = ProcessInfo.processInfo.systemUptime
        voicedDuration = 0
        relay.connect { [weak session] in session?.append($0) }
    }

    private func connectMicrophone() throws {
        engine.stop()
        if tapInstalled { engine.inputNode.removeTap(onBus: 0); tapInstalled = false }
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else {
            throw NSError(domain: "CenterlineMicrophone", code: 1, userInfo: [NSLocalizedDescriptionKey: "Please check your microphone input device."])
        }
        let relay = self.relay
        let token = generation
        var bufferCount = 0
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            relay.append(buffer)
            bufferCount += 1
            guard bufferCount % 5 == 0, let samples = buffer.floatChannelData?[0], buffer.frameLength > 0 else { return }
            var sum: Float = 0
            for i in 0..<Int(buffer.frameLength) { sum += samples[i] * samples[i] }
            let rms = sqrt(sum / Float(buffer.frameLength))
            let meter = min(1, max(0, (Double(20 * log10(max(rms, 0.00001))) + 55) / 50))
            let duration = Double(buffer.frameLength) * 5 / buffer.format.sampleRate
            Task { @MainActor in
                guard let self, self.isListening, self.generation == token else { return }
                self.level = meter
                self.lastAudioAt = ProcessInfo.processInfo.systemUptime
                if meter > 0.3 { self.voicedDuration += duration }
            }
        }
        tapInstalled = true
        engine.prepare()
        try engine.start()
        lastAudioAt = ProcessInfo.processInfo.systemUptime
    }

    private func startMonitor() {
        monitor?.invalidate()
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.isListening, !self.fileMode, self.retryTask == nil else { return }
                let now = ProcessInfo.processInfo.systemUptime
                if now - self.lastAudioAt > 3 { self.reconnectMicrophone() }
                else if now - self.lastResultAt > 10, self.voicedDuration > 5 { self.recoverRecognition() }
            }
        }
        monitor = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func reconnectMicrophone() {
        guard isListening, !fileMode else { return }
        do { try connectMicrophone(); status = "Microphone reconnected · Keep reading" }
        catch { status = "Reconnecting the microphone… Please check your input device." }
    }

    private func recoverRecognition() {
        guard isListening, retryTask == nil else { return }
        recognitionID = UUID()
        relay.hold()
        localSession?.cancel(); localSession = nil
        failures += 1
        let delay = min(2, 0.2 * Double(failures))
        let token = generation
        status = "Recovering on-device recognition · Your reading position is saved"
        retryTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            guard !Task.isCancelled, let self, self.generation == token, self.isListening else { return }
            do {
                try await self.prepareRecognition(token: token)
                guard self.generation == token else { return }
                self.retryTask = nil
                self.status = "On-device recognition restored · Keep reading"
            } catch {
                guard self.generation == token else { return }
                self.retryTask = nil
                self.recoverRecognition()
            }
        }
    }

    /// Feeds a file directly to the same local analyzer, without microphone or speaker access.
    func startFileCheck(language: ScriptLanguage, url: URL, context: [String], rotationInterval: TimeInterval) async throws {
        generation = UUID()
        let token = generation
        self.language = language; self.context = context
        isStarting = true; fileMode = true; failures = 0
        let file = try AVAudioFile(forReading: url)
        try await prepareRecognition(token: token)
        isStarting = false; isListening = true
        let relay = self.relay
        fileTask = Task { [weak self] in
            do {
                let start = ProcessInfo.processInfo.systemUptime
                var injectedRecovery = false
                while !Task.isCancelled, file.framePosition < file.length {
                    guard let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: 1024) else { break }
                    try file.read(into: buffer)
                    relay.append(buffer)
                    // Only diagnostic runs explicitly requesting <50s inject a recovery.
                    if rotationInterval < 50, !injectedRecovery,
                       ProcessInfo.processInfo.systemUptime - start > rotationInterval {
                        injectedRecovery = true
                        self?.recoverRecognition()
                    }
                    let deadline = start + Double(file.framePosition) / file.processingFormat.sampleRate
                    let remaining = deadline - ProcessInfo.processInfo.systemUptime
                    if remaining > 0 { try await Task.sleep(nanoseconds: UInt64(remaining * 1_000_000_000)) }
                }
                guard !Task.isCancelled else { return }
                self?.localSession?.finishInput()
            } catch { if !Task.isCancelled { self?.stop(message: error.localizedDescription) } }
        }
    }

    func resetRecognitionContext() {
        if isListening { relay.clear(); relay.hold(); recoverRecognition() } else { onBoundary?() }
    }

    func stop(message: String = "Paused · Resume from here") {
        generation = UUID(); recognitionID = UUID()
        retryTask?.cancel(); retryTask = nil
        fileTask?.cancel(); fileTask = nil
        monitor?.invalidate(); monitor = nil
        if let engineObserver { NotificationCenter.default.removeObserver(engineObserver) }
        engineObserver = nil
        engine.stop()
        if tapInstalled { engine.inputNode.removeTap(onBus: 0); tapInstalled = false }
        relay.clear()
        localSession?.cancel(); localSession = nil
        isListening = false; isStarting = false; level = 0
        actionRequired = nil
        status = message
    }
}
