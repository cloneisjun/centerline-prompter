import AppKit
import SwiftUI
import PrompterCore

@main
struct ChinesePresentationChecks {
    @MainActor static func main() throws {
        NSApplication.shared.setActivationPolicy(.prohibited)
        let suite = "CenterlineChineseChecks.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        let storage = FileManager.default.temporaryDirectory.appendingPathComponent(suite, isDirectory: true)
        try FileManager.default.createDirectory(at: storage, withIntermediateDirectories: true)
        let draft = storage.appendingPathComponent("draft.txt")
        defer {
            defaults.removePersistentDomain(forName: suite)
            try? FileManager.default.removeItem(at: storage)
        }
        func require(_ condition: Bool, _ message: String) {
            if !condition { print("FAIL \(message)"); exit(1) }
        }
        defaults.set("zh-CN", forKey: "language")
        defaults.set(false, forKey: "showPinyin")
        let text = "大家好，我是 Clone 的共同創辦人。\n我們正在打造能理解你的 AI 助手。\n讓每個人都能專注在真正重要的事情上。"
        try text.write(to: draft, atomically: true, encoding: .utf8)
        let model = PrompterModel(storage: storage, defaults: defaults)
        require(!model.showReadingGuide, "Legacy hidden-pinyin preference was lost")
        require(model.language == .chineseTraditional, "Traditional draft was not detected")
        require(model.language.readingStyle == .zhuyin, "Traditional did not map to Zhuyin")
        model.showReadingGuide = true
        model.seek(index: 1)
        let position = model.position
        model.reflow(width: 360)
        require(model.position == position, "Reflow reset reading progress")
        require(model.document.cues.map(\.text).joined().contains("創辦人"), "Original characters were lost")
        require(model.document.cues.allSatisfy { $0.reading?.unicodeScalars.contains { (0x3100...0x312F).contains($0.value) } == true }, "Missing Zhuyin")
        require(try String(contentsOf: draft, encoding: .utf8) == text, "Presentation modified the saved draft")
        let restored = PrompterModel(storage: storage, defaults: defaults)
        require(restored.language == .chineseTraditional && restored.showReadingGuide, "Preferences did not restore")
        require(restored.document.cues[0].reading?.contains("Clone") == true, "Latin name was transliterated")
        restored.chooseLanguage(.chinese)
        require(restored.document.cues[0].reading?.contains("dà jiā hǎo") == true, "Simplified switch did not map to Pinyin")
        require(restored.document.cues[0].text.contains("创办人"), "Simplified choice did not simplify display")
        require(PrompterModel(storage: storage, defaults: defaults).language == .chinese, "Manual variant did not persist")
        restored.chooseLanguage(nil)
        require(restored.language == .chineseTraditional, "Automatic detection did not restore Traditional")
        restored.chooseLanguage(.japanese)
        require(!restored.displaysReadingGuide && restored.document.cues.allSatisfy { $0.reading == nil }, "Chinese guides leaked into Japanese")
        restored.chooseLanguage(.chineseTraditional)
        restored.loadSample(.chinese)
        require(restored.language == .chinese && restored.language.readingStyle == .pinyin, "Simplified sample failed")
        restored.loadSample(.chineseTraditional)
        require(restored.language == .chineseTraditional && restored.document.cues[0].text.contains("高興"), "Traditional sample failed")
        restored.notice?.action?()
        require(restored.language == .chinese, "Undo did not restore Simplified")
        restored.script = text
        require(restored.language == .chineseTraditional, "Pasting Traditional failed")
        // Old independent notation settings must not override the language mapping.
        defaults.set("pinyin", forKey: "chineseReadingStyle")
        defaults.set(false, forKey: "preserveChineseCharacters")
        let migrated = PrompterModel(storage: storage, defaults: defaults)
        require(migrated.document.cues[0].text.contains("創辦人") && migrated.document.cues[0].reading?.contains("ㄉㄚˋ") == true, "Legacy settings overrode Traditional mapping")
        require(ScriptLanguage.chinese.speechLocaleIdentifier == ScriptLanguage.chineseTraditional.speechLocaleIdentifier, "Variants should share Mandarin recognition")
        restored.editorMode = .cues

        let output = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        func capture(_ view: NSView, name: String) throws {
            let window = NSWindow(contentRect: view.frame, styleMask: .borderless, backing: .buffered, defer: false)
            window.contentView = view
            view.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.2))
            guard let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { fatalError("No bitmap") }
            view.cacheDisplay(in: view.bounds, to: bitmap)
            try bitmap.representation(using: .png, properties: [:])!.write(to: output.appendingPathComponent(name))
            window.contentView = nil
        }
        let editor = NSHostingView(rootView: EditorView(model: restored).environment(\.controlActiveState, .key))
        editor.frame = NSRect(x: 0, y: 0, width: 1020, height: 900)
        try capture(editor, name: "traditional-zhuyin-settings.png")
        let canvas = ReadingCanvas(frame: NSRect(x: 0, y: 0, width: 680, height: 524))
        canvas.wantsLayer = true
        canvas.layer?.backgroundColor = NSColor.darkGray.cgColor
        restored.script = "我是 Clone 的共同創辦人。\n我們正在打造 AI 助手。"
        restored.reflow(width: 680)
        canvas.update(cues: restored.document.cues, position: 0, fontSize: 38,
                      showReadingGuide: true, showNext: true, reduceMotion: true)
        try capture(canvas, name: "traditional-zhuyin-overlay.png")
        print("PASS preference migration, persistence, original draft, presentation switches, reading position, language isolation")
        print("Rendered editor and overlay offscreen to \(output.path)")
    }
}
