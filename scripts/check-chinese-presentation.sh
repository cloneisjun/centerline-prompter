#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
swift build -c release
BIN_DIR="$(swift build -c release --show-bin-path)"
CHECK_DIR="$(pwd)/.build/chinese-presentation-checks"
mkdir -p "$CHECK_DIR"
ditto "$BIN_DIR/Centerline_PrompterCore.bundle" "$CHECK_DIR/Centerline_PrompterCore.bundle"
swiftc -swift-version 5 -target "$(uname -m)-apple-macos26.0" -parse-as-library -I "$BIN_DIR" \
    Sources/Centerline/{BalancedLineLayout,ReadingSurface,EditorView,PrompterModel,Overlay,SpeechService,LocalSpeechSession,SpeechAudioRelay,Indicators,Localization}.swift \
    Tests/ChinesePresentationChecks.swift "$BIN_DIR/PrompterCore.o" -o "$CHECK_DIR/ChinesePresentationChecks"
"$CHECK_DIR/ChinesePresentationChecks" "$CHECK_DIR"
