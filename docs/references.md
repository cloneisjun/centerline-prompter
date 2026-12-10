# Design references and implementation choices

The original research was conducted on November 30, 2026, using GitHub READMEs and license information. These notes are not a recognition-accuracy comparison based on installing each app.

| Project | Documented features | Relevance to Centerline |
| --- | --- | --- |
| [Textream](https://github.com/f/textream), MIT | macOS, live speech-position tracking, floating windows, top-of-screen overlay, manual navigation | Closest product reference; separates overlay presentation from speech tracking |
| [Notchy](https://github.com/lucianodiisouza/notchy-desktop-macos), MIT | SwiftUI and AppKit, notch prompter, separate volume-driven scrolling and word-tracking modes | Illustrates the difference between scrolling when sound is detected and tracking the actual script position |
| [PromptPad](https://github.com/Yukk1No/promptpad), MIT | iOS/Android, four-language support documented in its README, speech-to-script matching | Highlights language-specific spacing and recognition-error handling; not a macOS overlay app |

Centerline is an independent Swift implementation focused on Photo Booth positioning, click-through controls, and four automatically detected script languages. Its interface is now English. Source files from the projects above are not included; their feature descriptions informed the design.

## Pinyin conversion

The browser bundle of [pinyin-pro](https://github.com/zh-lx/pinyin-pro) 3.29.5 (MIT) is included and runs in macOS JavaScriptCore. Conversion needs neither a network connection nor Node.js. Whole sentences are converted before wrapping to preserve context for polyphonic characters and tone marks. See [third-party notices](../THIRD_PARTY_NOTICES.md) for the exact bundled file and license.

## Apple documentation

Current recognition, since v0.3:

- [SpeechAnalyzer](https://developer.apple.com/documentation/speech/speechanalyzer): continuous on-device audio analysis.
- [SpeechTranscriber](https://developer.apple.com/documentation/speech/speechtranscriber): transcription with fast and volatile results.
- [AssetInventory](https://developer.apple.com/documentation/speech/assetinventory): language-model installation.

Overlay APIs:

- [NSPanel nonactivatingPanel](https://developer.apple.com/documentation/appkit/nswindow/stylemask-swift.struct/nonactivatingpanel): a panel that does not take activation away from another app.
- [ignoresMouseEvents](https://developer.apple.com/documentation/appkit/nswindow/ignoresmouseevents): click-through behavior.

Historical recognition references, used before the v0.3 migration:

- [SFSpeechRecognizer](https://developer.apple.com/documentation/speech/sfspeechrecognizer): locale-specific recognition, availability, and request duration.
- [supportedLocales](https://developer.apple.com/documentation/speech/sfspeechrecognizer/supportedlocales()): language support versus runtime availability.
- [SFSpeechRecognitionRequest](https://developer.apple.com/documentation/speech/sfspeechrecognitionrequest): on-device requirements, partial results, and recognition hints.
- [Speech recognition authorization](https://developer.apple.com/documentation/speech/sfspeechrecognizer/requestauthorization(_:)): purpose strings and permission requests.
