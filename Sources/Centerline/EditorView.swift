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
                    Text("시선은 카메라에, 속도는 나에게.").font(.system(size: 12)).foregroundStyle(.secondary)
                }
                Spacer()
                Button { model.openPhotoBooth() } label: { Label("Photo Booth 열기", systemImage: "camera") }
                    .controlSize(.large)
                Button { model.setOverlay(!model.overlayVisible) } label: {
                    Label(model.overlayVisible ? "프롬프터 숨기기" : "프롬프터 띄우기", systemImage: "rectangle.on.rectangle")
                }.controlSize(.large)
            }.padding(.horizontal, 28).padding(.vertical, 23)
            Divider()
            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text("SCRIPT / 대본").font(.system(size: 11, weight: .semibold, design: .monospaced)).tracking(1.5)
                        Spacer()
                        Button("불러오기", action: model.importScript).buttonStyle(.plain).foregroundStyle(.secondary)
                        Button("저장", action: model.exportScript).buttonStyle(.plain).foregroundStyle(.secondary)
                    }
                    HStack(spacing: 12) {
                        Picker("읽을 언어", selection: $model.language) {
                            ForEach(ScriptLanguage.allCases) { language in Text(language.title).tag(language) }
                        }.frame(maxWidth: 260)
                        Spacer()
                        Button("예제 대본") { model.confirmSample = true }.font(.system(size: 12))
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
                            .accessibilityLabel("프롬프터 대본")
                    }
                    HStack {
                        Text("\(model.document.cues.count)개 구간 · 이 Mac에 자동 저장").font(.system(size: 11)).foregroundStyle(.secondary)
                        Spacer()
                        Toggle("구간별 보기", isOn: $model.previewCues).toggleStyle(.checkbox).font(.system(size: 12))
                    }
                    transport
                }.padding(26).frame(minWidth: 460, maxWidth: .infinity)
                Divider()
                ScrollView {
                    VStack(alignment: .leading, spacing: 23) {
                        sectionLabel("OVERLAY / 화면")
                        VStack(alignment: .leading, spacing: 15) {
                            slider("글씨 크기", value: $model.fontSize, range: 24...64, suffix: "pt")
                            slider("배경 농도", value: $model.shade, range: 0...0.75, percent: true)
                            slider("글 영역 너비", value: $model.overlayWidth, range: 360...1000, suffix: "px")
                            slider("중앙에서 위아래", value: $model.verticalOffset, range: -300...300, suffix: "px")
                        }
                        VStack(alignment: .leading, spacing: 11) {
                            Toggle("다음 문장 미리 보기", isOn: $model.showNext)
                            if model.language == .chinese {
                                Toggle("본문 아래 한어병음 표시", isOn: $model.showPinyin)
                                Text("성조를 포함해 자동으로 표시합니다. ‘구간별 보기’에서도 확인할 수 있어요.")
                                    .font(.system(size: 11)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                            }
                            Toggle("Photo Booth 중앙 따라가기", isOn: $model.followPhotoBooth)
                            Toggle("클릭 통과", isOn: $model.clickThrough)
                            Text(model.placement).font(.system(size: 11)).foregroundStyle(.secondary)
                            Text("위치를 직접 옮기려면 중앙 따라가기와 클릭 통과를 끄고 글 영역을 드래그하세요.")
                                .font(.system(size: 11)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                            Button("중앙으로 재정렬") { model.verticalOffset = 0; model.overlay?.center() }
                        }.font(.system(size: 12)).toggleStyle(.checkbox)
                        Divider()
                        sectionLabel("VOICE / 음성 따라가기")
                        VStack(alignment: .leading, spacing: 10) {
                            Text(model.speech.capability(for: model.language)).font(.system(size: 12, weight: .medium)).fixedSize(horizontal: false, vertical: true)
                            Toggle("기기 내 인식만 허용", isOn: $model.onDeviceOnly).toggleStyle(.checkbox).font(.system(size: 12))
                            Text("기기 내 인식을 우선 사용합니다. 해당 모델이 없으면 마이크 음성과 대본의 인식 힌트가 Apple에 전송될 수 있습니다.")
                                .font(.system(size: 11)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                            HStack(spacing: 3) {
                                ForEach(0..<22) { index in
                                    RoundedRectangle(cornerRadius: 2).fill(Double(index) / 22 < model.speech.level ? accent : ink.opacity(0.09)).frame(height: 11)
                                }
                            }.accessibilityLabel("마이크 입력 수준")
                            if !model.speech.transcript.isEmpty {
                                Text("인식: \(String(model.speech.transcript.suffix(120)))")
                                    .font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(4)
                            }
                        }
                        Divider()
                        VStack(alignment: .leading, spacing: 7) {
                            sectionLabel("어느 앱에서든")
                            shortcut("시작 / 일시정지", "⌃⌥ Space")
                            shortcut("이전 / 다음 구간", "⌃⌥ ← / →")
                            shortcut("프롬프터 표시", "⌃⌥ O")
                            shortcut("클릭 통과 전환", "⌃⌥ L")
                        }
                    }.padding(24)
                }.frame(width: 300)
            }
            Divider()
            HStack {
                Circle().fill(model.speech.isListening ? accent : ink.opacity(0.3)).frame(width: 6, height: 6)
                Text(model.speech.status).font(.system(size: 12)).lineLimit(2)
                if let action = model.speech.actionRequired {
                    Button("받아쓰기 설정 열기") { NSWorkspace.shared.open(action.settingsURL) }
                        .font(.system(size: 12))
                }
                Spacer()
                Text(model.speech.isListening ? model.speech.route : "Photo Booth에서 녹화를 시작하세요")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
            }.padding(.horizontal, 28).padding(.vertical, 13)
        }
        .foregroundStyle(ink).background(paper).tint(accent)
        .frame(minWidth: 920, minHeight: 670)
        .preferredColorScheme(.light)
        .alert("예제 대본으로 바꿀까요?", isPresented: $model.confirmSample) {
            Button("취소", role: .cancel) {}
            Button("바꾸기") { model.script = model.language.sample }
        } message: { Text("현재 대본을 선택한 언어의 예제로 교체합니다. 필요한 대본은 먼저 저장해 주세요.") }
        .alert("확인이 필요합니다", isPresented: Binding(get: { model.fileError != nil }, set: { if !$0 { model.fileError = nil } })) {
            Button("확인") { model.fileError = nil }
        } message: { Text(model.fileError ?? "") }
    }

    private var transport: some View {
        HStack(spacing: 10) {
            Button { model.seek(index: 0) } label: { Image(systemName: "backward.end") }.help("처음으로")
            Button(action: model.previous) { Image(systemName: "chevron.left") }.help("이전 구간")
            Button(action: model.toggleListening) {
                Label(model.speech.isStarting ? "준비 취소" : model.speech.isListening ? "일시정지" : "말하며 시작",
                      systemImage: model.speech.isListening || model.speech.isStarting ? "pause.fill" : "mic.fill")
                    .frame(minWidth: 126)
            }.buttonStyle(.borderedProminent).controlSize(.large).disabled(model.document.cues.isEmpty)
            Button(action: model.next) { Image(systemName: "chevron.right") }.help("다음 구간")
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
