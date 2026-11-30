#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
swift build -c release
BIN_DIR="$(swift build -c release --show-bin-path)"
CHECK_DIR="$(pwd)/.build/reading-surface-checks"
mkdir -p "$CHECK_DIR"
ditto "$BIN_DIR/Centerline_PrompterCore.bundle" "$CHECK_DIR/Centerline_PrompterCore.bundle"
swiftc -swift-version 5 -target "$(uname -m)-apple-macos26.0" -parse-as-library -I "$BIN_DIR" \
    Sources/Centerline/BalancedLineLayout.swift Sources/Centerline/ReadingSurface.swift Tests/ReadingSurfaceChecks.swift \
    "$BIN_DIR/PrompterCore.o" -o "$CHECK_DIR/ReadingSurfaceChecks"
"$CHECK_DIR/ReadingSurfaceChecks"
