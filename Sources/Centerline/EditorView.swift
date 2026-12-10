import SwiftUI
import PrompterCore

private let ink = Palette.ink
private let paper = Palette.paper
private let accent = Palette.accent

struct EditorView: View {
    @ObservedObject var model: PrompterModel

    private var scriptIsEmpty: Bool { model.script.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    private var waitingForScript: Bool { scriptIsEmpty && model.isLanguageAutomatic }

    var body: some View {
        VStack(spacing: 0) {
            header.padding(.horizontal, 28).padding(.vertical, 20)
            Divider()
            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 14) {
                    scriptToolbar
                    scriptContent
                    scriptFacts
                    transport
                }.padding(26).frame(minWidth: 460, maxWidth: .infinity)
                Divider()
                ScrollView { settings.padding(24) }.frame(width: 300)
            }
            Divider()
            statusBar.padding(.horizontal, 28).padding(.vertical, 11)
        }
        .foregroundStyle(ink).background(paper).tint(accent)
        .frame(minWidth: 920, minHeight: 670)
        .preferredColorScheme(.light)
        .animation(.easeOut(duration: 0.2), value: model.notice?.id)
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: "Centerline").font(.system(size: 32, weight: .regular, design: .serif))
                Text("Eyes on the camera. Read at your own pace.").font(.system(size: 12)).foregroundStyle(.secondary)
            }
            Spacer()
            Button(action: model.openPhotoBooth) {
                Label {
                    Text(model.photoBoothRunning ? "Photo Booth" : "Open Photo Booth")
                } icon: {
                    Image(systemName: "camera")
                        .overlay(alignment: .topTrailing) {
                            if model.photoBoothRunning {
                                Circle().fill(Palette.positive).frame(width: 7, height: 7).offset(x: 4, y: -3)
                            }
                        }
                }
            }
            .controlSize(.large)
            .help(model.photoBoothRunning ? "Photo Booth is open · Click to bring it forward" : "Open Photo Booth and place the prompter over it")
            Toggle(isOn: Binding(get: { model.overlayVisible }, set: { model.setOverlay($0) })) {
                Label("Prompter", systemImage: model.overlayVisible ? "eye" : "eye.slash")
            }
            .toggleStyle(.button).controlSize(.large)
            .help("Show / hide the prompter · ⌃⌥O")
        }
    }

    // MARK: Script

    private var scriptToolbar: some View {
        HStack(spacing: 10) {
            Picker("Script view", selection: $model.editorMode) {
                Label("Edit", systemImage: "pencil").tag(PrompterModel.EditorMode.edit)
                Label("Cues", systemImage: "list.number").tag(PrompterModel.EditorMode.cues)
            }
            .pickerStyle(.segmented).labelsHidden().fixedSize()
            .help("Edit the text, or pick a cue to start from")
            languageBadge
            Spacer(minLength: 8)
            ViewThatFits(in: .horizontal) {
                fileButtons(labeled: true)
                fileButtons(labeled: false)
            }
            sampleMenu
        }
        .controlSize(.large)
    }

    private func fileButtons(labeled: Bool) -> some View {
        HStack(spacing: 10) {
            Button(action: model.importScript) {
                Label("Import", systemImage: "square.and.arrow.down").labelStyle(.titleOrIcon(labeled))
            }
            .help("Import a .txt or .md file")
            Button(action: model.exportScript) {
                Label("Save", systemImage: "square.and.arrow.up").labelStyle(.titleOrIcon(labeled))
            }
            .help("Save the script as a text file")
        }
    }

    private var sampleMenu: some View {
        Menu {
            ForEach(ScriptLanguage.allCases) { language in
                Button { model.loadSample(language) } label: { Text(verbatim: "\(language.glyph)   \(language.nativeName)") }
            }
        } label: {
            Label("Samples", systemImage: "text.badge.star")
        }
        .fixedSize()
        .help("Load a ready-to-read sample. You can undo it.")
    }

    private var languageBadge: some View {
        Button { model.choosingLanguage.toggle() } label: {
            HStack(spacing: 7) {
                if waitingForScript {
                    Image(systemName: "sparkles").font(.system(size: 12, weight: .semibold)).foregroundStyle(accent)
                        .frame(width: 24, height: 24)
                        .background(accent.opacity(0.13), in: RoundedRectangle(cornerRadius: 6.5))
                    Text("Auto").font(.system(size: 13, weight: .medium))
                } else {
                    LanguageGlyph(language: model.language)
                        .id(model.language)
                        .transition(.scale(scale: 0.4).combined(with: .opacity))
                    Text(model.language.nativeName).font(.system(size: 13, weight: .medium))
                    Image(systemName: model.isLanguageAutomatic ? "sparkles" : "hand.point.up.left.fill")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(model.isLanguageAutomatic ? accent : .secondary)
                }
            }
            .padding(.leading, 4).padding(.trailing, 10).padding(.vertical, 3)
            .background(.white.opacity(0.75), in: Capsule())
            .overlay(Capsule().strokeBorder(ink.opacity(0.08)))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .animation(.spring(duration: 0.35), value: model.language)
        .help(waitingForScript ? "The language is detected from your script" : model.isLanguageAutomatic ? "Detected from your script · Click to correct" : "Chosen by you · Click to detect automatically again")
        .accessibilityLabel(model.isLanguageAutomatic ? "Script language: \(model.language.localizedTitle), detected automatically"
                                                      : "Script language: \(model.language.localizedTitle), chosen manually")
        .popover(isPresented: $model.choosingLanguage, arrowEdge: .bottom) { languageChoices }
    }

    private var languageChoices: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                Image(systemName: "sparkles").foregroundStyle(accent)
                Text(model.detectedLanguage.map { String(localized: "Detected: \($0.localizedTitle)") } ?? String(localized: "Add text to detect its language"))
            }.font(.system(size: 12, weight: .medium))
            HStack(spacing: 8) {
                ForEach(ScriptLanguage.allCases) { language in
                    let selected = language == model.language
                    Button {
                        model.chooseLanguage(language)
                        model.choosingLanguage = false
                    } label: {
                        VStack(spacing: 5) {
                            Text(language.glyph).font(.system(size: 22, weight: .semibold))
                            Text(language.nativeName).font(.system(size: 11))
                        }
                        .frame(width: 74, height: 64)
                        .background(selected ? accent.opacity(0.14) : .white, in: RoundedRectangle(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(selected ? accent : ink.opacity(0.12), lineWidth: selected ? 2 : 1))
                        .overlay(alignment: .topTrailing) {
                            if language == model.detectedLanguage {
                                Image(systemName: "sparkles").font(.system(size: 9)).foregroundStyle(accent).padding(5)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(language.localizedTitle)
                }
            }
            if !model.isLanguageAutomatic {
                Button {
                    model.chooseLanguage(nil)
                    model.choosingLanguage = false
                } label: { Label("Detect automatically", systemImage: "sparkles") }
            }
        }
        .padding(16)
        .foregroundStyle(ink)
    }

    private var scriptContent: some View {
        ZStack {
            if model.editorMode == .cues {
                cueList
            } else {
                TextEditor(text: $model.script)
                    .font(.system(size: 20)).lineSpacing(9)
                    .scrollContentBackground(.hidden).padding(14)
                    .background(.white.opacity(0.78), in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(ink.opacity(0.08)))
                    .accessibilityLabel("Prompter script")
                if scriptIsEmpty { emptyScript }
            }
        }
        .overlay(alignment: .bottom) {
            if let notice = model.notice {
                noticeBanner(notice).padding(12)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
    }

    private var emptyScript: some View {
        VStack(spacing: 14) {
            Image(systemName: "text.page").font(.system(size: 40, weight: .light)).foregroundStyle(accent.opacity(0.7))
            Text("Paste or type your script").font(.system(size: 17, weight: .medium))
            HStack(spacing: 10) {
                Button(action: model.importScript) { Label("Import File", systemImage: "square.and.arrow.down") }
                sampleMenu
            }.controlSize(.large)
            HStack(spacing: 6) {
                ForEach(ScriptLanguage.allCases) { LanguageGlyph(language: $0, size: 20) }
                Text("Language is detected automatically").font(.system(size: 11)).foregroundStyle(.secondary)
            }
        }
    }

    private var cueList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 6) {
                    ForEach(model.document.cues) { cue in cueRow(cue) }
                }.padding(6)
            }
            .onAppear { proxy.scrollTo(model.currentIndex, anchor: .center) }
            .onChange(of: model.currentIndex) { _, index in
                withAnimation { proxy.scrollTo(index, anchor: .center) }
            }
        }
        .background(.white.opacity(0.72), in: RoundedRectangle(cornerRadius: 12))
        .overlay {
            if model.document.cues.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "list.number").font(.system(size: 30, weight: .light))
                    Text("No cues yet").font(.system(size: 14, weight: .medium))
                }.foregroundStyle(.secondary)
            }
        }
    }

    private func cueRow(_ cue: ScriptCue) -> some View {
        let current = cue.id == model.currentIndex && !model.isFinished
        let done = cue.end <= model.position && !current
        return Button { model.seek(index: cue.id) } label: {
            HStack(alignment: .top, spacing: 13) {
                Group {
                    if done { Image(systemName: "checkmark.circle.fill").foregroundStyle(accent.opacity(0.55)) }
                    else if current { Image(systemName: "play.circle.fill").foregroundStyle(accent) }
                    else { Text(String(format: "%02d", cue.id + 1)).font(.system(size: 11, design: .monospaced)).foregroundStyle(.secondary) }
                }
                .font(.system(size: 15)).frame(width: 24, height: 24)
                VStack(alignment: .leading, spacing: 6) {
                    Text(cue.text).font(.system(size: 19))
                    if model.displaysReadingGuide, let reading = cue.reading {
                        Text(reading).font(.system(size: 14)).foregroundStyle(.secondary)
                    }
                }
                .opacity(done ? 0.45 : 1)
                .multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(12)
            .background(current ? accent.opacity(0.10) : .clear, in: RoundedRectangle(cornerRadius: 9))
            .overlay(alignment: .leading) {
                if current { Capsule().fill(accent).frame(width: 3).padding(.vertical, 9) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).id(cue.id)
        .help("Start reading from here")
    }

    private func noticeBanner(_ notice: PrompterModel.Notice) -> some View {
        let color = notice.kind == .info ? Palette.positive : Palette.caution
        return HStack(spacing: 10) {
            Image(systemName: notice.kind == .info ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .foregroundStyle(color)
            Text(notice.message).font(.system(size: 12)).lineLimit(2)
            Spacer(minLength: 8)
            if let title = notice.actionTitle, let action = notice.action {
                Button(title, action: action).controlSize(.small)
            }
            Button { model.notice = nil } label: { Image(systemName: "xmark") }
                .buttonStyle(.plain).foregroundStyle(.secondary).help("Dismiss")
        }
        .padding(.horizontal, 12).padding(.vertical, 9)
        .background(.white, in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(color.opacity(0.45)))
        .shadow(color: .black.opacity(0.08), radius: 6, y: 2)
    }

    private var scriptFacts: some View {
        HStack(spacing: 16) {
            fact("list.number", Text("\(model.document.cues.count) cues"))
            if !model.document.cues.isEmpty {
                fact("timer", Text(verbatim: "≈ \(duration(model.estimatedSeconds))"))
                    .help("Estimated reading time at a relaxed pace")
            }
            fact("checkmark.circle", Text("Saved"))
                .help("Your draft saves automatically on this Mac")
        }
        .font(.system(size: 11)).foregroundStyle(.secondary)
    }

    private func fact(_ icon: String, _ text: Text) -> some View {
        Label { text } icon: { Image(systemName: icon) }.labelStyle(.titleAndIcon).imageScale(.small)
    }

    private func duration(_ seconds: Int) -> String {
        seconds < 60 ? String(localized: "\(max(seconds, 1)) s") : String(localized: "\((seconds + 30) / 60) min")
    }

    private var transport: some View {
        HStack(spacing: 10) {
            Button { model.seek(index: 0) } label: { Image(systemName: "backward.end.fill") }.help("Back to start")
            Button(action: model.previous) { Image(systemName: "chevron.left") }.help("Previous cue · ⌃⌥←")
            Button(action: model.toggleListening) {
                Label(startTitle, systemImage: startIcon).frame(minWidth: 132)
            }
            .buttonStyle(.borderedProminent)
            .tint(model.speech.isListening ? Palette.positive : accent)
            .disabled(model.document.cues.isEmpty)
            .help("Start / pause speech tracking · ⌃⌥Space")
            Button(action: model.next) { Image(systemName: "chevron.right") }.help("Next cue · ⌃⌥→")
            Spacer()
            Text(verbatim: "\(model.document.cues.isEmpty ? 0 : model.currentIndex + 1) / \(model.document.cues.count)")
                .font(.system(size: 12, design: .monospaced)).foregroundStyle(.secondary)
            ProgressView(value: model.progress).frame(width: 110)
        }
        .buttonStyle(.bordered).controlSize(.large)
    }

    private var startTitle: String {
        model.speech.isStarting ? String(localized: "Cancel") : model.speech.isListening ? String(localized: "Pause")
            : model.isFinished ? String(localized: "Restart") : String(localized: "Start Reading")
    }

    private var startIcon: String {
        model.speech.isStarting ? "xmark" : model.speech.isListening ? "pause.fill" : model.isFinished ? "arrow.counterclockwise" : "mic.fill"
    }

    // MARK: Settings

    private var settings: some View {
        VStack(alignment: .leading, spacing: 20) {
            sectionLabel("PROMPTER")
            OverlayPreview(model: model)
            VStack(alignment: .leading, spacing: 12) {
                iconSlider("Text size", "\(Int(model.fontSize)) pt", value: $model.fontSize, range: 24...64,
                           low: "textformat.size.smaller", high: "textformat.size.larger")
                iconSlider("Background", "\(Int(model.shade * 100))%", value: $model.shade, range: 0...0.75,
                           low: "circle.dashed", high: "circle.fill")
                iconSlider("Width", "\(Int(model.overlayWidth)) px", value: $model.overlayWidth, range: 360...1000,
                           low: "arrow.right.and.line.vertical.and.arrow.left", high: "arrow.left.and.line.vertical.and.arrow.right")
                iconSlider("Up / Down", offsetText, value: $model.verticalOffset, range: -300...300,
                           low: "arrow.down.to.line", high: "arrow.up.to.line")
                    .disabled(!model.followPhotoBooth)
                    .help(model.followPhotoBooth ? "Raise or lower the prompter over Photo Booth" : "In Free placement, drag the prompter itself")
            }
            VStack(alignment: .leading, spacing: 10) {
                Picker("Placement", selection: Binding(get: { model.followPhotoBooth }, set: { model.setFollowPhotoBooth($0) })) {
                    Label("Photo Booth", systemImage: "camera.viewfinder").tag(true)
                    Label("Free", systemImage: "hand.draw").tag(false)
                }
                .pickerStyle(.segmented).labelsHidden()
                .help("Follow the Photo Booth window, or drag the prompter anywhere")
                placementStatus
                HStack(spacing: 8) {
                    Toggle(isOn: $model.clickThrough) {
                        Label(model.clickThrough ? "Locked" : "Unlocked", systemImage: model.clickThrough ? "lock.fill" : "lock.open")
                            .frame(minWidth: 84)
                    }
                    .toggleStyle(.button)
                    .help(model.clickThrough ? "Clicks pass through to Photo Booth · ⌃⌥L to unlock and drag" : "Drag the prompter to move it · ⌃⌥L to lock")
                    Button(action: model.recenter) { Label("Recenter", systemImage: "scope") }
                        .help("Move the prompter back to the center")
                }
            }
            VStack(alignment: .leading, spacing: 10) {
                Toggle(isOn: $model.showNext) { Label("Next sentence", systemImage: "text.line.last.and.arrowtriangle.forward") }
                    .help("Show the upcoming sentence below the current one")
                if model.language.isChinese {
                    Toggle(isOn: $model.showReadingGuide) {
                        Label(model.language.readingStyle.localizedTitle, systemImage: "character.phonetic")
                    }
                    .help("Show pronunciation below the text and in Cues: Pinyin for Simplified Chinese, Zhuyin for Traditional Chinese")
                }
            }
            .toggleStyle(PillSwitchStyle())
            Divider()
            sectionLabel("SPEECH")
            speechPanel
            Divider()
            sectionLabel("SHORTCUTS")
            VStack(alignment: .leading, spacing: 9) {
                shortcut("playpause.fill", "Start / Pause", String(localized: "Space"), ids: [1])
                shortcut("arrow.left.arrow.right", "Previous / Next", "← →", ids: [2, 3])
                shortcut("eye", "Show / Hide", "O", ids: [4])
                shortcut("lock", "Lock / Unlock", "L", ids: [5])
            }
        }
        .font(.system(size: 12))
    }

    private var offsetText: String {
        let offset = Int(model.verticalOffset)
        return offset == 0 ? String(localized: "Center")
            : offset > 0 ? String(localized: "\(abs(offset)) px up") : String(localized: "\(abs(offset)) px down")
    }

    @ViewBuilder private var placementStatus: some View {
        if !model.followPhotoBooth {
            statusLine("hand.draw", model.clickThrough ? "Unlock to drag the prompter" : "Drag the prompter to place it", color: .secondary)
        } else if model.photoBoothRunning {
            statusLine("checkmark.circle.fill", "Centered on Photo Booth", color: Palette.positive)
        } else {
            HStack(spacing: 6) {
                statusLine("exclamationmark.circle.fill", "Photo Booth is closed", color: Palette.caution)
                Spacer()
                Button("Open", action: model.openPhotoBooth).controlSize(.small)
            }
        }
    }

    private func statusLine(_ icon: String, _ text: LocalizedStringKey, color: Color) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon).foregroundStyle(color)
            Text(text).foregroundStyle(.secondary)
        }.font(.system(size: 11))
    }

    private var speechPanel: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 8) {
                LanguageGlyph(language: model.language, size: 22)
                Text(model.language.localizedTitle).font(.system(size: 12, weight: .medium))
                Spacer()
                Label("On-device", systemImage: "lock.shield")
                    .font(.system(size: 11)).foregroundStyle(Palette.positive)
                    .help("Recognition runs on this Mac. Internet is only used once to download a language model. Your speech and script never leave this Mac.")
            }
            HStack(spacing: 8) {
                Image(systemName: model.speech.isListening ? "mic.fill" : "mic.slash")
                    .foregroundStyle(model.speech.isListening ? accent : .secondary)
                    .frame(width: 16)
                HStack(spacing: 3) {
                    ForEach(0..<20) { index in
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Double(index) / 20 < model.speech.level ? accent : ink.opacity(0.09))
                            .frame(height: 11)
                    }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Microphone input level")
            if !model.speech.transcript.isEmpty {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "ear").foregroundStyle(.secondary).frame(width: 16)
                    Text(String(model.speech.transcript.suffix(120)))
                        .font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(4)
                }
                .padding(8)
                .background(.white.opacity(0.6), in: RoundedRectangle(cornerRadius: 8))
                .help("What the recognizer heard most recently")
            }
        }
    }

    private func shortcut(_ icon: String, _ title: LocalizedStringKey, _ key: String, ids: [UInt32]) -> some View {
        let unavailable = !model.unavailableShortcuts.isDisjoint(with: ids)
        return HStack(spacing: 8) {
            Image(systemName: icon).frame(width: 16).foregroundStyle(.secondary)
            Text(title).lineLimit(1)
            if unavailable {
                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Palette.caution)
                    .help("Another app already uses this shortcut. Use the menu bar icon instead.")
            }
            Spacer()
            HStack(spacing: 3) { keycap("⌃"); keycap("⌥"); keycap(key) }
                .opacity(unavailable ? 0.4 : 1)
        }
        .font(.system(size: 11))
    }

    private func keycap(_ key: String) -> some View {
        Text(key)
            .font(.system(size: 10, weight: .medium, design: .rounded)).lineLimit(1).fixedSize()
            .padding(.horizontal, 5).frame(minWidth: 18, minHeight: 18)
            .background(.white, in: RoundedRectangle(cornerRadius: 4))
            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(ink.opacity(0.15)))
            .shadow(color: .black.opacity(0.08), radius: 0, y: 1)
    }

    private func sectionLabel(_ text: LocalizedStringKey) -> some View {
        Text(text).font(.system(size: 10, weight: .semibold, design: .monospaced)).tracking(1.3).foregroundStyle(.secondary)
    }

    private func iconSlider(_ title: LocalizedStringKey, _ value: String, value binding: Binding<Double>, range: ClosedRange<Double>,
                            low: String, high: String) -> some View {
        VStack(spacing: 3) {
            HStack {
                Text(title)
                Spacer()
                Text(value).monospacedDigit().foregroundStyle(.secondary)
            }.font(.system(size: 11))
            Slider(value: binding, in: range) {
                Text(title)
            } minimumValueLabel: {
                Image(systemName: low).foregroundStyle(.secondary)
            } maximumValueLabel: {
                Image(systemName: high).foregroundStyle(.secondary)
            }
            .labelsHidden()
        }
    }

    // MARK: Status

    private var statusBar: some View {
        HStack(spacing: 9) {
            if model.document.cues.isEmpty && !model.speech.isListening && model.speech.actionRequired == nil {
                Image(systemName: "text.page").foregroundStyle(.secondary).frame(width: 19)
                Text("Add a script to begin").font(.system(size: 12))
            } else {
                SpeechStateIcon(phase: model.speech.phase)
                Text(model.speech.status).font(.system(size: 12)).lineLimit(1)
            }
            if let progress = model.speech.setupProgress {
                ProgressView(value: progress).frame(width: 120)
                Text(verbatim: "\(Int(progress * 100))%").font(.system(size: 11, design: .monospaced)).foregroundStyle(.secondary)
            }
            if let action = model.speech.actionRequired {
                Button(action.localizedActionTitle) { NSWorkspace.shared.open(action.settingsURL) }
                    .buttonStyle(.borderedProminent).controlSize(.small)
            }
            Spacer()
            if model.speech.isListening {
                Label("Record in Photo Booth when ready", systemImage: "record.circle")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
            }
        }
        .frame(minHeight: 22)
    }
}

