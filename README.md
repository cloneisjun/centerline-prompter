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

**Your camera preview stays visible. The script follows your voice.**

### English

<p align="center">
  <img src="docs/images/photo-booth-demo.gif" width="800" alt="Animated demonstration of Centerline floating over Photo Booth: spoken words fade and the next sentence scrolls into place while the speaker stays visible">
</p>

### More languages

Scroll horizontally to explore the demos →

<table>
  <tr>
    <th>Japanese · 日本語</th>
    <th>Simplified Chinese · 简体中文</th>
    <th>Traditional Chinese · 繁體中文</th>
  </tr>
  <tr>
    <td><img src="docs/images/photo-booth-demo-ja.gif" width="400" alt="Japanese demo: Hyeongjun introduces Clone as the native overlay fades spoken text and scrolls to how Clone learns your judgment and predicts your next prompt"></td>
    <td><img src="docs/images/photo-booth-demo-zh-cn.gif" width="400" alt="Simplified Chinese demo with pinyin: Hyeongjun introduces himself as a Clone cofounder and describes the AI research company"></td>
    <td><img src="docs/images/photo-booth-demo-zh-tw.gif" width="400" alt="Traditional Chinese demo with Zhuyin: Hyeongjun describes Clone-in-the-Loop while Traditional characters and Zhuyin pronunciation appear in the overlay"></td>
  </tr>
  <tr>
    <td>「Cloneは、あなたの判断を学習して…」</td>
    <td>「我是 Clone 的共同创办人。」</td>
    <td>「我們想做的，就是 Clone-in-the-Loop。」</td>
  </tr>
</table>

Centerline keeps your script near the camera while you record. It matches the words you say, dims the text you have read, and brings the next sentence into place. Pause, slow down, or rehearse a line at your own pace.

## What you can do

Everything happens in one window. The numbers match the table below.

<p align="center">
  <img src="docs/images/tour-editor.jpg" width="900" alt="Centerline’s script editor with numbered callouts: 1 the Edit and Cues switch, 2 the language badge showing A English, 3 Import, Save, and Samples, 4 Start Reading with the cue buttons, 5 the live prompter preview and sliders, 6 Photo Booth or Free placement and the lock, 7 Open Photo Booth and the Prompter button">
</p>

| | Control | What it does |
| :-: | --- | --- |
| **1** | **Edit / Cues** | Type or paste in **Edit**. **Cues** lists the script sentence by sentence so you can choose where to start. |
| **2** | **Language badge** | Shows the language detected from your script, such as **A English ✨**. There is nothing to set; click it only to correct a wrong guess. |
| **3** | **Import · Save · Samples** | Open a .txt or .md file, save the script, or load a ready-to-read sample in English, Korean, Japanese, or Chinese. Replacing a script shows **Undo**. |
| **4** | **Start Reading** | Starts following your voice. ⏮ returns to the start, ‹ › move one cue, and the bar on the right shows your progress. |
| **5** | **Live preview** | Shows the prompter over a camera frame while you change text size, background, and width. Drag the preview up or down to move the prompter. |
| **6** | **Photo Booth / Free · Locked** | Center the prompter on Photo Booth or place it anywhere. **Locked** lets your clicks reach Photo Booth underneath. |
| **7** | **Open Photo Booth · Prompter** | Opens Photo Booth with the prompter on top, or shows and hides the prompter. |

