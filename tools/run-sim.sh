#!/bin/zsh
# Build Pașaport for the iOS Simulator, install it on a booted (or freshly booted) iPhone simulator and launch it.
# Usage: tools/run-sim.sh ["iPhone 17 Pro"]
set -e
ROOT="${0:A:h:h}"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
cd "$ROOT"
python3 tools/build_content.py > /dev/null
python3 tools/glosses.py merge > /dev/null

DEVICE="$1"
if [ -z "$DEVICE" ]; then
  DEVICE=$(xcrun simctl list devices available | grep -E "iPhone" | grep -v "SE" | head -1 | sed -E 's/^ *([^(]+) \(.*/\1/' | sed 's/ *$//')
fi
[ -n "$DEVICE" ] || { echo "No iPhone simulator found. Install the iOS platform: xcodebuild -downloadPlatform iOS"; exit 1; }
echo "Simulator: $DEVICE"

xcodebuild -project Pasaport/Pasaport.xcodeproj -scheme Pasaport -configuration Debug \
  -destination "platform=iOS Simulator,name=$DEVICE" -derivedDataPath build/DerivedData \
  CODE_SIGNING_ALLOWED=NO build 2>&1 | grep -E "error:|warning: unre|BUILD (SUCCEEDED|FAILED)" | head -60

APP="build/DerivedData/Build/Products/Debug-iphonesimulator/Pasaport.app"
[ -d "$APP" ] || { echo "Build did not produce $APP"; exit 1; }
xcrun simctl boot "$DEVICE" 2>/dev/null || true
xcrun simctl install "$DEVICE" "$APP"
xcrun simctl launch "$DEVICE" com.studygroup.pasaport
echo "Launched on $DEVICE"