/// A live miniature of the prompter over a camera frame. Drag it to change the height;
/// double-click to recenter.
struct OverlayPreview: View {
    @ObservedObject var model: PrompterModel
    private let frame = CGSize(width: 252, height: 176)
    /// The overlay controller caps its width at a 1,100-point Photo Booth window.
    private let scale = 252.0 / 1100

    var body: some View {
        let width = min(model.overlayWidth, 1100) * scale
        let fullHeight = model.displaysReadingGuide
            ? min(720, model.fontSize * 8 + (model.showNext ? 220 : 95))
            : min(540, model.fontSize * 6 + (model.showNext ? 170 : 65))
        let textSize = max(5, model.fontSize * scale)
        ZStack {
            LinearGradient(colors: [Color(white: 0.34), Color(white: 0.16)], startPoint: .top, endPoint: .bottom)
            Image(systemName: "person.fill").font(.system(size: 100)).foregroundStyle(.white.opacity(0.14)).offset(y: 46)
            VStack(spacing: textSize * 0.6) {
                if let cue = model.currentCue {
                    cueText(cue, size: textSize, split: true)
                    if model.showNext, let next = model.nextCue { cueText(next, size: textSize, split: false) }
                } else {
                    Text("Your script appears here").font(.system(size: textSize, weight: .semibold))
                }
            }
            .foregroundStyle(.white).multilineTextAlignment(.center)
            .shadow(color: .black.opacity(0.8), radius: 1)
            .padding(.horizontal, 7)
            .frame(width: width, height: fullHeight * scale)
            .background(.black.opacity(model.shade), in: RoundedRectangle(cornerRadius: 5))
            .overlay {
                if !model.clickThrough {
                    RoundedRectangle(cornerRadius: 5).strokeBorder(.white.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                }
            }
            .offset(y: -model.verticalOffset * scale)
            .gesture(DragGesture(minimumDistance: 1).onChanged { drag in
                guard model.followPhotoBooth else { return }
                let start = model.previewDragStart ?? model.verticalOffset
                model.previewDragStart = start
                model.verticalOffset = min(300, max(-300, start - drag.translation.height / scale))
            }.onEnded { _ in model.previewDragStart = nil })
            .onTapGesture(count: 2, perform: model.recenter)
        }
        .frame(width: frame.width, height: frame.height)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(alignment: .bottomTrailing) {
            Image(systemName: "arrow.up.and.down").font(.system(size: 10, weight: .bold))
                .foregroundStyle(.white.opacity(0.7)).padding(7)
        }
        .help("Live preview · Drag the prompter up or down · Double-click to recenter")
        .accessibilityLabel("Prompter preview")
    }

    private func cueText(_ cue: ScriptCue, size: Double, split: Bool) -> some View {
        let parts = split ? cue.split(at: model.position) : (read: "", unread: cue.text)
        return VStack(spacing: 1) {
            Text("\(Text(parts.read).foregroundStyle(.white.opacity(0.38)))\(Text(parts.unread))")
                .font(.system(size: size, weight: .semibold)).lineLimit(2)
            if model.displaysReadingGuide, let reading = cue.reading {
                Text(reading).font(.system(size: max(4, size * 0.52), weight: .medium)).lineLimit(1)
            }
        }
    }
}

private struct TitleOrIconLabelStyle: LabelStyle {
    let showsTitle: Bool
    func makeBody(configuration: Configuration) -> some View {
        if showsTitle { Label(configuration) } else { configuration.icon }
    }
}

private extension LabelStyle where Self == TitleOrIconLabelStyle {
    static func titleOrIcon(_ showsTitle: Bool) -> TitleOrIconLabelStyle { TitleOrIconLabelStyle(showsTitle: showsTitle) }
}

/// A switch that keeps its on/off colors even when the window is not focused.
private struct PillSwitchStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            HStack(spacing: 8) {
                configuration.label
                Spacer()
                Capsule()
                    .fill(configuration.isOn ? Palette.accent : Palette.ink.opacity(0.18))
                    .frame(width: 34, height: 20)
                    .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                        Circle().fill(.white).padding(2).shadow(color: .black.opacity(0.15), radius: 1, y: 1)
                    }
                    .animation(.easeOut(duration: 0.15), value: configuration.isOn)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(configuration.isOn ? "On" : "Off")
    }
}
