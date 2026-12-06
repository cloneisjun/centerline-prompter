# Centerline

A native macOS teleprompter that floats over Photo Booth and follows what you actually say. Keep your eyes near the camera and read at your own pace.

Centerline uses Apple’s on-device speech models for **English, Korean, Japanese, and Simplified Chinese**. It requires **macOS 26 or later**. The interface and first-launch language are English; you can select any supported script language.

## Build and run

Install Apple’s Command Line Tools with a Swift SDK that includes `SpeechAnalyzer`, then run:

```sh
git clone https://github.com/cloneisjun/centerline-prompter.git
cd centerline-prompter
./scripts/build-app.sh
open build/Centerline.app
```

The build script creates a locally ad-hoc-signed application. It does not create a Developer ID-signed or notarized distribution. Rebuilding the app can require granting macOS permissions again. No npm install, API key, or paid speech service is needed.

## Record a video

1. Open **Centerline** and paste your script, or choose **Sample Script**.
2. Select the script’s **Language**. One language is used per session; Centerline does not automatically detect or translate mixed-language speech.
3. Click **Open Photo Booth** to show the prompter over the Photo Booth window.
4. Click **Start Reading** and allow microphone access. The first use of a language may download its on-device speech model.
5. Switch Photo Booth to video mode and start recording there.

Spoken text fades as Centerline matches your speech to the script. The next sentence moves into place as you finish the current cue. Silence alone does not advance the script.

Photo Booth records the camera image, so the separate prompter window is not composited into its video. A screen recording can include the prompter; Centerline does not hide itself from screen sharing.

### Adjust the overlay

- Change **Font Size**, **Background Opacity**, **Overlay Width**, and **Vertical Offset**.
- **Follow Photo Booth** tracks the center of the visible Photo Booth window, not the exact camera preview area. Adjust the vertical offset if needed.
- **Click-through** lets clicks pass to Photo Booth. The overlay’s **Start Reading / Pause** button remains clickable.
- **Preview Next Sentence** keeps upcoming text visible. Scrolling begins after the midpoint of the current cue; turning this option off keeps the current cue centered.
- Line wrapping stays fixed while reading. A single forward-moving scroll position carries the script through cue boundaries without removing or fading unread sentences.
- To position the overlay manually, turn off **Follow Photo Booth** and **Click-through**, then drag the text area.
- Resizing or changing the font reflows cues while preserving the reading position. Word and phrase boundaries are preferred, and line lengths are balanced.
- Closing the editor leaves the menu bar controls and global shortcuts available. Pause or quit to turn off the microphone.

### Keyboard shortcuts

| Action | Shortcut |
| --- | --- |
| Start / pause speech tracking | Control + Option + Space |
| Previous / next cue | Control + Option + ← / → |
| Show / hide prompter | Control + Option + O |
| Toggle click-through | Control + Option + L |
| Open script editor | Command + 1, while Centerline is active |

In **Cue View**, click a sentence to start reading there. Editing the script or changing its language pauses recognition and resets the reading position. Use manual cue navigation if recognition loses your place.

### Sample scripts and Chinese pinyin

[Sample scripts](docs/sample-scripts.md) provide roughly 30–60 seconds of reading in each supported language. Try varying your pace and pausing mid-script to check tracking.

Chinese text is displayed in Simplified Chinese with tone-marked pinyin beneath each line. Pinyin also appears in the next-sentence preview and Cue View. Turn it off with **Show Pinyin Below Text**.

Paste only the Chinese script. Pinyin is generated offline from the bundled dictionary and is not part of speech matching. Traditional Chinese is displayed as Simplified Chinese. Check proper names and uncommon polyphonic words separately.

## Speech processing and storage

Centerline uses Apple’s `SpeechAnalyzer` and `SpeechTranscriber`. All four supported languages run on-device, with no server recognition fallback. Internet is needed for the initial language-model download; speech and script hints stay on-device during reading.

- Audio files are not saved. Recognition results remain in memory while the app is running.
- Your draft is saved automatically to `~/Library/Application Support/Centerline/draft.txt`.
- Preferences are stored in the `dev.hyeongjun.centerline` macOS defaults domain.
- Personal drafts and recognition logs are not part of this repository.
- Recognition runs continuously. The app reconnects if microphone input stops for more than three seconds, or audio arrives without recognition results for more than ten seconds. Up to four seconds of incoming audio are buffered during recovery.
- Recent speech is realigned to nearby cues after omissions or recognition errors. Repeated sentences are constrained to reduce accidental forward jumps.
- A sufficiently strong spoken prefix can advance even when the tentative ending is wrong. Unspoken sentence endings are not inferred.

Numbers and their spoken forms, names, Japanese kanji/kana differences, and substantial paraphrases can still cause mismatches. Write the script close to the words you intend to say.

If macOS reports that Dictation is disabled, use **Open Dictation Settings** to enable it and retry. For microphone permission errors, check **System Settings → Privacy & Security → Microphone**.

## Development and checks

```sh
# Core matching, multilingual resources, and scroll-motion regression checks
swift run PrompterCoreChecks

# AppKit layout and scrolling checks across languages and sizes
bash scripts/check-reading-surface.sh

# Audio ordering, buffering, and disposal during recovery
bash scripts/check-speech-audio.sh

# Inspect bundled resources and installed language models without a microphone
build/Centerline.app/Contents/MacOS/Centerline --diagnose

# Feed synthetic audio directly into the installed app, without speaker/mic use
python3 scripts/check-speech-recognition.py
python3 scripts/check-speech-recognition.py --language ja-JP --rotation 4

# Standalone local recognition checker, with audio supplied at real-time speed
bash scripts/build-local-speech-checks.sh
.build/local-speech-checks/LocalSpeechChecks ja-JP /tmp/voice.aiff /tmp/script.txt
```

The file-recognition script targets the installed app at `~/Applications/Centerline.app` by default; use `--app` to test another build. See [validation notes](docs/validation.md) for what has been checked and what still needs real-world testing.

### Project structure

- `Sources/PrompterCore`: language settings, text normalization, cue segmentation, and speech-to-script alignment.
- `Sources/Centerline`: SwiftUI editor, AppKit overlay, Apple Speech audio pipeline, and global shortcuts.
- `Tests`: core regression checks, AppKit layout checks, and audio/recognition checks.
- `scripts`: app bundle creation, icon generation, local signing, and validation helpers.

The bundled `pinyin-pro` 3.29.5 library runs in macOS JavaScriptCore. Its MIT license is included; see [third-party notices](THIRD_PARTY_NOTICES.md). Centerline’s prompter implementation is independent. [Design references](docs/references.md) document the projects and Apple APIs consulted.
