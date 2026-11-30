# 오픈소스 조사와 구현 선택

확인일: 2026-11-30. GitHub의 README와 라이선스 정보를 확인했습니다. 직접 설치해 인식 정확도를 비교한 결과는 아닙니다.

| 프로젝트 | 확인한 기능 | 이번 요구와의 관계 |
| --- | --- | --- |
| [Textream](https://github.com/f/textream), MIT | macOS, 실시간 발화 위치 추적, 떠 있는 창, 화면 상단 오버레이, 수동 이동 | 가장 가까운 기존 제품. 오버레이와 발화 추적을 별도 기능으로 설계하는 참고 사례 |
| [Notchy](https://github.com/lucianodiisouza/notchy-desktop-macos), MIT | SwiftUI + AppKit, 노치 프롬프터, 음성 크기 기반 스크롤과 단어 추적 모드 구분 | ‘소리가 나면 스크롤’과 ‘실제 대본 위치 추적’을 구분하는 참고 사례 |
| [PromptPad](https://github.com/Yukk1No/promptpad), MIT | iOS/Android용, 네 언어 지원을 README에서 명시, 발화와 대본 매칭 | 언어별 공백 유무와 오인식 처리가 필요함을 보여 주는 사례. macOS 오버레이 앱은 아님 |

Centerline은 Photo Booth 창 중앙, 클릭 통과, 한국어 UI, 필요한 네 언어 선택에 범위를 맞춘 독립 Swift 구현입니다. 위 프로젝트의 소스 파일을 포함하지 않았습니다. 기능 소개와 문서에서 설계 방향을 참고했습니다.

## 병음 변환

[pinyin-pro](https://github.com/zh-lx/pinyin-pro) 3.29.5 (MIT)의 브라우저용 번들을 포함합니다. macOS JavaScriptCore 안에서 실행하므로 변환 시 인터넷이나 Node.js가 필요하지 않습니다. 문맥에 맞는 다음자 발음과 성조를 사용하고, 화면 줄 나눔 전에 문장 전체를 변환해 발음 문맥을 유지합니다. 정확한 파일과 라이선스 정보는 [외부 코드 고지](../THIRD_PARTY_NOTICES.md)에 있습니다.

## Apple 공식 문서

- [SFSpeechRecognizer](https://developer.apple.com/documentation/speech/sfspeechrecognizer): 언어별 인식기, 서비스 사용 가능 여부, 인식 요청 길이 제한.
- [supportedLocales](https://developer.apple.com/documentation/speech/sfspeechrecognizer/supportedlocales()): 언어 지원과 실제 가용성은 다름.
- [SFSpeechRecognitionRequest](https://developer.apple.com/documentation/speech/sfspeechrecognitionrequest): `requiresOnDeviceRecognition`, 부분 결과, 인식 힌트.
- [Speech recognition authorization](https://developer.apple.com/documentation/speech/sfspeechrecognizer/requestauthorization(_:)): 사용 목적 설명과 권한 요청.
- [NSPanel nonactivatingPanel](https://developer.apple.com/documentation/appkit/nswindow/stylemask-swift.struct/nonactivatingpanel): 다른 앱의 활성 상태를 빼앗지 않는 패널.
- [ignoresMouseEvents](https://developer.apple.com/documentation/appkit/nswindow/ignoresmouseevents): 클릭 통과.

v0.3부터 macOS 26 이상의 [SpeechAnalyzer](https://developer.apple.com/documentation/speech/speechanalyzer)와 [SpeechTranscriber](https://developer.apple.com/documentation/speech/speechtranscriber)를 사용합니다. [AssetInventory](https://developer.apple.com/documentation/speech/assetinventory)로 필요한 언어 모델을 설치하며, volatile/fast 결과를 연속으로 처리합니다. 위 SFSpeechRecognizer 자료는 초기 버전의 참고 기록입니다.
