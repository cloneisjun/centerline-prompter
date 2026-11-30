#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
CHECK_DIR="$(pwd)/.build/speech-audio-checks"
mkdir -p "$CHECK_DIR"
swiftc Sources/Centerline/SpeechAudioRelay.swift Tests/SpeechAudioRelayChecks.swift -o "$CHECK_DIR/checks"
"$CHECK_DIR/checks"
