<p align="center">
  <img src="docs/images/app-icon.png" width="104" height="104" alt="Centerline app icon">
</p>

<h1 align="center">Centerline</h1>

<p align="center"><strong>Eyes on the camera. Read at your own pace.</strong></p>
<p align="center">A native macOS teleprompter that follows your speech over Photo Booth.</p>
<p align="center">macOS 26+ · On-device recognition · English, Korean, Japanese & Chinese</p>
<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue.svg" alt="License: MIT"></a>
</p>
<p align="center">
  <a href="#quick-start">Quick start</a> ·
  <a href="#what-you-can-do">Features</a> ·
  <a href="#photo-booth-demo">Watch demo</a> ·
  <a href="#troubleshooting">Troubleshooting</a>
</p>

## Photo Booth demo

### English

<p align="center">
  <img src="docs/images/photo-booth-demo.gif" width="800" alt="Animated demonstration of Centerline floating over Photo Booth: spoken words fade and the next sentence scrolls into place while the speaker stays visible">
</p>
<p align="center"><strong>Your camera preview stays visible. The script follows your voice.</strong><br>
<a href="docs/images/photo-booth-demo.gif">Open GIF</a></p>

Centerline keeps your script near the camera while you record. It matches the words you say, dims the text you have read, and brings the next sentence into place. Pause, slow down, or rehearse a line at your own pace.

The English demo replays recorded footage through Centerline’s speech-following overlay. The clips below use Hyeongjun’s recorded Clone introductions and the same native overlay, with reading progress replayed from caption timings. They illustrate the reading experience, not a live recognition benchmark. Each GIF loops for 10 seconds at 800 × 560; the Photo Booth gallery is cropped out. The interface is English; the script language is your choice.

### Japanese · 日本語

<p align="center">
  <img src="docs/images/photo-booth-demo-ja.gif" width="800" alt="Japanese demo: Hyeongjun introduces Clone as the native overlay fades spoken text and scrolls to how Clone learns your judgment and predicts your next prompt">
</p>
<p align="center"><strong>「Cloneは、あなたの判断を学習して…」</strong><br>
<a href="docs/images/photo-booth-demo-ja.gif">Open Japanese GIF</a></p>

### Simplified Chinese · 简体中文

<p align="center">
  <img src="docs/images/photo-booth-demo-zh-cn.gif" width="800" alt="Simplified Chinese demo with pinyin: Hyeongjun introduces himself as a Clone cofounder and describes the AI research company">
</p>
<p align="center"><strong>「我是 Clone 的共同创办人。」</strong><br>
<a href="docs/images/photo-booth-demo-zh-cn.gif">Open Simplified Chinese GIF</a></p>

### Traditional Chinese input · 繁體中文輸入

<p align="center">
  <img src="docs/images/photo-booth-demo-zh-tw.gif" width="800" alt="Traditional Chinese input demo: Hyeongjun describes Clone-in-the-Loop; Centerline normalizes the script to Simplified Chinese and displays pinyin">
</p>
<p align="center"><strong>「我們想做的，就是 Clone-in-the-Loop。」</strong><br>
<a href="docs/images/photo-booth-demo-zh-tw.gif">Open Traditional Chinese input GIF</a></p>

Centerline converts Traditional Chinese input to Simplified Chinese for display and recognition; this clip shows that behavior, with pinyin enabled. The two Chinese clips use different excerpts from the same Mandarin recording.

## What you can do

| Feature | In practice |
| --- | --- |
| **Follow your speech** | Spoken words advance the script. Silence holds your place, completed text fades, and the next sentence stays visible. |
| **Stay near the camera** | Float the prompter over Photo Booth, follow its window center, adjust the offset, or drag it into place. Click-through keeps the camera controls accessible. |
| **Read in four languages** | Choose English, Korean, Japanese, or Simplified Chinese, with a ready-to-read sample for each. |
| **Get Chinese reading support** | Tone-marked pinyin appears below the current and upcoming text and in Cue View. Traditional Chinese input is displayed as Simplified Chinese. |
| **Rehearse and recover your place** | Click any cue, go back or forward, restart from the beginning, and watch reading progress. Global shortcuts work while another app is active. |
| **Keep drafts on your Mac** | Import and export text files, resume an automatically saved draft, and use Apple’s local speech models without an API key or subscription. |

## Quick start

### 1. Build the app

You need **macOS 26 or later** and Apple’s Command Line Tools with a Swift SDK that includes `SpeechAnalyzer`. If the tools are not installed, run `xcode-select --install` first.

```sh
git clone https://github.com/cloneisjun/centerline-prompter.git
cd centerline-prompter
./scripts/build-app.sh
open build/Centerline.app
```

The script creates `build/Centerline.app` with a local ad-hoc signature. You can move it into your Applications folder after building. There is no notarized installer in this repository. Rebuilding may require granting macOS permissions again.

### 2. Prepare the script

Paste your text, use **Import**, or choose **Sample Script**. Select its **Language** before starting. Each session uses one language; mixed-language auto-detection and translation are not supported.

### 3. Record in Photo Booth

1. Click **Open Photo Booth**. The prompter appears over its window.
2. Click **Start Reading** and allow microphone access. The first use of a language may download its on-device model.
3. Select video mode in Photo Booth and start recording there.
4. Read naturally. Pause with the overlay button or **Control + Option + Space**.

