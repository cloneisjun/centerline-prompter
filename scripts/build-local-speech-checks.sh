#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
swift build -c release
BIN_DIR="$(swift build -c release --show-bin-path)"
CHECK_DIR="$(pwd)/.build/local-speech-checks"
mkdir -p "$CHECK_DIR"
ditto "$BIN_DIR/Centerline_PrompterCore.bundle" "$CHECK_DIR/Centerline_PrompterCore.bundle"
swiftc -swift-version 5 -O -target "$(uname -m)-apple-macos26.0" -parse-as-library -I "$BIN_DIR" \
    Sources/Centerline/LocalSpeechSession.swift Sources/Centerline/SpeechService.swift \
    Sources/Centerline/SpeechAudioRelay.swift Tests/LocalSpeechChecks.swift \
    "$BIN_DIR/PrompterCore.o" -o "$CHECK_DIR/LocalSpeechChecks"
printf 'Built silent local speech checks: %s\n' "$CHECK_DIR/LocalSpeechChecks"
