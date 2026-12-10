# v0.4 interface changes

Centerline v0.4 replaces settings you had to read or type with controls that show their state. The script language is now detected from the script itself.

| Before (v0.3.1) | After (v0.4) |
| --- | --- |
| [<img src="https://raw.githubusercontent.com/cloneisjun/centerline-prompter/84e88a9/docs/images/editor.jpg" width="440" alt="v0.3.1 editor with a Language pop-up, text Import and Save links, a Cue View checkbox, and checkbox overlay settings">](https://github.com/cloneisjun/centerline-prompter/blob/84e88a9/docs/images/editor.jpg) | <img src="images/editor-korean.jpg" width="440" alt="v0.4 editor with a Korean script detected automatically, shown as a 가 한국어 badge, with icon controls and a live prompter preview"> |

## Language is detected from the script

There is no Language pop-up any more. When you type, paste, import, or load a sample, Centerline counts the script’s writing systems and picks the language:

- Hangul → Korean. Hiragana between kanji → Japanese. Han characters without hiragana → Chinese, including Traditional input, which is shown as Simplified. Latin letters → English.
- Latin letters count roughly one syllable per three letters, so a few English names inside a Korean or Chinese script do not switch the language. Katakana brand names inside Chinese text stay Chinese.
- The detected language appears as a badge in its own script: **A English**, **가 한국어**, **あ 日本語**, or **中 简体中文**. ✨ means it was detected automatically. When detection switches the language, the badge animates and the status bar shows, for example, “Korean detected · Starts from the top”.
- If a script is misread, for example Japanese written only in kanji, click the badge and choose another language tile. The correction stays while you edit that script. Pasting a script in a different language, or choosing **Detect automatically**, returns to automatic detection.
- A script without letters, such as an empty draft or only numbers, keeps the current language.

## Text settings replaced by controls

| Where | Before | After |
| --- | --- | --- |
| Script toolbar | **Language** pop-up you had to set before reading | Automatic detection with a language badge; click it only to correct a misreading |
| Script toolbar | **Sample Script** button, then a “Replace with the sample script?” dialog. It only offered the selected language’s sample | **Samples** menu listing every language by glyph and native name. It loads right away, with **Undo** in the notice |
| Script toolbar | Plain-text **Import** and **Save** links | Icon buttons with short labels; labels collapse to icons in a narrow window |
| Script area | **Cue View** checkbox | **Edit / Cues** segmented control |
| Script area | A blank editor | Empty state with **Import File**, **Samples**, and the four language glyphs |
| Header | **Show Prompter** / **Hide Prompter** text button | **Prompter** toggle with an eye icon, highlighted while visible |
| Prompter settings | Font Size, Background Opacity, Overlay Width, and Vertical Offset sliders, read through their numbers | Sliders with icons at each end and a live preview of the prompter over a camera frame. Drag the prompter in the preview to raise or lower it; double-click to recenter. The offset reads as “120 px up” instead of “120px” |
| Prompter settings | **Follow Photo Booth** and **Click-through** checkboxes, plus the instruction “turn off Follow Photo Booth and Click-through, then drag the text area” | **Photo Booth / Free** placement control. **Free** unlocks the prompter for dragging in one step. A **Locked / Unlocked** padlock toggle replaces Click-through |
| Prompter settings | **Preview Next Sentence** and **Show Pinyin Below Text** checkboxes, with an explanation line | **Next sentence** and **Pinyin** switches with icons |
| Speech | Capability sentence and a three-line privacy paragraph | Language glyph and an **On-device** shield; the privacy details are in its tooltip |
| Shortcuts | A text list | Keycaps with action icons |
| Menus | **Toggle Click-through** | **Lock / Unlock Prompter** |

## Visual feedback added

1. **Speech state icon** in the status bar: microphone (ready), spinner (preparing), animated waveform (listening), rotating arrows (reconnecting), pause, green check (finished), orange triangle (needs action).
2. **Model download progress bar** with a percentage, instead of a percentage inside a sentence.
3. **One-click fixes.** **Open Microphone Settings** and **Open Dictation Settings** buttons appear in the status bar. The Dictation path existed in the core but was no longer connected after the v0.3 move to `SpeechAnalyzer`; it is connected again.
4. **Inline notices instead of modal alerts** for imports, saves, unreadable or oversized files, the 50,000-character limit, and shortcut conflicts. A green check marks success and an orange triangle marks warnings. Notices close themselves, and loading a sample or file offers **Undo**.
5. **Language badge**: ✨ for automatic, a hand for manual, and an animation when the language changes.
6. **Cues list**: ✓ and dimmed text for read cues, ▶ and an accent bar for the current cue, numbers for upcoming cues.
7. **Transport**: Start Reading turns green while listening and becomes **Restart** with a circular arrow at the end. A cue counter sits next to the progress bar.
8. **Script facts**: cue count, estimated reading time, and a Saved mark.
9. **Overlay**: a progress bar beside the cue counter, a waveform while listening, a reconnect or warning icon when needed, and a move icon with a dashed border when unlocked.
10. **Menu bar icon**: a waveform while tracking and a warning triangle when action is needed, even with the editor closed.
11. **Speech panel**: a microphone or muted-microphone icon next to the level meter, and the recognized text in a bubble with an ear icon.
12. **Placement status**: a green check when centered on Photo Booth; an orange mark and an **Open** button when Photo Booth is closed; a hand while placing freely.
13. **Shortcut conflicts**: a warning icon on the affected shortcut, with dimmed keycaps.
14. **Accent color**: Clone blue (`#0088FF`) on a neutral background replaces the terracotta accent and cream background, in the app and its icon. Amber still marks warnings, and green marks listening and success.

## Messages shortened

| Before | After |
| --- | --- |
| Listening · Continuous on-device recognition | Listening |
| Paused · Resume from here | Paused |
| Recovering on-device recognition · Your reading position is saved | Reconnecting recognition · Your place is kept |
| Microphone permission is required. Enable it in System Settings → Privacy & Security → Microphone. | Microphone access is off + **Open Microphone Settings** |
| macOS Dictation is turned off. Enable it in System Settings → Keyboard → Dictation, then try again. | macOS Dictation is off + **Open Dictation Settings** |
| Script updated · Ready from the beginning | Script updated · Starts from the top, or “Korean detected · Starts from the top” |
| Launch alert: “Some shortcuts are already used by another app…” | Inline notice and a warning icon on each affected shortcut |
| “To reposition the overlay, turn off Follow Photo Booth and Click-through, then drag the text area.” | Removed; **Free** placement does it |
| “Pinyin with tone marks appears automatically, including in Cue View.” | Removed; visible in the live preview and in Cues |

## How this was checked

`bash scripts/check-editor-ui.sh` drives the real `PrompterModel` and SwiftUI views offscreen. It uses a temporary draft folder and a throwaway preferences domain, and never opens a visible window or takes focus. It checks automatic detection for eight scripts, samples with Undo, imports, corrections and their reset, cue navigation, finishing, placement, and restoring a draft on launch. It also renders the screenshots used in the README. See [validation notes](validation.md) for results.
