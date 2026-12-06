import SwiftUI
import PrompterCore

private let ink = Color(red: 0.16, green: 0.18, blue: 0.18)
private let paper = Color(red: 0.97, green: 0.96, blue: 0.93)
private let accent = Color(red: 0.72, green: 0.30, blue: 0.17)

struct EditorView: View {
    @ObservedObject var model: PrompterModel

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Centerline").font(.system(size: 32, weight: .regular, design: .serif))
                    Text("Eyes on the camera. Read at your own pace.").font(.system(size: 12)).foregroundStyle(.secondary)
                }
                Spacer()
                Button { model.openPhotoBooth() } label: { Label("Open Photo Booth", systemImage: "camera") }
                    .controlSize(.large)
                Button { model.setOverlay(!model.overlayVisible) } label: {
                    Label(model.overlayVisible ? "Hide Prompter" : "Show Prompter", systemImage: "rectangle.on.rectangle")
                }.controlSize(.large)
            }.padding(.horizontal, 28).padding(.vertical, 23)
            Divider()
            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text("SCRIPT").font(.system(size: 11, weight: .semibold, design: .monospaced)).tracking(1.5)
                        Spacer()
                        Button("Import", action: model.importScript).buttonStyle(.plain).foregroundStyle(.secondary)
                        Button("Save", action: model.exportScript).buttonStyle(.plain).foregroundStyle(.secondary)
                    }
                    HStack(spacing: 12) {
                        Picker("Language", selection: $model.language) {
                            ForEach(ScriptLanguage.allCases) { language in Text(language.title).tag(language) }
                        }.frame(maxWidth: 260)
                        Spacer()
                        Button("Sample Script") { model.confirmSample = true }.font(.system(size: 12))
                    }
                    if model.previewCues {
                        ScrollViewReader { proxy in
                            ScrollView {
                                LazyVStack(alignment: .leading, spacing: 10) {
                                    ForEach(model.document.cues) { cue in
                                        Button { model.seek(index: cue.id) } label: {
                                            HStack(alignment: .top, spacing: 13) {
                                                Text(String(format: "%02d", cue.id + 1)).font(.system(size: 11, design: .monospaced)).foregroundStyle(.secondary).frame(width: 22)
                                                VStack(alignment: .leading, spacing: 6) {
                                                    Text(cue.text).font(.system(size: 19))
                                                    if model.displaysPinyin, let pinyin = cue.pinyin {
                                                        Text(pinyin).font(.system(size: 14)).foregroundStyle(.secondary)
                                                    }
                                                }.multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
                                            }.padding(14).background(cue.id == model.currentIndex ? accent.opacity(0.10) : .clear, in: RoundedRectangle(cornerRadius: 9))
                                        }.buttonStyle(.plain).id(cue.id)
                                    }
                                }.padding(6)
                            }.onChange(of: model.currentIndex) { _, index in
                                withAnimation { proxy.scrollTo(index, anchor: .center) }
                            }
                        }.background(.white.opacity(0.72), in: RoundedRectangle(cornerRadius: 12))
                    } else {
                        TextEditor(text: $model.script)
                            .font(.system(size: 20)).lineSpacing(9)
                            .scrollContentBackground(.hidden).padding(14)
                            .background(.white.opacity(0.78), in: RoundedRectangle(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(ink.opacity(0.08)))
                            .accessibilityLabel("Prompter script")
                    }
                    HStack {
                        Text("\(model.document.cues.count) cues · Saved on this Mac").font(.system(size: 11)).foregroundStyle(.secondary)
                        Spacer()
                        Toggle("Cue View", isOn: $model.previewCues).toggleStyle(.checkbox).font(.system(size: 12))
                    }
                    transport
                }.padding(26).frame(minWidth: 460, maxWidth: .infinity)
                Divider()
                ScrollView {
                    VStack(alignment: .leading, spacing: 23) {
                        sectionLabel("OVERLAY")
                        VStack(alignment: .leading, spacing: 15) {
                            slider("Font Size", value: $model.fontSize, range: 24...64, suffix: "pt")
                            slider("Background Opacity", value: $model.shade, range: 0...0.75, percent: true)
                            slider("Overlay Width", value: $model.overlayWidth, range: 360...1000, suffix: "px")
                            slider("Vertical Offset", value: $model.verticalOffset, range: -300...300, suffix: "px")
                        }
                        VStack(alignment: .leading, spacing: 11) {
                            Toggle("Preview Next Sentence", isOn: $model.showNext)
                            if model.language == .chinese {
                                Toggle("Show Pinyin Below Text", isOn: $model.showPinyin)
                                Text("Pinyin with tone marks appears automatically, including in Cue View.")
                                    .font(.system(size: 11)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                            }
                            Toggle("Follow Photo Booth", isOn: $model.followPhotoBooth)
                            Toggle("Click-through", isOn: $model.clickThrough)
                            Text(model.placement).font(.system(size: 11)).foregroundStyle(.secondary)
                            Text("To reposition the overlay, turn off Follow Photo Booth and Click-through, then drag the text area.")
                                .font(.system(size: 11)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                            Button("Recenter") { model.verticalOffset = 0; model.overlay?.center() }
                        }.font(.system(size: 12)).toggleStyle(.checkbox)
                        Divider()
                        sectionLabel("SPEECH TRACKING")
                        VStack(alignment: .leading, spacing: 10) {
                            Text(model.speech.capability(for: model.language)).font(.system(size: 12, weight: .medium)).fixedSize(horizontal: false, vertical: true)
                            Text("All four languages run on your Mac. Internet is only needed to download language models. Your speech and script stay on-device while reading.")
                                .font(.system(size: 11)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                            HStack(spacing: 3) {
                                ForEach(0..<22) { index in
                                    RoundedRectangle(cornerRadius: 2).fill(Double(index) / 22 < model.speech.level ? accent : ink.opacity(0.09)).frame(height: 11)
                                }
                            }.accessibilityLabel("Microphone input level")
                            if !model.speech.transcript.isEmpty {
                                Text("Heard: \(String(model.speech.transcript.suffix(120)))")
                                    .font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(4)
                            }
                        }
                        Divider()
                        VStack(alignment: .leading, spacing: 7) {
                            sectionLabel("GLOBAL SHORTCUTS")
                            shortcut("Start / Pause", "⌃⌥ Space")
                            shortcut("Previous / Next Cue", "⌃⌥ ← / →")
                            shortcut("Show / Hide Prompter", "⌃⌥ O")
                            shortcut("Toggle Click-through", "⌃⌥ L")
                        }
                    }.padding(24)
                }.frame(width: 300)
            }
            Divider()
            HStack {
                Circle().fill(model.speech.isListening ? accent : ink.opacity(0.3)).frame(width: 6, height: 6)
                Text(model.speech.status).font(.system(size: 12)).lineLimit(2)
                if let action = model.speech.actionRequired {
                    Button("Open Dictation Settings") { NSWorkspace.shared.open(action.settingsURL) }
                        .font(.system(size: 12))
                }
                Spacer()
                Text(model.speech.isListening ? model.speech.route : "Start recording in Photo Booth")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
            }.padding(.horizontal, 28).padding(.vertical, 13)
        }
        .foregroundStyle(ink).background(paper).tint(accent)
        .frame(minWidth: 920, minHeight: 670)
        .preferredColorScheme(.light)
        .alert("Replace with the sample script?", isPresented: $model.confirmSample) {
            Button("Cancel", role: .cancel) {}
            Button("Replace") { model.script = model.language.sample }
        } message: { Text("This replaces your current script with the sample for the selected language. Save your script first if you want to keep it.") }
        .alert("Please Check", isPresented: Binding(get: { model.fileError != nil }, set: { if !$0 { model.fileError = nil } })) {
            Button("OK") { model.fileError = nil }
        } message: { Text(model.fileError ?? "") }
    }

    private var transport: some View {
        HStack(spacing: 10) {
            Button { model.seek(index: 0) } label: { Image(systemName: "backward.end") }.help("Back to Start")
            Button(action: model.previous) { Image(systemName: "chevron.left") }.help("Previous Cue")
            Button(action: model.toggleListening) {
                Label(model.speech.isStarting ? "Cancel Setup" : model.speech.isListening ? "Pause" : "Start Reading",
                      systemImage: model.speech.isListening || model.speech.isStarting ? "pause.fill" : "mic.fill")
                    .frame(minWidth: 126)
            }.buttonStyle(.borderedProminent).controlSize(.large).disabled(model.document.cues.isEmpty)
            Button(action: model.next) { Image(systemName: "chevron.right") }.help("Next Cue")
            Spacer()
            Text("\(Int(model.progress * 100))%").font(.system(size: 12, design: .monospaced)).foregroundStyle(.secondary)
            ProgressView(value: model.progress).frame(width: 80)
        }.buttonStyle(.bordered).controlSize(.large)
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text).font(.system(size: 10, weight: .semibold, design: .monospaced)).tracking(1.3).foregroundStyle(.secondary)
    }
    private func shortcut(_ title: String, _ keys: String) -> some View {
        HStack { Text(title); Spacer(); Text(keys).font(.system(size: 11, design: .monospaced)) }.font(.system(size: 11)).foregroundStyle(.secondary)
    }
    private func slider(_ title: String, value: Binding<Double>, range: ClosedRange<Double>, suffix: String = "", percent: Bool = false) -> some View {
        VStack(spacing: 5) {
            HStack { Text(title); Spacer(); Text("\(Int(value.wrappedValue * (percent ? 100 : 1)))\(percent ? "%" : suffix)").monospacedDigit().foregroundStyle(.secondary) }.font(.system(size: 12))
            Slider(value: value, in: range)
        }
    }
}
