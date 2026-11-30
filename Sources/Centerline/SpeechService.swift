import AVFoundation
import Speech
import SwiftUI
import PrompterCore
import OSLog

private final class AudioSink: @unchecked Sendable {
    private let lock = NSLock()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    func set(_ request: SFSpeechAudioBufferRecognitionRequest?) {
        lock.lock(); self.request = request; lock.unlock()
    }
    func append(_ buffer: AVAudioPCMBuffer) {
        lock.lock(); request?.append(buffer); lock.unlock()
    }
}

@MainActor
final class SpeechService: ObservableObject {
    @Published private(set) var isListening = false
    @Published private(set) var isStarting = false
    @Published private(set) var status = "대본을 준비해 주세요"
    @Published private(set) var transcript = ""
    @Published private(set) var level: Double = 0
    @Published private(set) var route = ""
    @Published private(set) var actionRequired: SpeechFailure?
    var onTranscript: ((String) -> Void)?
    var onBoundary: (() -> Void)?

    private let engine = AVAudioEngine()
    private let sink = AudioSink()
    private var recognizer: SFSpeechRecognizer?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var rotationTimer: Timer?
    private var retryTask: Task<Void, Never>?
    private var tapInstalled = false
    private var generation = UUID()
    private var taskID = UUID()
    private var failures = 0
    private var localOnly = false
    private var context: [String] = []
    private var engineObserver: NSObjectProtocol?
    private var capabilities: [ScriptLanguage: String] = [:]
    private let logger = Logger(subsystem: "dev.hyeongjun.centerline", category: "speech")

    func capability(for language: ScriptLanguage) -> String {
        if let cached = capabilities[language] { return cached }
        guard let service = SFSpeechRecognizer(locale: Locale(identifier: language.rawValue)) else { return "이 언어의 음성 인식을 사용할 수 없습니다" }
        if !service.isAvailable { return "현재 음성 인식을 사용할 수 없습니다. 네트워크와 시스템 설정을 확인하세요." }
        let result = service.supportsOnDeviceRecognition ? "이 Mac에서 기기 내 인식 가능" : "이 Mac에서는 Apple 서버 인식 필요 · 인터넷 연결 필요"
        capabilities[language] = result
        return result
    }

