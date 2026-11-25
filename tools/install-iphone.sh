#!/bin/zsh
# Build Pașaport for a connected iPhone and install it.
# Requirements (one time): Xcode → Settings → Accounts → add your Apple ID; iPhone connected by cable,
# unlocked, "Trust this computer" accepted, and Developer Mode on (Settings → Privacy & Security → Developer Mode).
# Usage: tools/install-iphone.sh [TEAM_ID]
set -e
ROOT="${0:A:h:h}"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
cd "$ROOT"
python3 tools/build_content.py > /dev/null
python3 tools/glosses.py merge > /dev/null

TEAM="$1"
if [ -z "$TEAM" ]; then
  # First team id known to Xcode (personal teams included).
  TEAM=$(grep -m1 "DEVELOPMENT_TEAM = " Pasaport/Pasaport.xcodeproj/project.pbxproj | tr -d ' ";' | cut -d= -f2)
fi
[ -n "$TEAM" ] || { echo "No signing team found. Open Xcode → Settings → Accounts, add your Apple ID, then run again (or pass the team id)."; exit 1; }
echo "Signing team: $TEAM"

DEVICE_ID=$(xcrun devicectl list devices 2>/dev/null | grep -E "physical" | grep -E "connected|available" | head -1 | grep -oE "[0-9A-F]{8}-[0-9A-F]{16}|[0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{12}" | head -1)
[ -n "$DEVICE_ID" ] || { echo "No connected iPhone found. Plug it in, unlock it and tap Trust."; xcrun devicectl list devices; exit 1; }
echo "iPhone: $DEVICE_ID"

xcodebuild -project Pasaport/Pasaport.xcodeproj -scheme Pasaport -configuration Release \
  -destination "id=$DEVICE_ID" -derivedDataPath build/DerivedData \
  DEVELOPMENT_TEAM="$TEAM" -allowProvisioningUpdates build 2>&1 | grep -E "error:|BUILD (SUCCEEDED|FAILED)" | head -40

APP="build/DerivedData/Build/Products/Release-iphoneos/Pasaport.app"
[ -d "$APP" ] || { echo "Build did not produce $APP"; exit 1; }
xcrun devicectl device install app --device "$DEVICE_ID" "$APP"
xcrun devicectl device process launch --device "$DEVICE_ID" com.studygroup.pasaport || echo "Installed. If it does not open: iPhone Settings → General → VPN & Device Management → trust your developer certificate."
