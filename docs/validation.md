# Validation notes

## Interface languages and README screen captures

December 10, 2026:

- The interface is available in English, Korean, Japanese, and Simplified and Traditional Chinese, including menus, notices, status text, accessibility labels, and the microphone and speech permission prompts. It follows the Mac’s language; **Centerline › App Language** stores a choice the same way as System Settings › Language & Region › Applications, then reopens the app.
- `python3 scripts/check-localization.py`: 165 keys in each of the four translations, all used by the interface, with matching placeholders and both permission prompts. A deliberately missing key, a new untranslated label, and a dropped placeholder were each reported as failures.
- `bash scripts/check-editor-ui.sh` now runs the same flows and screenshots in all five interface languages; all passed. Korean, Japanese, Simplified, and Traditional editor or Cues renders, and the Korean and Japanese full-height settings, were inspected. A Japanese keycap that wrapped onto two lines was fixed.
- The built app, run as a separate sandboxed copy, opened in Korean with Korean menus and window title. Choosing **日本語** under App Language reopened it in Japanese, and **Same as Mac** removed the choice and reopened it in English, the Mac’s language.
- Passed 47 core checks, 60 native layout cases with 10,980 monotonic frames, the Chinese presentation and audio checks, the release build and signature, and `--diagnose` for all five language choices.
- The README feature images are window captures of that running app in English. Live microphone recognition and Photo Booth recording were not repeated.

## Chinese variants and automatic pronunciation guides

December 10, 2026:

- Samples and the language badge offer **简体中文** and **繁體中文**. Pasted/imported scripts distinguish the two writing systems. Shared characters and ties default to Simplified and can be corrected with the badge.
- Simplified maps to Pinyin; Traditional preserves the original text and maps to Zhuyin. Removed the separate Original characters and Notation controls. The guide visibility preference remains saved. Both variants use the existing Mandarin speech model.
- Passed 47 core checks, including all five sample choices, detection, Traditional preference restoration, and Simplified recognition text following a Traditional document.
- Passed model/UI checks for sample selection, Undo, pasted text, manual variant persistence, automatic detection, legacy preference migration, unchanged draft text, guide visibility, and language isolation. Inspected the offscreen Traditional editor and overlay images.
- Passed 60 native layout combinations and 10,980 monotonic animation frames. Release build, signature verification, and bundled-app diagnostics passed for all five choices. Live microphone recognition was not repeated.
- Regenerated only `photo-booth-demo-zh-tw.gif` from the same Taipei recording at 73.20–83.20 seconds, with the current native overlay, Traditional characters, and Zhuyin. Inspected rendered frames. All four README GIFs decode, loop indefinitely, and retain 800 × 560 pixels, 80 frames, and 10 seconds. English, Japanese, and Simplified GIF bytes are unchanged.


## Traditional Chinese and Zhuyin options

- In **Chinese (Mandarin)**, enable **Original characters** and select **Zhuyin (注音)** under **Notation**. Pinyin remains available; **Reading guide** hides either guide. Existing settings retain Simplified Chinese and Pinyin by default.
- Original Traditional characters stay in the editor, saved draft, Cue View, and overlay. Speech matching still normalizes Traditional/Simplified characters internally. Changing presentation preserves reading position and recognition context.
- Pronunciation uses the existing bundled contextual Mandarin dictionary and macOS Latin-to-Bopomofo conversion, with the neutral-tone dot moved before the syllable. English names, emoji, and numbers remain intact. This adds a notation choice, not a separate Taiwan pronunciation dictionary or speech model.
- `swift run PrompterCoreChecks`: 47 checks passed, including tones, neutral dots, mixed Unicode, contextual readings across cue boundaries, Traditional text/highlighting, and simplified-transcript matching.
- `bash scripts/check-reading-surface.sh`: 48 native AppKit layout cases and 9,420 monotonic frames passed. Covers widths 360/680, fonts 24/38/64, original/Simplified text, Pinyin/Zhuyin, and hidden guides. Checks overflow, orphaned final characters, content preservation, rendering, and manual reset.
- `bash scripts/check-chinese-presentation.sh`: isolated preferences/draft verified migration, persistence after model recreation, presentation switches, retained progress, and language isolation. Rendered the real SwiftUI editor and AppKit overlay offscreen without activating a window; both images were opened and inspected.
- `bash scripts/check-editor-ui.sh` passed after integrating the new automatic-language UI and Clone-blue styling; automatic detection, manual language corrections, and saved drafts remain intact.
- `bash scripts/build-app.sh` and the built app's `--diagnose` passed; all four installed on-device speech locales were available. Live microphone recognition was not rerun for this display-only change.