<table>
  <tr>
    <td width="50%"><img src="docs/images/feature-prompter.jpg" alt="The floating prompter at cue 4 of 11: the sentence already read is dimmed at the top, the current sentence is centered in white, the next sentence waits below, and a Start Reading button sits in the corner"></td>
    <td width="50%"><img src="docs/images/feature-cues.jpg" alt="Cues view of the English sample: three read sentences with check marks, the current sentence highlighted with a play mark, and numbered upcoming sentences"></td>
  </tr>
  <tr>
    <td valign="top"><strong>The prompter follows your speech.</strong> Text you have read fades, the current sentence stays in the middle, and the next one waits below. When you pause, it waits too. Start or pause with the button on the prompter itself.</td>
    <td valign="top"><strong>Start from any sentence.</strong> In <strong>Cues</strong>, ✓ marks what you have read and ▶ the current sentence. Click a sentence to continue from there.</td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/images/feature-language.jpg" alt="The language badge opened below A English: Detected: English, with tiles for English, 한국어, 日本語, 简体中文, and 繁體中文"></td>
    <td width="50%"><img src="docs/images/feature-app-language.jpg" alt="The Centerline menu with App Language opened: Same as Mac is checked, followed by English, 한국어, 日本語, 简体中文, and 繁體中文"></td>
  </tr>
  <tr>
    <td valign="top"><strong>Fix a wrong guess in one click.</strong> Click the badge to see what was detected and choose another language. Pasting a script in a different language switches back to automatic detection.</td>
    <td valign="top"><strong>Use Centerline in your language.</strong> The interface comes in English, Korean, Japanese, and Simplified and Traditional Chinese, and follows your Mac. Choose another under <strong>Centerline › App Language</strong>.</td>
  </tr>
</table>

