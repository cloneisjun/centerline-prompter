import AppKit
import Carbon
import Speech
import SwiftUI
import PrompterCore

@main
struct CenterlineMain {
    @MainActor static func main() {
        if CommandLine.arguments.contains("--diagnose") {
            print("pinyin: bundledEngine=\(ChineseReading.isAvailable) sample=\(ChineseReading.pinyin(for: "你好，世界。") ?? "MISSING")")
            print("samples: \(ScriptLanguage.allCases.map { "\($0.rawValue)=\($0.sample.count)" }.joined(separator: " "))")
            Task {
                let installed = await SpeechTranscriber.installedLocales
                for language in ScriptLanguage.allCases {
                    let locale = await SpeechTranscriber.supportedLocale(equivalentTo: Locale(identifier: language.rawValue))
                    print("\(language.rawValue): localSupported=\(locale != nil) installed=\(locale.map { installed.contains($0) } ?? false) serverFallback=false")
                }
                exit(ChineseReading.isAvailable && !ScriptLanguage.allCases.contains(where: { $0.sample.isEmpty }) ? 0 : 1)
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

    func applicationDidFinishLaunching(_ notification: Notification) {
        if SpeechDiagnostics.runIfRequested() { return }
        model = PrompterModel()
        model.overlay = OverlayController(model: model)
        model.showEditor = { [weak self] in self?.showEditor() }
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1020, height: 770), styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        window.title = "Centerline · 대본 준비"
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
        appMenu.addItem(withTitle: "Centerline 정보", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Centerline 종료", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu; main.addItem(appItem)
        let editItem = NSMenuItem()
        let edit = NSMenu(title: "편집")
        edit.addItem(withTitle: "실행 취소", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "잘라내기", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "복사", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "붙여넣기", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "모두 선택", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = edit; main.addItem(editItem)
        let promptItem = NSMenuItem()
        let promptMenu = NSMenu(title: "프롬프터")
        let commands: [(String, Selector, String)] = [
            ("시작 / 일시정지", #selector(toggleSpeech), " "),
            ("이전 구간", #selector(previousCue), String(UnicodeScalar(NSLeftArrowFunctionKey)!)),
            ("다음 구간", #selector(nextCue), String(UnicodeScalar(NSRightArrowFunctionKey)!)),
            ("프롬프터 표시 / 숨기기", #selector(toggleOverlay), "o"),
            ("클릭 통과 전환", #selector(toggleLock), "l")
        ]
        for (title, action, key) in commands {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
            item.keyEquivalentModifierMask = [.control, .option]
            item.target = self
            promptMenu.addItem(item)
        }
        promptItem.submenu = promptMenu; main.addItem(promptItem)
        let windowItem = NSMenuItem()
        let windowMenu = NSMenu(title: "윈도우")
        let editorItem = NSMenuItem(title: "대본 편집", action: #selector(showEditor), keyEquivalent: "1")
        editorItem.target = self
        windowMenu.addItem(editorItem)
        windowMenu.addItem(withTitle: "최소화", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        windowMenu.addItem(withTitle: "윈도우 닫기", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        windowItem.submenu = windowMenu; main.addItem(windowItem)
        NSApplication.shared.mainMenu = main
        NSApplication.shared.windowsMenu = windowMenu

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(systemSymbolName: "text.aligncenter", accessibilityDescription: "Centerline")
        let menu = NSMenu()
        for (title, selector) in [("대본 편집…", #selector(showEditor)), ("프롬프터 표시 / 숨기기", #selector(toggleOverlay)), ("음성 따라가기 시작 / 정지", #selector(toggleSpeech)), ("이전 구간", #selector(previousCue)), ("다음 구간", #selector(nextCue)), ("처음으로", #selector(reset)), ("클릭 통과 전환", #selector(toggleLock))] {
            let item = NSMenuItem(title: title, action: selector, keyEquivalent: "")
            item.target = self; menu.addItem(item)
        }
        menu.addItem(.separator())
        menu.addItem(withTitle: "종료", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        statusItem.menu = menu
    }

    private func configureHotKeys() {
        hotKeys = HotKeys()
        let registrations = [
            hotKeys.register(kVK_Space, id: 1) { [weak self] in self?.toggleSpeech() },
            hotKeys.register(kVK_LeftArrow, id: 2) { [weak self] in self?.previousCue() },
            hotKeys.register(kVK_RightArrow, id: 3) { [weak self] in self?.nextCue() },
            hotKeys.register(kVK_ANSI_O, id: 4) { [weak self] in self?.toggleOverlay() },
            hotKeys.register(kVK_ANSI_L, id: 5) { [weak self] in self?.toggleLock() }
        ]
        if registrations.contains(false) { model.fileError = "다른 앱과 겹치는 단축키가 있습니다. 메뉴 막대의 Centerline 아이콘으로도 조작할 수 있습니다." }
    }
}
