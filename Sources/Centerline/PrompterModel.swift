import AppKit
import Combine
import PrompterCore
import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class PrompterModel: ObservableObject {
    let speech = SpeechService()
    @Published var script: String { didSet { rebuild(); saveScript() } }
    @Published var language: ScriptLanguage { didSet { defaults.set(language.rawValue, forKey: "language"); rebuild() } }
    @Published var showPinyin: Bool { didSet { defaults.set(showPinyin, forKey: "showPinyin") } }
    @Published var fontSize: Double { didSet { defaults.set(fontSize, forKey: "fontSize") } }
    @Published var shade: Double { didSet { defaults.set(shade, forKey: "shade") } }
    @Published var overlayWidth: Double { didSet { defaults.set(overlayWidth, forKey: "overlayWidth") } }
    @Published var verticalOffset: Double { didSet { defaults.set(verticalOffset, forKey: "verticalOffset") } }
    @Published var clickThrough = true
    @Published var followPhotoBooth = true
    @Published var showNext = true
    @Published var overlayVisible = false
    @Published var previewCues = false
    @Published var confirmSample = false
    @Published private(set) var document: ScriptDocument
    @Published private(set) var position = 0
    @Published var placement = "Screen center"
    @Published var fileError: String?
    var overlay: OverlayController?
    var showEditor: (() -> Void)?
    private var follower: SpeechFollower
    private var subscriptions = Set<AnyCancellable>()
    private let defaults = UserDefaults.standard
    private let scriptURL: URL
    private var lastVisualWidth = 78

    init() {
        let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Centerline", isDirectory: true)
        scriptURL = folder.appendingPathComponent("draft.txt")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let language = ScriptLanguage.restoring(UserDefaults.standard.string(forKey: "language"))
        self.language = language
        let text = (try? String(contentsOf: scriptURL, encoding: .utf8)) ?? language.sample
        script = text
        let initialDocument = ScriptDocument(text, language: language)
        document = initialDocument
        follower = SpeechFollower(document: initialDocument)
        fontSize = min(64, max(24, defaults.object(forKey: "fontSize") as? Double ?? 38))
        shade = min(0.75, max(0, defaults.object(forKey: "shade") as? Double ?? 0.20))
        overlayWidth = min(1000, max(360, defaults.object(forKey: "overlayWidth") as? Double ?? 680))
        verticalOffset = min(300, max(-300, defaults.double(forKey: "verticalOffset")))
        showPinyin = defaults.object(forKey: "showPinyin") as? Bool ?? true
        speech.onBoundary = { [weak self] in self?.follower.beginUtterance() }
        speech.onTranscript = { [weak self] text in
            guard let self else { return }
            self.position = self.follower.consume(text)
            if self.isFinished { self.speech.stop(message: "Finished reading · Well done") }
        }
        speech.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &subscriptions)
    }

    var currentIndex: Int { document.cueIndex(at: position) }
    var currentCue: ScriptCue? { document.cues.isEmpty ? nil : document.cues[currentIndex] }
    var nextCue: ScriptCue? { document.cues.indices.contains(currentIndex + 1) ? document.cues[currentIndex + 1] : nil }
    var isFinished: Bool { !document.characters.isEmpty && position >= document.characters.count }
    var progress: Double { document.characters.isEmpty ? 0 : Double(position) / Double(document.characters.count) }
    var displaysPinyin: Bool { language == .chinese && showPinyin }

    func toggleListening() {
        if speech.isListening || speech.isStarting { speech.stop(); return }
        guard !document.cues.isEmpty else { return }
        if isFinished { seek(index: 0) }
        setOverlay(true)
        Task { await speech.start(language: language, context: document.cues.map(\.text)) }
    }

    func seek(index: Int) {
        guard !document.cues.isEmpty else { return }
        position = document.cues[min(max(0, index), document.cues.count - 1)].start
        follower.seek(to: position)
        speech.resetRecognitionContext()
    }

    func next() {
        if currentIndex + 1 < document.cues.count { seek(index: currentIndex + 1) }
        else if !document.cues.isEmpty {
            position = document.characters.count
            follower.seek(to: position)
            speech.stop(message: "Finished reading · Well done")
        }
    }

    func previous() { seek(index: isFinished ? currentIndex : currentIndex - 1) }
    func reflow(width: Double) {
        let visualWidth = max(16, Int((width - 60) / fontSize * (displaysPinyin ? 3.5 : 5)))
        guard visualWidth != lastVisualWidth else { return }
        lastVisualWidth = visualWidth
        document = ScriptDocument(String(script.prefix(50_000)), visualWidth: visualWidth, language: language)
        follower.updateDocumentLayout(document)
    }
    func setOverlay(_ visible: Bool) {
        overlayVisible = visible
        if visible { overlay?.show() } else { overlay?.hide(); speech.stop() }
    }

    func openPhotoBooth() {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.PhotoBooth") else { fileError = "Photo Booth could not be found."; return }
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration()) { [weak self] _, error in
            DispatchQueue.main.async {
                if let error { self?.fileError = error.localizedDescription }
                else { self?.followPhotoBooth = true; self?.setOverlay(true) }
            }
        }
    }

    func importScript() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.plainText, .utf8PlainText, UTType(filenameExtension: "md") ?? .plainText]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
            guard (attributes[.size] as? Int ?? 0) <= 300_000 else { fileError = "Choose a text file smaller than 300 KB."; return }
            script = try String(contentsOf: url, encoding: .utf8)
        } catch { fileError = "Could not open the UTF-8 text file: \(error.localizedDescription)" }
    }

    func exportScript() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.plainText]
        panel.nameFieldStringValue = "script.txt"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do { try script.write(to: url, atomically: true, encoding: .utf8) }
        catch { fileError = error.localizedDescription }
    }

    private func rebuild() {
        speech.stop(message: "Script updated · Ready from the beginning")
        document = ScriptDocument(String(script.prefix(50_000)), visualWidth: lastVisualWidth, language: language)
        follower = SpeechFollower(document: document)
        position = 0
        if script.count > 50_000 { fileError = "Only the first 50,000 characters are displayed. Please split your script into smaller files." }
    }

    private func saveScript() {
        do { try script.write(to: scriptURL, atomically: true, encoding: .utf8) }
        catch { fileError = "Could not save the script automatically: \(error.localizedDescription)" }
    }
}