[Settings and Cue View](images/traditional-zhuyin-settings.png) · [Overlay preview](images/traditional-zhuyin-overlay.png)



## v0.4.0: intuitive controls and automatic language detection (December 10, 2026)

- Replaced the Language pop-up with automatic detection from the script’s writing systems. A badge shows the detected language, and a manual correction is available for misreadings. Replaced checkboxes, text links, instruction paragraphs, and modal alerts with segmented controls, icon sliders, a live preview, a lock toggle, status icons, and inline notices. See [interface changes](ui-changes.md).
- Changed the accent from terracotta to Clone blue (`#0088FF`) and the cream background to a neutral one, in the app and its icon. The editor checks passed again with the new colors, and the README screenshots and icon were re-rendered.
- Reconnected the Dictation-disabled path, which had not been wired up since the v0.3 `SpeechAnalyzer` migration, and added an equivalent one-click path for microphone access.
- Passed 43 core checks, including language detection for all four samples, 11 short or mixed-script cases, and 5 scripts without letters. Passed 24 native AppKit layout cases and 6,300 monotonic scrolling frames, plus the audio relay checks.
- Passed 61 offscreen editor checks (`scripts/check-editor-ui.sh`), 17 of them screenshot renders, against the real model and views. These covered automatic selection for eight scripts, among them Traditional Chinese, Korean with English words, English with a Korean name, and Japanese with katakana. They also covered sample loading with Undo, imports including refused oversized and non-UTF-8 files, manual correction and its reset, cue navigation, finishing, placement and lock, empty scripts, and restoring a draft and correction on launch. All interface symbols resolved.
- Real on-device recognition of synthetic speech, supplied silently at real-time speed through the modified `SpeechService`, reached the end in English 126/126, Korean 63/63, Japanese 70/70, and Chinese 34/34 characters. The same files with `LocalSpeechChecks auto` selected each language from its script alone and again reached the end.
- The release app built and passed code-signature verification. `--diagnose` loaded the pinyin engine and all four samples, detected each sample as its own language, and reported installed on-device models with no server fallback.
- Not repeated in this iteration: live microphone use, a visible GUI session, global hotkeys from a physical keyboard, and Photo Booth recording. The built app was not installed over `~/Applications/Centerline.app`.

## v0.3.1: English interface and public repository preparation (December 6, 2026)

- Converted app menus, controls, status/error messages, accessibility labels, and permission descriptions to English. New installations default to English; saved script-language preferences continue to be restored.
- Translated the README and supporting documentation while retaining the original multilingual sample scripts and third-party license notices.
- Passed 39 core checks, 24 native AppKit layout cases, and 6,300 monotonic scrolling frames. The release app built successfully and passed code-signature verification.
- Built-app diagnostics loaded the bundled pinyin engine and all four samples, and reported installed on-device models for all four languages with no server fallback.
- Checked all eight pre-publication commits (100 distinct file blobs, 43 historical paths) for common credential patterns and unexpected personal-media/draft paths; no matches were found.
- This change did not repeat live microphone/Photo Booth recording tests or install over the user's running app.

## Earlier validation

Historical checks below were recorded on an Apple Silicon Mac using macOS 27.2.1 and Swift 6.4.2 Command Line Tools, starting November 30, 2026. They describe specific development checks, not guarantees for every Mac, speaker, or recording environment.

## v0.3.0: continuous local recognition and balanced line wrapping (December 1, 2026)

