#!/usr/bin/env bash
# Makes Turnkeeper's Mac App Store screenshots, 1440x900, with tabletop-kit's store-screenshots-mac.sh: the same
# demos as the iOS set, with the Community Use art. It needs a desktop session, Accessibility and Screen Recording
# for the terminal, and Turnkeeper not running. The sandboxed app reads the art from its own container's tmp folder.
# It runs under Turnkeeper's own bundle ID, so it shares the installed app's container: the library is safe (the demo
# is in memory), but the window sizes it leaves behind may make the installed Turnkeeper open at screenshot size.
#
# Usage: scripts/store-screenshots-mac.sh <out-dir>
#   writes <out-dir>/mac-<nn>-<name>.png, as tableside-store's turnkeeper/screenshots/macos/en-US
#
# KIT  the tabletop-kit checkout (default ../tabletop-kit beside this repository's main checkout)
# APP  the built app (default build/Turnkeeper.app; make app)
set -euo pipefail
cd "$(dirname "$0")/.."

OUT_DIR="${1:?usage: scripts/store-screenshots-mac.sh <out-dir>}"
KIT="${KIT:-$HOME/git/tableside-toolkit/tabletop-kit}"
APP="${APP:-build/Turnkeeper.app}"
WORK="$PWD/tmp/store-screenshots/mac"

fail() { echo "store-screenshots-mac failed: $1" >&2; exit 1; }
[[ -d "$APP" ]] || fail "no app at $APP (make app)"
BUNDLE_ID="$(plutil -extract CFBundleIdentifier raw "$APP/Contents/Info.plist")"
ART="$HOME/Library/Containers/$BUNDLE_ID/Data/tmp/TurnkeeperStoreArt"
trap 'rm -rf "$ART"' EXIT
rm -rf "$ART" "$WORK"
mkdir -p "$WORK"
scripts/store/prepare-art.sh "$ART" > /dev/null

# Usage: shot <name> <demo> [style] [clicks] [launch-argument...]
shot() {
    echo "Taking mac-$1..."
    CLICKS="${4:-}" BEFORE_CAPTURE="${BEFORE_CAPTURE:-}" "$KIT/scripts/store-screenshots-mac.sh" "$APP" "$WORK/mac-$1.png" \
        --demo "$2" -boardStyle "${3:-painted}" --store-art "$ART" -ApplePersistenceIgnoreState YES "${@:5}"
    wait_for_quit
}

# The kit asks the app to quit and returns; on a busy Mac it can still be running when the next shot starts.
wait_for_quit() {
    local tries=0
    while pgrep -x Turnkeeper > /dev/null; do
        (( ++tries <= 60 )) || fail "Turnkeeper didn't quit within a minute"
        sleep 1
    done
}

shot 01-board board
# The Mac's player screen is its own window, Players, opened from the Window menu.
BEFORE_CAPTURE="$PWD/scripts/store/mac-players.applescript" shot 02-player-screen board
shot 03-influence influence
shot 04-chase chase
shot 05-infiltration infiltration
shot 06-research research
shot 07-starfinder starfinder
# A linked rule on the card, in Flat: the weapon in the goblin's Items line.
shot 08-rules board flat "${RULE_CLICK:-805,302}"
shot 09-encounter planner
shot 10-scenario scenario

mkdir -p "$OUT_DIR"
rm -f "$OUT_DIR"/mac-[0-9]*.png
cp "$WORK"/*.png "$OUT_DIR"/
ls "$OUT_DIR"
