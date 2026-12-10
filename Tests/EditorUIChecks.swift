import AppKit
import SwiftUI
import PrompterCore

/// Drives the real editor model and views without a microphone, focus change, or
/// visible window. Drafts and preferences go to throwaway locations.
@main
struct EditorUIChecks {
    @MainActor static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)
        let output = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "artifacts/ui", isDirectory: true)
        try? FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        let storage = FileManager.default.temporaryDirectory.appendingPathComponent("centerline-ui-checks-\(UUID().uuidString)", isDirectory: true)
        let suite = "dev.hyeongjun.centerline.ui-checks.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        var failures = 0
        func require(_ condition: Bool, _ message: String) {
            print("\(condition ? "PASS" : "FAIL") \(message)")
            if !condition { failures += 1 }
        }
        func render<V: View>(_ view: V, _ size: NSSize, _ name: String) {
            // Render controls as they look in the active window rather than greyed out.
            let host = NSHostingView(rootView: view.environment(\.controlActiveState, .key))
            host.frame = NSRect(origin: .zero, size: size)
            let window = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
            window.contentView = host
            host.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.4))
            guard let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return require(false, "Render \(name)") }
            host.cacheDisplay(in: host.bounds, to: bitmap)
            let url = output.appendingPathComponent("\(name).png")
            try? bitmap.representation(using: .png, properties: [:])?.write(to: url)
            require(FileManager.default.fileExists(atPath: url.path), "Rendered \(name).png")
        }
        let editorSize = NSSize(width: 1020, height: 770)

        let symbols = ["mic", "mic.fill", "mic.slash", "waveform", "arrow.triangle.2.circlepath", "pause.circle.fill",
                       "checkmark.circle.fill", "exclamationmark.triangle.fill", "camera", "eye", "eye.slash", "pencil",
                       "list.number", "square.and.arrow.down", "square.and.arrow.up", "text.badge.star", "sparkles",
                       "hand.point.up.left.fill", "text.page", "play.circle.fill", "xmark", "timer", "checkmark.circle",
                       "backward.end.fill", "chevron.left", "chevron.right", "pause.fill", "arrow.counterclockwise",
                       "textformat.size.smaller", "textformat.size.larger", "circle.dashed", "circle.fill",
                       "arrow.right.and.line.vertical.and.arrow.left", "arrow.left.and.line.vertical.and.arrow.right",
                       "arrow.down.to.line", "arrow.up.to.line", "camera.viewfinder", "hand.draw", "lock.fill", "lock.open",
                       "scope", "text.line.last.and.arrowtriangle.forward", "character.phonetic", "lock.shield", "ear",
                       "playpause.fill", "arrow.left.arrow.right", "lock", "exclamationmark.circle.fill", "record.circle",
                       "person.fill", "arrow.up.and.down", "arrow.up.and.down.and.arrow.left.and.right", "play.fill",
                       "text.aligncenter", "exclamationmark.triangle"]
        let missing = symbols.filter { NSImage(systemSymbolName: $0, accessibilityDescription: nil) == nil }
        require(missing.isEmpty, "All interface symbols exist \(missing)")

        let model = PrompterModel(storage: storage, defaults: defaults)
        require(model.language == .english && model.isLanguageAutomatic, "A fresh install starts with the English sample, detected automatically")

        // Typing or pasting a script picks its language without touching any control.
        let scripts: [(String, String, ScriptLanguage)] = [
            ("english", ScriptLanguage.english.sample, .english),
            ("korean", ScriptLanguage.korean.sample, .korean),
            ("japanese", ScriptLanguage.japanese.sample, .japanese),
            ("chinese", ScriptLanguage.chinese.sample, .chinese),
            ("chinese-traditional", "大家好，歡迎來到我的頻道。今天我們一起練習說中文。", .chineseTraditional),
            ("korean-with-english", "오늘은 iPhone으로 Photo Booth 영상을 찍는 방법을 알려드릴게요.", .korean),
            ("english-with-korean-name", "Hi, I'm 김민수. Today I will show you how I record videos.", .english),
            ("japanese-with-katakana", "今日はコーヒーの淹れ方を紹介します。", .japanese)
        ]
        for (name, text, expected) in scripts {
            model.script = text
            require(model.language == expected && model.detectedLanguage == expected && model.isLanguageAutomatic,
                    "Script \(name) selects \(expected.title) automatically (got \(model.language.title))")
            require(!model.document.cues.isEmpty && model.position == 0, "Script \(name) is split into cues from the top")
            if ["english", "korean", "japanese", "chinese"].contains(name) {
                render(EditorView(model: model), editorSize, "editor-\(name)")
            }
        }
        model.script = ScriptLanguage.chinese.sample
        require(model.displaysReadingGuide && model.document.cues.allSatisfy { $0.reading != nil }, "Chinese scripts show pinyin automatically")

        // Samples replace the script with one click and can be undone.
        model.script = ScriptLanguage.korean.sample
        model.loadSample(.japanese)
        require(model.script == ScriptLanguage.japanese.sample && model.language == .japanese, "Japanese sample loads and switches the language")
        require(model.notice?.actionTitle == String(localized: "Undo"), "Loading a sample offers Undo")
        render(EditorView(model: model), editorSize, "editor-sample-undo")
        model.notice?.action?()
        require(model.script == ScriptLanguage.korean.sample && model.language == .korean && model.notice == nil, "Undo restores the previous script and language")

        // Import uses the same detection.
        let files = storage.appendingPathComponent("imports", isDirectory: true)
        try? FileManager.default.createDirectory(at: files, withIntermediateDirectories: true)
        let chineseFile = files.appendingPathComponent("talk.md")
        try? ScriptLanguage.chinese.sample.write(to: chineseFile, atomically: true, encoding: .utf8)
        require(model.load(chineseFile) && model.language == .chinese, "Importing a Chinese file selects Chinese")
        let large = files.appendingPathComponent("large.txt")
        try? String(repeating: "a", count: 300_001).write(to: large, atomically: true, encoding: .utf8)
        require(!model.load(large) && model.notice?.kind == .warning && model.language == .chinese, "An oversized file is refused with an inline warning")
        let binary = files.appendingPathComponent("binary.txt")
        try? Data([0xFF, 0xFE, 0xFD, 0x00, 0xC3]).write(to: binary)
        require(!model.load(binary) && model.notice?.kind == .warning, "A non-UTF-8 file is refused with an inline warning")
        render(EditorView(model: model), editorSize, "editor-warning")
        model.notice = nil

        // A misdetection can be corrected once; a script in another language returns to automatic.
        model.script = "東京大学"
        require(model.language == .chinese, "Kanji-only text is read as Chinese")
        model.chooseLanguage(.japanese)
        require(model.language == .japanese && !model.isLanguageAutomatic, "A manual correction overrides detection")
        model.script = "東京大学 大阪大学"
        require(model.language == .japanese, "The correction survives edits in the same script")
        let reopened = PrompterModel(storage: storage, defaults: defaults)
        require(reopened.script == model.script && reopened.language == .japanese && !reopened.isLanguageAutomatic, "The draft and correction are restored on the next launch")
        model.script = ScriptLanguage.english.sample
        require(model.language == .english && model.isLanguageAutomatic, "Pasting another language returns to automatic detection")
        model.chooseLanguage(.korean)
        model.chooseLanguage(nil)
        require(model.language == .english && model.isLanguageAutomatic, "Detect automatically clears a correction")

        // Core prompter flow: display, step through cues, finish, and return to the start.
        model.script = ScriptLanguage.english.sample
        let cues = model.document.cues.count
        require(cues >= 8 && model.currentCue?.text == "Hello, everyone.", "English sample loads \(cues) cues")
        model.next(); model.next(); model.next()
        require(model.currentIndex == 3 && model.progress > 0, "Next advances cue by cue")
        model.previous()
        require(model.currentIndex == 2, "Previous goes back one cue")
        model.seek(index: 5)
        require(model.currentIndex == 5 && model.position == model.document.cues[5].start, "Choosing a cue starts there")
        model.editorMode = .cues
        render(EditorView(model: model), editorSize, "editor-cues")
        model.verticalOffset = 0
        model.overlayWidth = 680
        model.shade = 0.75
        render(OverlayView(model: model), NSSize(width: 680, height: 398), "overlay-english")
        for _ in 0..<cues { model.next() }
        require(model.isFinished && model.speech.phase == .finished, "The last cue finishes the script")
        render(EditorView(model: model), editorSize, "editor-finished")
        model.seek(index: 0)
        require(model.currentIndex == 0 && !model.isFinished, "Back to start resets the position")
        model.editorMode = .edit

        model.script = ScriptLanguage.chinese.sample
        model.seek(index: 1)
        render(OverlayView(model: model), NSSize(width: 680, height: 524), "overlay-chinese")
        // The overlay with its start button where the controller places it, for the README.
        for (language, height) in [(ScriptLanguage.english, 398.0), (.chinese, 524.0)] {
            model.script = language.sample
            render(ZStack(alignment: .topLeading) {
                OverlayView(model: model)
                OverlayTransport(model: model).padding(14)
            }, NSSize(width: 680, height: height), "prompter-\(language.title.split(separator: " ")[0].lowercased())")
        }
        model.setFollowPhotoBooth(false)
        require(!model.followPhotoBooth && !model.clickThrough, "Free placement unlocks the prompter for dragging")
        render(EditorView(model: model), editorSize, "editor-free-placement")
        model.setFollowPhotoBooth(true)
        require(model.followPhotoBooth && model.clickThrough, "Following Photo Booth locks the prompter again")
        model.setOverlay(false)

        model.script = ""
        require(model.document.cues.isEmpty && model.language == .chinese, "An empty script keeps the last language")
        render(EditorView(model: model), editorSize, "editor-empty")

        let draft = try? String(contentsOf: storage.appendingPathComponent("draft.txt"), encoding: .utf8)
        require(draft == "", "Drafts are saved to the check's temporary folder")

        // README images: a fresh launch restoring each draft, as a user would see it.
        for (name, language, mode, cue) in [("readme-editor", ScriptLanguage.english, PrompterModel.EditorMode.edit, 0),
                                             ("readme-editor-korean", .korean, .edit, 0),
                                             ("readme-cues", .chinese, .cues, 2)] {
            let folder = storage.appendingPathComponent(name, isDirectory: true)
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try? language.sample.write(to: folder.appendingPathComponent("draft.txt"), atomically: true, encoding: .utf8)
            let launch = PrompterModel(storage: folder, defaults: defaults)
            require(launch.language == language && launch.isLanguageAutomatic, "A restored \(language.title) draft is detected on launch")
            launch.editorMode = mode
            launch.seek(index: cue)
            render(EditorView(model: launch), editorSize, name)
        }

        // exit() skips defer, so remove the throwaway draft folder and preferences here.
        defaults.removePersistentDomain(forName: suite)
        try? FileManager.default.removeItem(at: storage)
        let preferences = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Preferences/\(suite).plist")
        try? FileManager.default.removeItem(at: preferences)
        print("\(failures == 0 ? "PASS" : "FAIL") editor UI checks · screenshots in \(output.path)")
        exit(failures == 0 ? 0 : 1)
    }
}