- Removed server recognition and the scheduled 50-second session rollover. Migrated to macOS 26+ `SpeechAnalyzer` / `SpeechTranscriber`. All four language models were installed and diagnostics reported `localSupported=true`, `installed=true`, and `serverFallback=false`.
- Realigned recent speech with nearby cues after recognition errors. Restricted duplicate progress from repeated speech and completion of unspoken text. Preserved recognition context when font size or width changed, and handled unrelated long speech against a one-character script.
- Reconnected stalled microphone input and rebuilt local recognition when audio arrived without results. Buffered up to four seconds of audio during recovery. A file-input check forced recovery at four seconds and reached 70/70 characters across two sessions, including with the installed app.
- Real on-device recognition with synthetic files, without speakers or microphones: Korean 63/63, English 126/126, Japanese 70/70, and Chinese 34/34 characters. All reached the end.
- A longer Japanese script was synthesized and supplied directly at real-time speed: 206.66 seconds of audio, 1,097/1,097 characters, 1,046 intermediate results, and one recognition session. The longest interval between progress updates was 2.95 seconds; this includes pauses in speech and is not a pure recognition-latency metric. Replaying the log through the final matching code reached the same endpoint.
- Balanced lines using actual font widths and preferred word/phrase boundaries, including Japanese particles and endings. Prevented punctuation-only continuation lines and aligned Chinese pinyin below each text line. Japanese and Chinese renders were inspected. Twenty-four size combinations, including the longer Japanese script, passed overflow and content-preservation checks.
- Passed 39 core checks, audio buffering/recovery checks, 24 AppKit layout conditions, and 6,300 forward-motion frames. Release build, installed signature, binary equality, and model status were checked. The GUI showed balanced Japanese text and successful local microphone start/pause transitions.
- Private scripts, synthetic audio, recognition logs, and camera images were not committed. These checks did not measure real bus-noise accuracy, physical device changes, or error-free recognition of every utterance.

## Speech-response delay fix (November 30, 2026)

- Reproduced a stall where two incorrect characters at the end of a tentative result caused the correct prefix to be ignored. The original implementation advanced zero characters in all four language cases. The fix immediately credited English 49/54, Japanese 20/25, Korean 19/24, and Chinese 17/19 characters without guessing the unmatched remainder.
- Added a fallback for a sufficiently long prefix with at least 90% confidence, preserving the existing whole-result match and forward-progress limits. Passed 33 core checks covering repeated sentences, unrelated short prefixes, and revised partial results.
- At that time, scheduled rollover waited for the final result or a two-second timeout, buffering up to four seconds of audio during transitions and reconnects. Removed the fixed 150 ms wait after a normal final result. Scheduled rollover was later removed in v0.3.
- Passed `AVAudioPCMBuffer` checks for ordering, owned copies, stereo channels, repeated holds, clearing buffered audio on pause/manual reset, and bounded memory during connection failures.
- Added silent file diagnostics using `say -o` and real-time input to the same speech service. No microphone input or speaker output nodes were started. Results were stored under `/tmp/centerline-speech-*` without changing the personal draft.
- Recognition permission needed to be granted again after a macOS/app build change. Actual Apple recognition results were recorded after that step. Network-latency improvements and bus-noise accuracy were not measured.

## v0.2.3: stable scrolling and sentence continuity

- Replaced cue-by-cue SwiftUI animation, height updates, view replacement, and preview-opacity changes with a fixed AppKit text surface and one frame-driven scroll position.
- Recognition updates only changed the target position. Scrolling did not restart its animation or reverse while reading. Manual backward navigation and script/font/width changes explicitly reset placement.
- Cue boundaries did not remove views. Unread text stayed white, and changing read-text color preserved layout and height.
- Passed 30 core checks, including rapid target changes, reversal, overshoot, and excessive frame movement.
- Passed 24 actual AppKit font/layout combinations: four languages × widths 360/680 × font sizes 24/38/64, including Chinese pinyin. Recorded no remeasurement during reading, no reverse movement across 6,300 frames, and no sentence-spacing changes or removed lines. Checked final visible text pixels and manual reset.
- Inspected continuous Japanese progress in a separate validation window. With the installed app and synthetic speech played through the microphone, cues advanced from 1 to 5 while current and next text stayed visible. Checked overlay pause, release build, and installed signature.

