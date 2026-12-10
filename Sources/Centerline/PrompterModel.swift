import AppKit
import Combine
import PrompterCore
import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class PrompterModel: ObservableObject {
    /// A short, non-blocking message shown above the script instead of a modal alert.
    struct Notice: Identifiable {
        enum Kind { case info, warning }
        let id = UUID()
        let kind: Kind
        let message: String
        var actionTitle: String?
        var action: (() -> Void)?
    }
    enum EditorMode: Hashable { case edit, cues }

    let speech = SpeechService()
    @Published var script: String { didSet { scriptChanged() } }
    /// The language used for recognition: a manual correction, else the detected one.
    @Published private(set) var language: ScriptLanguage
    @Published private(set) var detectedLanguage: ScriptLanguage?
    @Published private(set) var languageOverride: ScriptLanguage?
    @Published var showReadingGuide: Bool { didSet { defaults.set(showReadingGuide, forKey: "showPinyin") } }
    @Published var preserveChineseCharacters: Bool {
        didSet { defaults.set(preserveChineseCharacters, forKey: "preserveChineseCharacters"); rebuildPresentation() }
    }
    @Published var chineseReadingStyle: ChineseReadingStyle {
        didSet { defaults.set(chineseReadingStyle.rawValue, forKey: "chineseReadingStyle"); rebuildPresentation() }
    }
    @Published var fontSize: Double { didSet { defaults.set(fontSize, forKey: "fontSize") } }
    @Published var shade: Double { didSet { defaults.set(shade, forKey: "shade") } }
    @Published var overlayWidth: Double { didSet { defaults.set(overlayWidth, forKey: "overlayWidth") } }
    @Published var verticalOffset: Double { didSet { defaults.set(verticalOffset, forKey: "verticalOffset") } }
    @Published var clickThrough = true
    @Published var followPhotoBooth = true
    @Published var showNext = true
    @Published var overlayVisible = false
    @Published var editorMode = EditorMode.edit
    @Published private(set) var document: ScriptDocument
    @Published private(set) var position = 0
    @Published private(set) var photoBoothRunning = false
    @Published var notice: Notice?
    @Published var choosingLanguage = false
    /// Offset when a drag in the editor preview began; not shown, so not published.
    var previewDragStart: Double?
    /// Global shortcut ids that another app already owns.
    @Published var unavailableShortcuts: Set<UInt32> = []
    var overlay: OverlayController?
    var showEditor: (() -> Void)?
    private var follower: SpeechFollower
    private var subscriptions = Set<AnyCancellable>()
    private let defaults: UserDefaults
    private let scriptURL: URL
    private var lastVisualWidth = 78
    private var overrideBase: ScriptLanguage?
    private var noticeTask: Task<Void, Never>?

    init(storage: URL? = nil, defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let folder = storage ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Centerline", isDirectory: true)
        scriptURL = folder.appendingPathComponent("draft.txt")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let saved = ScriptLanguage.restoring(defaults.string(forKey: "language"))
        let text = (try? String(contentsOf: scriptURL, encoding: .utf8)) ?? saved.sample
        let detected = ScriptLanguage.detect(in: text)
        let override = defaults.string(forKey: "languageOverride").flatMap(ScriptLanguage.init(rawValue:))
        let base = defaults.string(forKey: "languageOverrideBase").flatMap(ScriptLanguage.init(rawValue:))
        let keepsOverride = override != nil && (detected == nil || detected == base)
        let language = (keepsOverride ? override : nil) ?? detected ?? saved
        script = text
        self.language = language
        detectedLanguage = detected
        languageOverride = keepsOverride ? override : nil
        overrideBase = keepsOverride ? base : nil
        let preserveCharacters = defaults.bool(forKey: "preserveChineseCharacters")
        let readingStyle = defaults.string(forKey: "chineseReadingStyle").flatMap(ChineseReadingStyle.init(rawValue:)) ?? .pinyin
        preserveChineseCharacters = preserveCharacters
        chineseReadingStyle = readingStyle
        let initialDocument = ScriptDocument(text, language: language,
                                             preserveChineseCharacters: preserveCharacters, chineseReadingStyle: readingStyle)
        document = initialDocument
        follower = SpeechFollower(document: initialDocument)
        fontSize = min(64, max(24, defaults.object(forKey: "fontSize") as? Double ?? 38))
        shade = min(0.75, max(0, defaults.object(forKey: "shade") as? Double ?? 0.20))
        overlayWidth = min(1000, max(360, defaults.object(forKey: "overlayWidth") as? Double ?? 680))
        verticalOffset = min(300, max(-300, defaults.double(forKey: "verticalOffset")))
        showReadingGuide = defaults.object(forKey: "showPinyin") as? Bool ?? true
        speech.onBoundary = { [weak self] in self?.follower.beginUtterance() }
        speech.onTranscript = { [weak self] text in
            guard let self else { return }
            self.position = self.follower.consume(text)
            if self.isFinished { self.speech.stop(message: "Finished · Well done", phase: .finished) }
        }
        speech.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &subscriptions)
        let workspace = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification] {
            workspace.publisher(for: name).receive(on: RunLoop.main)
                .sink { [weak self] _ in MainActor.assumeIsolated { self?.refreshPhotoBooth() } }
                .store(in: &subscriptions)
        }
        refreshPhotoBooth()
        persistLanguage()
    }

    var currentIndex: Int { document.cueIndex(at: position) }
    var currentCue: ScriptCue? { document.cues.isEmpty ? nil : document.cues[currentIndex] }
    var nextCue: ScriptCue? { document.cues.indices.contains(currentIndex + 1) ? document.cues[currentIndex + 1] : nil }
    var isFinished: Bool { !document.characters.isEmpty && position >= document.characters.count }
    var progress: Double { document.characters.isEmpty ? 0 : Double(position) / Double(document.characters.count) }
    var displaysReadingGuide: Bool { language == .chinese && showReadingGuide }
    var isLanguageAutomatic: Bool { languageOverride == nil }

    /// Rough speaking time at a relaxed on-camera pace.
    var estimatedSeconds: Int {
        let perMinute: Double
        switch language {
        case .english: perMinute = 700  // letters, about 150 words
        case .korean: perMinute = 280
        case .japanese: perMinute = 330
        case .chinese: perMinute = 230
        }
        return Int((Double(document.characters.count) / perMinute * 60).rounded())
    }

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
            speech.stop(message: "Finished · Well done", phase: .finished)
        }
    }

    func previous() { seek(index: isFinished ? currentIndex : currentIndex - 1) }
    func reflow(width: Double) {
        let visualWidth = max(16, Int((width - 60) / fontSize * (displaysReadingGuide ? 3.5 : 5)))
        guard visualWidth != lastVisualWidth else { return }
        lastVisualWidth = visualWidth
        document = ScriptDocument(String(script.prefix(50_000)), visualWidth: visualWidth, language: language,
                                  preserveChineseCharacters: preserveChineseCharacters, chineseReadingStyle: chineseReadingStyle)
        follower.updateDocumentLayout(document)
    }
    func setOverlay(_ visible: Bool) {
        overlayVisible = visible
        if visible { overlay?.show() } else { overlay?.hide(); speech.stop() }
    }

    /// Following snaps the prompter to Photo Booth and lets clicks through;
    /// free placement unlocks it so it can be dragged right away.
    func setFollowPhotoBooth(_ follow: Bool) {
        followPhotoBooth = follow
        clickThrough = follow
        if overlayVisible { overlay?.show() } else { setOverlay(true) }
    }

    func recenter() {
        verticalOffset = 0
        overlay?.center()
    }

    /// Corrects a misdetected language. Choosing the detected one returns to automatic.
    func chooseLanguage(_ choice: ScriptLanguage?) {
        let override = choice == detectedLanguage ? nil : choice
        guard override != languageOverride else { return }
        languageOverride = override
        overrideBase = override == nil ? nil : detectedLanguage
        applyLanguage(override ?? detectedLanguage ?? language, message: "Language set to \((override ?? detectedLanguage ?? language).title)")
    }

    func openPhotoBooth() {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.PhotoBooth") else {
            show(.warning, "Photo Booth could not be found on this Mac."); return
        }
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration()) { [weak self] _, error in
            DispatchQueue.main.async {
                guard let self else { return }
                if let error { self.show(.warning, error.localizedDescription) }
                else { self.refreshPhotoBooth(); self.setFollowPhotoBooth(true) }
            }
        }
    }

    func loadSample(_ language: ScriptLanguage) {
        replaceScript(with: language.sample, message: "\(language.title) sample loaded")
    }

    func importScript() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.plainText, .utf8PlainText, UTType(filenameExtension: "md") ?? .plainText]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        load(url)
    }

    /// Loads a dropped or chosen UTF-8 text file in place of the current script.
    @discardableResult
    func load(_ url: URL) -> Bool {
        do {
            let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
            guard (attributes[.size] as? Int ?? 0) <= 300_000 else {
                show(.warning, "\(url.lastPathComponent) is over 300 KB. Split it into smaller files."); return false
            }
            replaceScript(with: try String(contentsOf: url, encoding: .utf8), message: "Imported \(url.lastPathComponent)")
            return true
        } catch {
            show(.warning, "\(url.lastPathComponent) is not a UTF-8 text file.")
            return false
        }
    }

    func exportScript() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.plainText]
        panel.nameFieldStringValue = "script.txt"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try script.write(to: url, atomically: true, encoding: .utf8)
            show(.info, "Saved \(url.lastPathComponent)")
        } catch { show(.warning, error.localizedDescription) }
    }

    func show(_ kind: Notice.Kind, _ message: String, actionTitle: String? = nil, action: (() -> Void)? = nil) {
        notice = Notice(kind: kind, message: message, actionTitle: actionTitle, action: action)
        noticeTask?.cancel()
        let id = notice?.id
        let seconds: UInt64 = kind == .info ? 6 : 12
        noticeTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: seconds * 1_000_000_000)
            guard !Task.isCancelled, let self, self.notice?.id == id else { return }
            withAnimation { self.notice = nil }
        }
    }

    /// Replaces the whole script and offers a one-click undo instead of a confirmation dialog.
    private func replaceScript(with text: String, message: String) {
        let previous = script
        script = text
        guard previous != text, !previous.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            show(.info, message); return
        }
        show(.info, message, actionTitle: "Undo") { [weak self] in
            self?.script = previous
            self?.notice = nil
        }
    }

    private func refreshPhotoBooth() {
        photoBoothRunning = !NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.PhotoBooth").isEmpty
    }

    private func scriptChanged() {
        let detected = ScriptLanguage.detect(in: script)
        // A script in another language (pasted, imported, or a sample) clears a manual correction.
        if let detected, languageOverride != nil, detected != overrideBase {
            languageOverride = nil
            overrideBase = nil
        }
        if let detected { detectedLanguage = detected }
        else if script.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { detectedLanguage = nil }
        let resolved = languageOverride ?? detected ?? language
        if resolved != language {
            applyLanguage(resolved, message: "\(resolved.title) detected · Starts from the top")
        } else {
            rebuild(message: "Script updated · Starts from the top")
        }
        saveScript()
    }

    private func applyLanguage(_ resolved: ScriptLanguage, message: String) {
        language = resolved
        persistLanguage()
        rebuild(message: message)
    }

    private func persistLanguage() {
        defaults.set(language.rawValue, forKey: "language")
        defaults.set(languageOverride?.rawValue, forKey: "languageOverride")
        defaults.set(overrideBase?.rawValue, forKey: "languageOverrideBase")
    }

    private func rebuildPresentation() {
        document = ScriptDocument(String(script.prefix(50_000)), visualWidth: lastVisualWidth, language: language,
                                  preserveChineseCharacters: preserveChineseCharacters, chineseReadingStyle: chineseReadingStyle)
        follower.updateDocumentLayout(document)
    }

    private func rebuild(message: String) {
        speech.stop(message: message, phase: .ready)
        document = ScriptDocument(String(script.prefix(50_000)), visualWidth: lastVisualWidth, language: language,
                                  preserveChineseCharacters: preserveChineseCharacters, chineseReadingStyle: chineseReadingStyle)
        follower = SpeechFollower(document: document)
        position = 0
        if script.count > 50_000, notice?.message.hasPrefix("Only the first") != true {
            show(.warning, "Only the first 50,000 characters are shown. Split longer scripts into smaller files.")
        }
    }

    private func saveScript() {
        do { try script.write(to: scriptURL, atomically: true, encoding: .utf8) }
        catch { show(.warning, "Could not save the draft automatically: \(error.localizedDescription)") }
    }
}
