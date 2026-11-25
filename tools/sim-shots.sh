#!/bin/zsh
# Takes screenshots of the main screens on the booted simulator (after tools/run-sim.sh built the app).
# Seeds an onboarded learner so the tabs are reachable without tapping.
ROOT="${0:A:h:h}"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
DEV="${1:-booted}"
LANG_CODE="${2:-he}"
OUT="$ROOT/build/sim"; mkdir -p "$OUT"
BID=com.studygroup.pasaport
DATA=$(xcrun simctl get_app_container "$DEV" $BID data)
mkdir -p "$DATA/Library/Application Support/Pasaport"
cat > "$DATA/Library/Application Support/Pasaport/progress.json" <<JSON
{"profile":{"name":"Noa","avatar":"🙂","lang":"$LANG_CODE","onboarded":true,"soundOn":false,"autoSpeak":false},"xp":0}
JSON
shot() { # name, extra launch args...
  local name=$1; shift
  xcrun simctl terminate "$DEV" $BID >/dev/null 2>&1
  xcrun simctl launch "$DEV" $BID "$@" >/dev/null
  sleep ${WAIT:-4}
  xcrun simctl io "$DEV" screenshot "$OUT/$name.png" >/dev/null 2>&1
  sips -Z 1300 "$OUT/$name.png" --out "$OUT/$name-s.png" >/dev/null
  echo "shot $name"
}
shot "10-roadmap-$LANG_CODE"
shot "11-practice-$LANG_CODE" -tab practice
shot "12-tutor-$LANG_CODE" -tab tutor
shot "13-progress-$LANG_CODE" -tab progress
shot "14-lesson-$LANG_CODE" -lesson first
