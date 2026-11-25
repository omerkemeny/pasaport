#!/bin/zsh
set -e
ROOT="${0:A:h:h:h}"
cd "$ROOT"
mkdir -p build
swiftc -swift-version 5 -target arm64-apple-macosx14.0 -Onone \
  Pasaport/Pasaport/Models/*.swift Pasaport/Pasaport/Engine/*.swift Pasaport/Pasaport/Features/Lesson/AnswerState.swift \
  tools/tests/main.swift -o build/tests 2>&1 | grep -E "error" -A3 | head -40 || true
PASAPORT_CONTENT_DIR="$ROOT/Pasaport/Pasaport/Resources/content" ./build/tests
