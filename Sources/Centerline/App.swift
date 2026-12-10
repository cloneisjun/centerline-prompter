import AppKit
import Carbon
import Combine
import Speech
import SwiftUI
import PrompterCore

@main
struct CenterlineMain {
    @MainActor static func main() {
        if CommandLine.arguments.contains("--diagnose") {
            print("pinyin: bundledEngine=\(ChineseReading.isAvailable) sample=\(ChineseReading.pinyin(for: "你好，世界。") ?? "MISSING")")
            print("samples: \(ScriptLanguage.allCases.map { "\($0.rawValue)=\($0.sample.count)" }.joined(separator: " "))")
            print("detected: \(ScriptLanguage.allCases.map { "\($0.rawValue)=\(ScriptLanguage.detect(in: $0.sample)?.rawValue ?? "none")" }.joined(separator: " "))")
            Task {
                let installed = await SpeechTranscriber.installedLocales
                for language in ScriptLanguage.allCases {
                    let locale = await SpeechTranscriber.supportedLocale(equivalentTo: Locale(identifier: language.rawValue))
                    print("\(language.rawValue): localSupported=\(locale != nil) installed=\(locale.map { installed.contains($0) } ?? false) serverFallback=false")
                }
                let samplesDetected = ScriptLanguage.allCases.allSatisfy { ScriptLanguage.detect(in: $0.sample) == $0 }
                exit(ChineseReading.isAvailable && samplesDetected && !ScriptLanguage.allCases.contains(where: { $0.sample.isEmpty }) ? 0 : 1)
            }
            RunLoop.main.run()
            return
        }
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.regular)
        withExtendedLifetime(delegate) { app.run() }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var model: PrompterModel!
    private var window: NSWindow!
    private var statusItem: NSStatusItem!
    private var hotKeys: HotKeys!
    private var stateSubscription: AnyCancellable?

    func applicationDidFinishLaunching(_ notification: Notification) {
        if SpeechDiagnostics.runIfRequested() { return }
        model = PrompterModel()
        model.overlay = OverlayController(model: model)
        model.showEditor = { [weak self] in self?.showEditor() }
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1020, height: 770), styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        window.title = String(localized: "Centerline · Script Editor")
        window.contentView = NSHostingView(rootView: EditorView(model: model))
        window.isReleasedWhenClosed = false
        window.setFrameAutosaveName("CenterlineEditor")
        window.center()
        configureMenus()
        configureHotKeys()
        showEditor()
        if CommandLine.arguments.contains("--preview-overlay") { model.setOverlay(true) }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool { showEditor(); return true }
    func applicationWillTerminate(_ notification: Notification) { model?.speech.stop() }
    @objc private func showEditor() { guard let window else { return }; window.makeKeyAndOrderFront(nil); NSApplication.shared.activate(ignoringOtherApps: true) }
    @objc private func toggleOverlay() { model.setOverlay(!model.overlayVisible) }
    @objc private func toggleSpeech() { model.toggleListening() }
    @objc private func previousCue() { model.previous() }
    @objc private func nextCue() { model.next() }
    @objc private func toggleLock() { model.clickThrough.toggle() }
    @objc private func reset() { model.seek(index: 0) }

