#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
swift build -c release
BIN_DIR="$(swift build -c release --show-bin-path)"
CHECK_DIR="$(pwd)/.build/editor-ui-checks"
OUT_DIR="${1:-$(pwd)/artifacts/ui}"
mkdir -p "$CHECK_DIR" "$OUT_DIR"
ditto "$BIN_DIR/Centerline_PrompterCore.bundle" "$CHECK_DIR/Centerline_PrompterCore.bundle"
for folder in Localization/*.lproj; do ditto "$folder" "$CHECK_DIR/$(basename "$folder")"; done
SOURCES=()
for file in Sources/Centerline/*.swift; do
    [[ "$file" == */App.swift ]] || SOURCES+=("$file")
done
swiftc -swift-version 5 -target "$(uname -m)-apple-macos26.0" -parse-as-library -I "$BIN_DIR" \
    "${SOURCES[@]}" Tests/EditorUIChecks.swift "$BIN_DIR/PrompterCore.o" -o "$CHECK_DIR/EditorUIChecks"
"$CHECK_DIR/EditorUIChecks" "$OUT_DIR" -AppleLanguages '(en)'
# The same flows in each interface language, with screenshots per language.
for language in ko ja zh-Hans zh-Hant; do
    "$CHECK_DIR/EditorUIChecks" "$OUT_DIR/$language" -AppleLanguages "($language)" | grep -E "^FAIL|editor UI checks"
done