## v0.2.2: overlay controls and reading flow

- Added start, pause, and cancel-setup controls to the overlay. Verified actual clicks with the editor closed and click-through enabled.
- Used the same white text size/weight for current and next sentences, and matching pinyin sizes for both Chinese cues. Inspected Japanese text in the installed app.
- Began advancing after 50% of the current normalized cue and brought the next cue to the center at cue completion. This version used a 0.42-second animation and respected Reduce Motion; v0.2.3 later replaced that animation path.
- Observed upward movement during the third Japanese cue, before it completed, using actual microphone recognition of synthetic speech. Paused afterward.
- Passed 29 core checks, release build, and installed signature checks. The session ended paused at the first sentence of the existing Japanese script. Chinese preview rendering and multi-display movement were not rechecked in that iteration.

## Speech recognition error 201

- Diagnosed `kLSRErrorDomain Code=201`, “Siri and Dictation are disabled,” and confirmed Dictation was disabled in System Settings → Keyboard. This was separate from microphone and app speech permissions.
- After enabling Dictation, English synthetic speech through the microphone advanced the existing app from 0% to 8%, then the rebuilt app from 0% to 17%. Recognition was paused afterward.
- Changed this error path to stop recognition and show an action to open Dictation settings instead of repeatedly reconnecting. Covered wrapped 201 errors while preserving recovery for other domains/codes.
- Passed 27 core checks, release build, installed binary equality, and signature verification. Dictation was not disabled again to reproduce the new error UI. Other language accuracy and actual Photo Booth video files were not verified in this check.

## v0.2.1: next-sentence pinyin

- Added text and pinyin to the next-sentence preview, increased Chinese overlay height, and applied the pinyin toggle to both current and next cues.
- Passed release build and installed signature verification, and relaunched with the existing English sample preserved.
- The user was actively using the app, so the Chinese UI check was stopped. The actual Chinese preview for this iteration remained unverified.

## v0.2: samples and pinyin

- Passed 24 executable regression checks, extending the original 18 with sample resources and cumulative tracking in four languages, tones and polyphones, separation of pinyin from matching, sentence context across narrow cues, mixed English/emoji, and migration from Traditional to Simplified Chinese preferences.
- Installed-app diagnostics loaded the bundled pinyin engine and all four sample files. Conversion worked in JavaScriptCore without a separate Node.js process.
- Confirmed four language options, pinyin enabled by default, tone marks below actual Chinese overlay text, non-overlapping text/pinyin/next-sentence layout for long two-line examples, and pinyin in all eight sample cues in Cue View.
- Passed release build and installed signature checks. Actual microphone accuracy remained a separate real-world check.

## v0.1: initial checks

- Passed release build, app bundling, and `codesign --verify --deep --strict`.
- Passed 18 core checks for cumulative speech, Simplified/Traditional Chinese, Unicode, silence/unrelated speech, repeated results, unspoken endings, minor recognition errors, revised partials, request rollover, manual seeking, short/long/empty scripts, cue splitting, read highlighting, decimals, narrow overlays, and bounded forward jumps.
- Inspected the installed editor and translucent prompter, current white text/shadows, next-sentence preview, and cue numbering. Confirmed Photo Booth launch/detection and manual next-cue progress.
- At that time, the UI had five locales and a Japanese server-recognition notice. The old API reported on-device support for Korean/English and service availability without on-device support for Japanese and two Chinese locales. These results were superseded by the v0.3 on-device migration.
- Confirmed closing the editor and reopening it with Command + 1.

## Remaining real-world checks

- Recognition accuracy with real speakers of all four languages, varying accents, and background noise. The v0.3 file checks used synthetic speech; GUI checks covered microphone connection and pause.
- Concurrent microphone use while recording video in Photo Booth, and the saved recording.
- Physical input-device changes and recovery from interruptions.
- Global shortcuts from a physical keyboard while another app is focused. Synthesized UI-automation keys did not verify Carbon global hotkeys; menu/button equivalents are available.
- Multiple displays, Photo Booth full-screen Spaces, manual dragging, and click-through interaction.

Validation camera images and personal drafts are not included in the repository.
