#!/bin/sh
# Checks sharing the player screen across two simulators: an iPad shares the demo fight and an iPhone follows
# it, through a turn, and through a change made while the iPhone had another app in front. Saves pictures of
# both for looking at, and fails when the iPhone didn't join.
#
# HOST      name of the sharing simulator (default: the iPad the UI tests take)
# FOLLOWER  name of the following simulator (default: the iPhone the UI tests take)
# OUT       folder for the pictures (default: tmp/screenshots/sharing)
set -eu

cd "$(dirname "$0")/.."

BUNDLE=io.github.scooper4711.Turnkeeper
OUT="${OUT:-tmp/screenshots/sharing}"
rm -rf "$OUT"
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd)"
swift package resolve
. .build/checkouts/tabletop-kit/scripts/simulator-choice.sh
# Each is "<identifier> <name> on iOS <version>".
FOLLOWING="$(FAMILY=iPhone IPAD_SIMULATOR="${FOLLOWER:-}" chosen_simulator)"
[ -n "$FOLLOWING" ] || { echo "The sharing check failed: no simulator to follow with." >&2; exit 1; }
SHARING="$(FAMILY=iPad IPAD_SIMULATOR="${HOST:-}" chosen_simulator)"
[ -n "$SHARING" ] || { echo "The sharing check failed: no simulator to share from." >&2; exit 1; }
echo "${SHARING#* } shares, ${FOLLOWING#* } follows."
PHONE="${FOLLOWING%% *}"
HOST_NAME="${SHARING#* }"
HOST_NAME="${HOST_NAME% on iOS *}"

picture() { sleep "$2"; xcrun simctl io "$PHONE" screenshot "$OUT/$1.png" >/dev/null 2>&1; }
wait_for() { while [ ! -f "$OUT/$1" ]; do sleep 1; done; }

# The following simulator needs the app: build it there first.
xcrun simctl boot "$PHONE" 2>/dev/null || true
xcodebuild -project ios/Turnkeeper.xcodeproj -scheme Turnkeeper-iPad \
    -destination "platform=iOS Simulator,id=$PHONE" -derivedDataPath ios/build -skipPackageUpdates \
    CODE_SIGNING_ALLOWED=NO TABLESIDE_SYNC_CONTAINER= build | tail -n 1
xcrun simctl install "$PHONE" ios/build/Build/Products/Debug-iphonesimulator/Turnkeeper.app

SIMULATOR="$HOST_NAME" OUT="$OUT" ONLY=testSharingHost scripts/screenshot-tour.sh > "$OUT/host.log" 2>&1 &
TOUR=$!
wait_for share-sheet.png

xcrun simctl terminate "$PHONE" "$BUNDLE" 2>/dev/null || true
xcrun simctl launch "$PHONE" "$BUNDLE" --follow-table "$HOST_NAME" 4321 >/dev/null
picture follower-1-joined 8
touch "$OUT/followed"
wait_for share-host-next.png
picture follower-2-next-turn 3

# Another app in front, a change on the sharing device meanwhile, then back.
xcrun simctl launch "$PHONE" com.apple.mobilesafari >/dev/null
sleep 5
touch "$OUT/away"
wait_for share-host-damage.png
sleep 5
xcrun simctl launch "$PHONE" "$BUNDLE" >/dev/null
picture follower-3-back-from-another-app 5
touch "$OUT/done"
STATUS=0
wait "$TOUR" || STATUS=$?
cat "$OUT/host.log"
exit "$STATUS"