- **Chinese reading support:** Simplified Chinese shows Pinyin. Traditional Chinese keeps its characters and shows Zhuyin (注音) below the text and in Cues.
- **Works while Photo Booth is in front:** Global shortcuts start, pause, and move between cues. See [Keyboard shortcuts](#keyboard-shortcuts).
- **Stays on your Mac:** Drafts save automatically, and Apple’s on-device speech models do the listening, with no account or API key.

Coming from v0.3? See [what changed in v0.4](docs/ui-changes.md).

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

Paste your text, click **Import**, or pick one from **Samples**. Centerline detects the language from the script and shows it as a badge, such as **가 한국어 ✨**. If it guesses wrong, for example with Japanese written only in kanji, click the badge and choose another language. Pasting a script in a different language switches back to automatic detection.

Each session uses one language, chosen from the language that dominates the script. Translation is not supported.

### 3. Record in Photo Booth

1. Click **Open Photo Booth**. The prompter appears over its window.
2. Click **Start Reading** and allow microphone access. The first use of a language may download its on-device model; a progress bar appears in the status bar.
3. Select video mode in Photo Booth and start recording there.
4. Read naturally. Pause with the overlay button or **Control + Option + Space**.

**Centerline displays the script; Photo Booth records the video.** The prompter is a separate window, so its text is not composited into Photo Booth’s camera recording. Screen recording or screen sharing can include the overlay.

## The prompter

The floating overlay sits over Photo Booth, as shown above. It stays visible while you use the camera controls and tracks your speech without a fixed scrolling speed. A progress bar and cue counter sit at the top, with a moving waveform while it is listening.

The **Prompter** panel in the editor starts with a live preview of the overlay over a camera frame. It updates as you change any setting.

- **Text size, Background, Width, Up / Down:** sliders with icons at each end. Drag the prompter in the preview to raise or lower it, or double-click it to recenter.
- **Placement → Photo Booth:** follows the center of the visible Photo Booth window. A green check confirms it; if Photo Booth is closed, an orange mark and an **Open** button appear. The camera preview area itself is not detected, so raise or lower the prompter if needed.
- **Placement → Free:** unlocks the prompter so you can drag it anywhere. Use **Recenter** to center it again.
- **Locked / Unlocked:** locked lets clicks reach Photo Booth, while the overlay’s start/pause button remains clickable. Unlocked shows a dashed border and a move icon.
- **Next sentence:** moves upcoming text into place as you read. Turn it off to keep the current cue centered.

Line wrapping stays fixed during reading, with a single forward-moving scroll position. Resizing or changing font size reflows cues while preserving your place. Closing the editor leaves the menu bar controls available; pause or quit to turn off the microphone.

## Prepare and rehearse

### Scripts and files

- **Import** opens UTF-8 plain-text or Markdown files up to 300 KB. Markdown is read as plain text, so remove headings or stage directions you do not want to say.
- **Samples** and **Import** replace the current script. Click **Undo** in the notice that appears to bring the previous script back.
- **Save** exports your script as a text file. The current draft also saves automatically and is restored on the next launch.
- **Cues**, next to **Edit**, shows the script as clickable sections: ✓ for read cues, ▶ for the current cue, and numbers for upcoming cues. Select a cue to start there, or use the previous/next buttons.
- Below the script, Centerline shows the cue count and an estimated reading time.
- The app pauses automatically at the end of the script, and the start button becomes **Restart**.
- Editing the script or correcting its language pauses speech tracking and resets the reading position. Only the first 50,000 characters are displayed; split longer scripts into smaller files.

<details>
<summary><strong>See Cues with Chinese pinyin</strong></summary>

<p><img src="docs/images/cue-view.jpg" width="960" alt="Centerline Cues showing Chinese sentences with tone-marked pinyin: two read cues with check marks, the current cue highlighted, and the Pinyin switch turned on"></p>

Click any sentence to choose your starting point. Reading guides are generated offline and are not part of the text matched against your speech. Choose **简体中文** or **繁體中文** from **Samples** or the language badge. Simplified Chinese uses **Pinyin**; Traditional Chinese preserves the original characters and uses **Zhuyin (注音)**. The pronunciation switch applies to the current sentence, upcoming text, and Cues, and is saved on your Mac.

</details>

[Sample scripts](docs/sample-scripts.md) take roughly 30–60 seconds each. Try a pause and a change of pace to check tracking before recording. Check proper names and uncommon Chinese polyphonic words separately.

### Keyboard shortcuts

| Action | Shortcut |
| --- | --- |
| Start / pause speech tracking | Control + Option + Space |
| Previous / next cue | Control + Option + ← / → |
| Show / hide prompter | Control + Option + O |
| Lock / unlock prompter | Control + Option + L |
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
| Microphone access is off | Click **Open Microphone Settings** in the status bar, enable Centerline, then start again. |
| macOS Dictation is off | Click **Open Dictation Settings**, enable macOS Dictation, and retry. |
| The model is downloading | Keep an internet connection for the first download of that language; the status bar shows progress. Subsequent reading uses the installed model. |
| The wrong language is shown | Click the language badge and choose the right one. This can happen with very short scripts or Japanese written only in kanji. |
| The script is not advancing | Check the language badge, the microphone meter, and the heard text under **Speech**. Select your current cue and read the script’s actual words. |
| The overlay is off-center | Drag the prompter up or down in the preview, or use **Up / Down**. To place it anywhere, choose **Free** and drag the overlay. |
| You cannot click Photo Booth | Click **Unlocked** to lock the prompter, or press Control + Option + L. The prompter’s own start/pause control stays available. |
| The app is in the wrong language | Choose it under **Centerline › App Language**, or **Same as Mac** to follow macOS. Centerline reopens in that language. |
| A shortcut is already in use | A warning icon marks it under **Shortcuts**. Use the editor or Centerline’s menu bar icon, or resolve the conflicting shortcut in the other app. |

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

# Editor flows and language detection, rendered offscreen in each interface language with a temporary draft
bash scripts/check-editor-ui.sh

# Every interface string has a Korean, Japanese, Simplified and Traditional Chinese translation
python3 scripts/check-localization.py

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
.build/local-speech-checks/LocalSpeechChecks auto /tmp/voice.aiff /tmp/script.txt  # language from the script
```

The file-recognition script targets the installed app at `~/Applications/Centerline.app` by default; use `--app` to test another build. `check-editor-ui.sh` writes screenshots to `artifacts/ui`. See [validation notes](docs/validation.md) for what has been checked and what still needs real-world testing.

### Project structure

- `Sources/PrompterCore`: language detection, text normalization, cue segmentation, and speech-to-script alignment.
- `Sources/Centerline`: SwiftUI editor, AppKit overlay, Apple Speech audio pipeline, and global shortcuts.
- `Tests`: core regression checks, AppKit layout and editor checks, and audio/recognition checks.
- `Localization`: interface text in Korean, Japanese, and Simplified and Traditional Chinese, keyed by the English text.
- `scripts`: app bundle creation, icon generation, local signing, and validation helpers.

The bundled `pinyin-pro` 3.29.5 library runs in macOS JavaScriptCore. Its MIT license is included; see [third-party notices](THIRD_PARTY_NOTICES.md). Centerline’s prompter implementation is independent. [Design references](docs/references.md) document the projects and Apple APIs consulted.

## License

Centerline is released under the [MIT License](LICENSE). Bundled third-party code keeps its own license; see [third-party notices](THIRD_PARTY_NOTICES.md).