    private func configureMenus() {
        let main = NSMenu()
        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: String(localized: "About Centerline"), action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(interfaceLanguageItem())
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: String(localized: "Quit Centerline"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu; main.addItem(appItem)
        let editItem = NSMenuItem()
        let edit = NSMenu(title: String(localized: "Edit"))
        edit.addItem(withTitle: String(localized: "Undo"), action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: String(localized: "Cut"), action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: String(localized: "Copy"), action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: String(localized: "Paste"), action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: String(localized: "Select All"), action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = edit; main.addItem(editItem)
        let promptItem = NSMenuItem()
        let promptMenu = NSMenu(title: String(localized: "Prompter"))
        let commands: [(String, Selector, String)] = [
            (String(localized: "Start / Pause"), #selector(toggleSpeech), " "),
            (String(localized: "Previous Cue"), #selector(previousCue), String(UnicodeScalar(NSLeftArrowFunctionKey)!)),
            (String(localized: "Next Cue"), #selector(nextCue), String(UnicodeScalar(NSRightArrowFunctionKey)!)),
            (String(localized: "Show / Hide Prompter"), #selector(toggleOverlay), "o"),
            (String(localized: "Lock / Unlock Prompter"), #selector(toggleLock), "l")
        ]
        for (title, action, key) in commands {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
            item.keyEquivalentModifierMask = [.control, .option]
            item.target = self
            promptMenu.addItem(item)
        }
        promptItem.submenu = promptMenu; main.addItem(promptItem)
        let windowItem = NSMenuItem()
        let windowMenu = NSMenu(title: String(localized: "Window"))
        let editorItem = NSMenuItem(title: String(localized: "Script Editor"), action: #selector(showEditor), keyEquivalent: "1")
        editorItem.target = self
        windowMenu.addItem(editorItem)
        windowMenu.addItem(withTitle: String(localized: "Minimize"), action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        windowMenu.addItem(withTitle: String(localized: "Close Window"), action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        windowItem.submenu = windowMenu; main.addItem(windowItem)
        NSApplication.shared.mainMenu = main
        NSApplication.shared.windowsMenu = windowMenu

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(systemSymbolName: "text.aligncenter", accessibilityDescription: "Centerline")
        let menu = NSMenu()
        for (title, selector) in [(String(localized: "Script Editor…"), #selector(showEditor)), (String(localized: "Show / Hide Prompter"), #selector(toggleOverlay)), (String(localized: "Start / Pause Speech Tracking"), #selector(toggleSpeech)), (String(localized: "Previous Cue"), #selector(previousCue)), (String(localized: "Next Cue"), #selector(nextCue)), (String(localized: "Back to Start"), #selector(reset)), (String(localized: "Lock / Unlock Prompter"), #selector(toggleLock))] {
            let item = NSMenuItem(title: title, action: selector, keyEquivalent: "")
            item.target = self; menu.addItem(item)
        }
        menu.addItem(.separator())
        menu.addItem(withTitle: String(localized: "Quit"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        statusItem.menu = menu
        // The menu bar icon shows tracking at a glance, even with the editor closed.
        stateSubscription = model.speech.$phase.removeDuplicates().sink { [weak self] phase in
            let symbol: String
            switch phase {
            case .listening, .recovering: symbol = "waveform"
            case .failed: symbol = "exclamationmark.triangle"
            default: symbol = "text.aligncenter"
            }
            self?.statusItem.button?.image = NSImage(systemSymbolName: symbol, accessibilityDescription: "Centerline · \(phase.accessibilityLabel)")
        }
    }

    /// Follow the Mac, or pick an interface language by its own name.
    private func interfaceLanguageItem() -> NSMenuItem {
        let item = NSMenuItem(title: String(localized: "App Language"), action: nil, keyEquivalent: "")
        let menu = NSMenu()
        let choice = InterfaceLanguage.choice
        let system = NSMenuItem(title: String(localized: "Same as Mac"), action: #selector(chooseInterfaceLanguage(_:)), keyEquivalent: "")
        system.target = self
        system.state = choice == nil ? .on : .off
        menu.addItem(system)
        menu.addItem(.separator())
        for language in ScriptLanguage.allCases {
            let entry = NSMenuItem(title: language.nativeName, action: #selector(chooseInterfaceLanguage(_:)), keyEquivalent: "")
            entry.target = self
            entry.representedObject = language.interfaceLocalization
            entry.state = choice == language.interfaceLocalization ? .on : .off
            menu.addItem(entry)
        }
        item.submenu = menu
        return item
    }

    @objc private func chooseInterfaceLanguage(_ sender: NSMenuItem) {
        InterfaceLanguage.choose(sender.representedObject as? String)
    }

    private func configureHotKeys() {
        hotKeys = HotKeys()
        let registrations: [UInt32: Bool] = [
            1: hotKeys.register(kVK_Space, id: 1) { [weak self] in self?.toggleSpeech() },
            2: hotKeys.register(kVK_LeftArrow, id: 2) { [weak self] in self?.previousCue() },
            3: hotKeys.register(kVK_RightArrow, id: 3) { [weak self] in self?.nextCue() },
            4: hotKeys.register(kVK_ANSI_O, id: 4) { [weak self] in self?.toggleOverlay() },
            5: hotKeys.register(kVK_ANSI_L, id: 5) { [weak self] in self?.toggleLock() }
        ]
        model.unavailableShortcuts = Set(registrations.filter { !$0.value }.map(\.key))
        if !model.unavailableShortcuts.isEmpty {
            model.show(.warning, String(localized: "Some shortcuts are used by another app. They are marked under Shortcuts."))
        }
    }
}
