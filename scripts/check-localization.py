#!/usr/bin/env python3
"""Checks the interface translations without Xcode.

Keys are the English text in Sources/Centerline; an interpolation such as
"\\(count) cues" becomes the key "%lld cues". This check fails when
- a user-facing string literal has no key,
- a key is no longer used,
- a language is missing a key or translates it with different placeholders, or
- an InfoPlist.strings file is missing a permission prompt.
"""
import json
import pathlib
import re
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
LANGUAGES = ["ko", "ja", "zh-Hans", "zh-Hant"]
PLACEHOLDER = re.compile(r"%(?:\d+\$)?(?:lld|ld|d|@|lf|f)")
INFO_PLIST_KEYS = {"NSMicrophoneUsageDescription", "NSSpeechRecognitionUsageDescription"}
# Names, units, identifiers, and diagnostics-only values that stay as they are.
NOT_TRANSLATED = {"Centerline", "Centerline · {}", "{} pt", "{} px", "On-device · Offline",
                  "CenterlineEditor", "CenterlineLocalSpeech", "CenterlineMicrophone", "CenterlinePCM",
                  "AppleLanguages", "Height"}
# Translations that are meant to match the English text.
SAME_AS_ENGLISH = {"Photo Booth"}
# Command-line diagnostics, not interface text.
SKIPPED_FILES = {"SpeechDiagnostics.swift"}


def read_strings(path):
    output = subprocess.run(["plutil", "-convert", "json", "-o", "-", str(path)], check=True, capture_output=True)
    return json.loads(output.stdout)


def literals(source):
    """Yields (line, text) for each string literal, with interpolations as {} and nested literals too."""
    i, line, n = 0, 1, len(source)

    def string(i, line):
        text = []
        while i < n:
            c = source[i]
            if c == "\\" and i + 1 < n and source[i + 1] == "(":
                depth, i = 1, i + 2
                while depth:
                    if source[i] == '"':
                        i, line = yield from string(i + 1, line)
                        continue
                    depth += {"(": 1, ")": -1}.get(source[i], 0)
                    line += source[i] == "\n"
                    i += 1
                text.append("{}")
            elif c == "\\":
                text.append({"n": "\n", "t": "\t"}.get(source[i + 1], source[i + 1]))
                i += 2
            elif c == '"':
                yield line, "".join(text)
                return i + 1, line
            else:
                text.append(c)
                i += 1
        return i, line

    while i < n:
        c = source[i]
        if source.startswith("//", i):
            i = source.find("\n", i)
            i = n if i < 0 else i
        elif source.startswith("/*", i):
            end = source.find("*/", i)
            line += source.count("\n", i, end)
            i = end + 2
        elif c == '"':
            i, line = yield from string(i + 1, line)
        else:
            line += c == "\n"
            i += 1


def normalized(text):
    return PLACEHOLDER.sub("{}", text).replace("%%", "%")


def is_interface_text(text, source_line):
    if not re.search(r"[^\W\d_]", text.replace("{}", "")):
        return False  # numbers, punctuation, and glyphs only
    if re.fullmatch(r"[a-z][A-Za-z0-9._:\-]*|.", text) or text[0] in "-/%" or "://" in text or text.startswith("x-apple"):
        return False  # SF Symbols, selectors, keys, flags, formats, paths, and URLs
    if any(marker in source_line for marker in ("print(", "logger.", "Logger(", ".arguments =")):
        return False
    return text not in NOT_TRANSLATED


def main():
    failures = []
    tables = {language: read_strings(ROOT / f"Localization/{language}.lproj/Localizable.strings") for language in LANGUAGES}
    keys = set(tables["ko"])
    by_shape = {normalized(key): key for key in keys}

    used = set()
    for path in sorted((ROOT / "Sources/Centerline").glob("*.swift")):
        if path.name in SKIPPED_FILES:
            continue
        source = path.read_text()
        lines = source.splitlines()
        for number, text in literals(source):
            if not is_interface_text(text, lines[number - 1]):
                continue
            if text in by_shape:
                used.add(by_shape[text])
            else:
                failures.append(f"{path.name}:{number}: no translation key for {text!r}")
    for key in sorted(keys - used):
        failures.append(f"Unused key {key!r}")

    for language, table in tables.items():
        for key in sorted(keys ^ set(table)):
            failures.append(f"{language}: {'missing' if key in keys else 'extra'} key {key!r}")
        for key, value in table.items():
            if sorted(PLACEHOLDER.findall(re.sub(r"%\d+\$", "%", value))) != sorted(PLACEHOLDER.findall(key)):
                failures.append(f"{language}: placeholders differ in {key!r} → {value!r}")
            if not value.strip() or (value == key and key not in SAME_AS_ENGLISH):
                failures.append(f"{language}: untranslated {key!r}")
        info = read_strings(ROOT / f"Localization/{language}.lproj/InfoPlist.strings")
        if set(info) != INFO_PLIST_KEYS or not all(info.values()):
            failures.append(f"{language}: InfoPlist.strings needs exactly {sorted(INFO_PLIST_KEYS)}")

    for failure in failures:
        print(f"FAIL {failure}")
    print(f"{'FAIL' if failures else 'PASS'} localization · {len(keys)} keys × {len(LANGUAGES)} languages, "
          f"{len(used)} used in the interface")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
