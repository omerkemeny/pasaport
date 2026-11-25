#!/bin/zsh
# Typechecks the app twice with the command-line tools only (no Xcode needed):
#  1. macOS — the configuration the screenshot harness runs.
#  2. Mac Catalyst — here os(iOS) and canImport(UIKit) are true, so every iOS-only code path is compiled.
#     The only expected errors are VisionKit's DataScannerViewController being unavailable on Catalyst.
ROOT="${0:A:h:h}"
cd "$ROOT/Pasaport"
SOURCES=("${(@f)$(find Pasaport -name '*.swift')}")
echo "== macOS =="
swiftc -typecheck -swift-version 5 -target arm64-apple-macosx14.0 "${SOURCES[@]}" 2>&1 | grep -E "error|warning" | sort -u | head -40
echo "== iOS (Mac Catalyst) =="
SDK=$(xcrun --show-sdk-path); IOS=$SDK/System/iOSSupport
swiftc -typecheck -swift-version 5 -target arm64-apple-ios17.0-macabi -sdk "$SDK" \
  -Fsystem "$IOS/System/Library/Frameworks" -I "$IOS/usr/lib/swift" "${SOURCES[@]}" 2>&1 \
  | grep -E "error|warning" | grep -v "DataScannerViewController\|RecognizedItem\|unavailable in Mac Catalyst" | sort -u | head -40
echo "== done =="