    func start(language: ScriptLanguage, onDeviceOnly: Bool, context: [String]) async {
        guard !isListening, !isStarting else { return }
        generation = UUID()
        let session = generation
        isStarting = true
        actionRequired = nil
        status = "마이크와 음성 인식 권한 확인 중…"
        let authorization = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0) }
        }
        guard generation == session else { return }
        guard authorization == .authorized else {
            isStarting = false
            status = "음성 인식 권한이 필요합니다. 시스템 설정 → 개인정보 보호 및 보안 → 음성 인식에서 허용하세요."
            return
        }
        let microphone = await AVCaptureDevice.requestAccess(for: .audio)
        guard generation == session else { return }
        guard microphone else {
            isStarting = false
            status = "마이크 권한이 필요합니다. 시스템 설정 → 개인정보 보호 및 보안 → 마이크에서 허용하세요."
            return
        }
        guard let service = SFSpeechRecognizer(locale: Locale(identifier: language.rawValue)), service.isAvailable else {
            isStarting = false
            status = "이 언어의 인식 서비스에 연결할 수 없습니다. 인터넷 연결을 확인하거나 수동으로 넘겨 주세요."
            return
        }
        guard !onDeviceOnly || service.supportsOnDeviceRecognition else {
            isStarting = false
            status = "이 언어의 기기 내 모델이 없습니다. ‘기기 내 인식만’ 옵션을 끄면 Apple 서버 인식을 사용할 수 있습니다."
            return
        }
        recognizer = service
        localOnly = service.supportsOnDeviceRecognition
        route = localOnly ? "기기 내 인식" : "Apple 서버 인식"
        self.context = Array(context.prefix(80))
        failures = 0
        transcript = ""
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else {
            isStarting = false
            status = "사용 가능한 마이크가 없습니다. 시스템 설정에서 입력 장치를 선택하세요."
            return
        }
        isListening = true
        beginRecognitionTask()
        let sink = self.sink
        var bufferCount = 0
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            sink.append(buffer)
            bufferCount += 1
            guard bufferCount % 5 == 0, let samples = buffer.floatChannelData?[0], buffer.frameLength > 0 else { return }
            var sum: Float = 0
            for i in 0..<Int(buffer.frameLength) { sum += samples[i] * samples[i] }
            let rms = sqrt(sum / Float(buffer.frameLength))
            let meter = min(1, max(0, (Double(20 * log10(max(rms, 0.00001))) + 55) / 50))
            DispatchQueue.main.async { if self?.isListening == true { self?.level = meter } }
        }
        tapInstalled = true
        do {
            engine.prepare()
            try engine.start()
            isStarting = false
            status = "듣고 있어요 · 읽은 만큼 따라갑니다"
            engineObserver = NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main) { [weak self] _ in
                Task { @MainActor in
                    guard let self, self.isListening, self.generation == session else { return }
                    self.stop(message: "마이크 장치가 변경되었습니다. ‘말하며 시작’을 다시 눌러 주세요.")
                }
            }
        } catch {
            stop(message: "마이크를 시작하지 못했습니다: \(error.localizedDescription)")
        }
    }

    func stop(message: String = "일시정지 · 여기서 다시 시작할 수 있어요") {
        generation = UUID()
        taskID = UUID()
        retryTask?.cancel(); retryTask = nil
        rotationTimer?.invalidate(); rotationTimer = nil
        if let engineObserver { NotificationCenter.default.removeObserver(engineObserver) }
        engineObserver = nil
        engine.stop()
        if tapInstalled { engine.inputNode.removeTap(onBus: 0); tapInstalled = false }
        sink.set(nil)
        request?.endAudio(); request = nil
        recognitionTask?.cancel(); recognitionTask = nil
        isListening = false; isStarting = false; level = 0
        actionRequired = nil
        status = message
    }

    func resetRecognitionContext() {
        if isListening { beginRecognitionTask() } else { onBoundary?() }
    }

    private func beginRecognitionTask() {
        guard isListening, let recognizer else { return }
        taskID = UUID()
        let identifier = taskID
        retryTask?.cancel(); retryTask = nil
        rotationTimer?.invalidate()
        sink.set(nil)
        recognitionTask?.cancel()
        request?.endAudio()
        onBoundary?()
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.requiresOnDeviceRecognition = localOnly
        request.taskHint = .dictation
        request.contextualStrings = context
        self.request = request
        recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
            DispatchQueue.main.async {
                guard let self, self.taskID == identifier, self.isListening else { return }
                if let result {
                    let text = result.bestTranscription.formattedString
                    self.transcript = text
                    self.status = "듣고 있어요 · 읽은 만큼 따라갑니다"
                    self.failures = 0
                    self.onTranscript?(text)
                }
                guard self.isListening, self.taskID == identifier else { return }
                if let error {
                    let failure = error as NSError
                    self.logger.error("Recognition failed: domain=\(failure.domain, privacy: .public) code=\(failure.code)")
                    if let action = SpeechFailure.requiringUserAction(error) {
                        self.stop(message: action.message)
                        self.actionRequired = action
                        return
                    }
                    self.failures += 1
                    if self.failures > 3 {
                        self.stop(message: "음성 인식이 중단되었습니다. 연결을 확인하고 다시 시작하세요. (\(failure.domain) \(failure.code))")
                    } else {
                        self.status = "음성 인식 재연결 중…"
                        self.scheduleRestart(after: Double(self.failures))
                    }
                } else if result?.isFinal == true {
                    self.scheduleRestart(after: 0.15)
                }
            }
        }
        sink.set(request)
        // Renew before the service's one-minute limit without stopping the microphone.
        rotationTimer = Timer.scheduledTimer(withTimeInterval: 50, repeats: false) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.taskID == identifier else { return }
                self.beginRecognitionTask()
            }
        }
    }

    private func scheduleRestart(after seconds: Double) {
        taskID = UUID()
        rotationTimer?.invalidate(); rotationTimer = nil
        let session = generation
        retryTask?.cancel()
        retryTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            guard !Task.isCancelled, let self, self.isListening, self.generation == session else { return }
            self.beginRecognitionTask()
        }
    }
}