**Centerline displays the script; Photo Booth records the video.** The prompter is a separate window, so its text is not composited into Photo Booth’s camera recording. Screen recording or screen sharing can include the overlay.

## The prompter

The floating overlay sits over Photo Booth, as shown above. It stays visible while you use the camera controls and tracks your speech without a fixed scrolling speed.

- **Font Size, Background Opacity, Overlay Width, Vertical Offset:** tune the text and placement to your camera setup.
- **Follow Photo Booth:** follows the center of the visible window. It does not detect the exact camera preview area, so adjust the vertical offset if necessary.
- **Click-through:** lets clicks reach Photo Booth while the overlay’s start/pause button remains clickable.
- **Preview Next Sentence:** moves upcoming text into place as you read. Turn it off to keep the current cue centered.
- **Manual placement:** turn off Follow Photo Booth and Click-through, then drag the text area. Use **Recenter** to center it again.

Line wrapping stays fixed during reading, with a single forward-moving scroll position. Resizing or changing font size reflows cues while preserving your place. Closing the editor leaves the menu bar controls available; pause or quit to turn off the microphone.

## Prepare and rehearse

### Scripts and files

- **Import** opens UTF-8 plain-text or Markdown files up to 300 KB. Markdown is read as plain text, so remove headings or stage directions you do not want to say.
- **Save** exports your script as a text file. The current draft also saves automatically and is restored on the next launch.
- **Cue View** turns the script into clickable sections. Select a cue to start there, or use the previous/next buttons. The progress indicator shows how far you have read.
- The app pauses automatically at the end of the script. **Start Reading** then restarts from the beginning.
- Editing the script or changing its language pauses speech tracking and resets the reading position. Only the first 50,000 characters are displayed; split longer scripts into smaller files.

<details>
<summary><strong>See the script editor and overlay controls</strong></summary>

<p><img src="docs/images/editor.jpg" width="960" alt="Centerline’s English script editor with the sample script, overlay controls, language selector, and Start Reading button"></p>

Prepare your script and adjust the overlay before recording. This screenshot uses the bundled English sample.

</details>

<details>
<summary><strong>See Cue View with Chinese pinyin</strong></summary>

<p><img src="docs/images/cue-view.jpg" width="960" alt="Centerline Cue View showing numbered Chinese sentences with tone-marked pinyin and the Show Pinyin Below Text option"></p>

Click any numbered sentence to choose your starting point. Pinyin is generated offline and helps with pronunciation; it is not part of the text matched against your speech. The **Show Pinyin Below Text** option applies to the current sentence, upcoming text, and Cue View.

</details>

[Sample scripts](docs/sample-scripts.md) take roughly 30–60 seconds each. Try a pause and a change of pace to check tracking before recording. Check proper names and uncommon Chinese polyphonic words separately.

### Keyboard shortcuts

| Action | Shortcut |
| --- | --- |
| Start / pause speech tracking | Control + Option + Space |
| Previous / next cue | Control + Option + ← / → |
| Show / hide prompter | Control + Option + O |
| Toggle click-through | Control + Option + L |
| Open script editor | Command + 1, while Centerline is active |

## Privacy and local speech

All four languages use Apple’s `SpeechAnalyzer` and `SpeechTranscriber` on your Mac, without a server recognition fallback. Internet is needed to download a language model the first time. Your speech and script hints stay on-device during reading.

- Audio files are not saved. Recognition results remain in memory while the app runs.
- The draft lives at `~/Library/Application Support/Centerline/draft.txt`.
- Preferences use the `dev.hyeongjun.centerline` macOS defaults domain.
- No API key, npm installation, or paid speech-service account is required.

Recognition runs continuously and attempts to recover after input or transcription stalls. Recent speech is realigned to nearby cues after omissions or recognition errors, with limits on repeated-sentence jumps. Numbers, names, Japanese kanji/kana differences, and substantial paraphrases can still cause mismatches. Write close to the words you intend to say, and use manual cue navigation when needed.

## Troubleshooting

| What you see | What to try |
| --- | --- |
| Microphone permission is required | Enable Centerline in **System Settings → Privacy & Security → Microphone**, then start again. |
| Dictation is disabled | Use **Open Dictation Settings**, enable macOS Dictation, and retry. |
| The model is downloading | Keep an internet connection for the first download of that language. Subsequent reading uses the installed model. |
| The script is not advancing | Check the language, microphone meter, and recognized text in **Speech Tracking**. Select your current cue and read the script’s actual words. |
| The overlay is off-center | Adjust Vertical Offset. For manual placement, turn off Follow Photo Booth and Click-through, then drag the overlay. |
| You cannot click Photo Booth | Enable Click-through. The prompter’s own start/pause control stays available. |
| A shortcut is already in use | Use the editor or Centerline’s menu bar icon, or resolve the conflicting shortcut in the other app. |

You can inspect bundled resources and model availability without opening the microphone:

```sh
build/Centerline.app/Contents/MacOS/Centerline --diagnose
```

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

## License

Centerline is released under the [MIT License](LICENSE). Bundled third-party code keeps its own license; see [third-party notices](THIRD_PARTY_NOTICES.md).
