#!/bin/zsh
# Builds the macOS screenshot harness from the app sources and renders PNGs into build/shots.
# Usage: tools/snapshot/run.sh [name-filter]
set -e
ROOT="${0:A:h:h:h}"
cd "$ROOT"
mkdir -p build/shots
SOURCES=("${(@f)$(find Pasaport/Pasaport -name '*.swift' ! -name 'PasaportApp.swift')}")

# Screens still being written get a placeholder so the harness always builds.
STUBS=build/stubs.swift
echo "import SwiftUI" > $STUBS
for T in SettingsView PracticeView TutorView ProgressTabView TeacherView; do
  grep -rqs "struct $T: View" Pasaport/Pasaport || echo "struct $T: View { var body: some View { Text(\"$T\") } }" >> $STUBS
done
grep -rqs "struct OnboardingView: View" Pasaport/Pasaport || echo "struct OnboardingView: View { var onDone: () -> Void; var body: some View { Text(\"Onboarding\") } }" >> $STUBS

rm -f build/snapshot
swiftc -swift-version 5 -target arm64-apple-macosx14.0 -Onone \
  "${SOURCES[@]}" tools/snapshot/main.swift tools/snapshot/extra.swift $STUBS \
  -o build/snapshot 2>&1 | grep -E "error" -A3 | head -80 || true
[ -x build/snapshot ] || { echo "BUILD FAILED"; exit 1; }
PASAPORT_CONTENT_DIR="$ROOT/Pasaport/Pasaport/Resources/content" ./build/snapshot build/shots "$1"
