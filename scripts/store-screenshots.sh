#!/usr/bin/env bash
# Makes Turnkeeper's App Store screenshots: the StoreScreenshots UI test, ten pictures a device, on a fresh iPhone,
# iPhone Duo and 13-inch iPad simulator. The demo gets Community Use art from scripts/store/prepare-art.sh, and its
# parties are iconic pregens with their Community Use portraits. Painted needs the skins' art in Generated/SkinArt
# (scripts/import-bestiary.sh).
#
# Usage: scripts/store-screenshots.sh <out-dir>
#   writes <out-dir>/{iphone,iphone-duo,ipad}-<nn>-<name>.png, as tableside-store's turnkeeper/screenshots/ios/en-US
#
# DEVICES  which sets to make (default "iphone iphone-duo ipad")
set -euo pipefail
cd "$(dirname "$0")/.."

OUT_DIR="${1:?usage: scripts/store-screenshots.sh <out-dir>}"
DEVICES="${DEVICES:-iphone iphone-duo ipad}"
WORK="$PWD/tmp/store-screenshots"
ART="$WORK/art"
CLONE=""

fail() { echo "store-screenshots failed: $1" >&2; exit 1; }
[[ -d Generated/SkinArt ]] || fail "import the painted skins' art first (scripts/import-bestiary.sh)"

cleanup() { [[ -z "$CLONE" ]] || { xcrun simctl shutdown "$CLONE" > /dev/null 2>&1 || true; xcrun simctl delete "$CLONE"; }; }
trap cleanup EXIT

# Usage: device_name <set>
device_name() {
    case "$1" in
        ipad) echo "Game Master's iPad" ;;
        *) echo "Game Master's iPhone" ;;
    esac
}

model() {
    case "$1" in
        iphone) echo "iPhone 18 Pro" ;;
        iphone-duo) echo "iPhone Duo" ;;
        ipad) echo "iPad Pro 13-inch (M5)" ;;
        *) fail "unknown device set $1" ;;
    esac
}

simulator_id() {
    xcrun simctl list devices available | sed -nE 's/^ *(.*) \(([0-9A-F-]{36})\) \(.*$/\1|\2/p' \
        | awk -F'|' -v name="$1" '$1 == name { id = $2 } END { print id }'
}

build() {
    echo "Building for testing..."
    xcodebuild build-for-testing -project ios/Turnkeeper.xcodeproj -scheme Turnkeeper-iPad \
        -destination "generic/platform=iOS Simulator" -derivedDataPath "$WORK/build" -skipPackageUpdates \
        TABLESIDE_SYNC_CONTAINER= > "$WORK/build.log" 2>&1 || { tail -n 30 "$WORK/build.log"; fail "the build failed"; }
}

# Usage: prepare <model> <device name>; a fresh, booted clone with the status bar at 9:41. The player screen shows
# the device's name as the table it follows, so the clone gets a GM's name.
prepare() {
    local source
    source="$(simulator_id "$1")"
    [[ -n "$source" ]] || fail "no simulator named $1 is installed"
    CLONE="$(xcrun simctl clone "$source" "$2")"
    xcrun simctl erase "$CLONE"
    xcrun simctl bootstatus "$CLONE" -b > /dev/null
    xcrun simctl status_bar "$CLONE" override --time 9:41 --dataNetwork wifi --wifiMode active --wifiBars 3 \
        --cellularMode active --cellularBars 4 --batteryState charged --batteryLevel 100
}

# Usage: shoot <set>
shoot() {
    local pictures="$WORK/$1" picture
    rm -rf "$pictures"
    mkdir -p "$pictures"
    prepare "$(model "$1")" "$(device_name "$1")"
    echo "Taking the $1 screenshots..."
    TEST_RUNNER_SCREENSHOT_DIR="$pictures" TEST_RUNNER_STORE_ART="$ART" \
        xcodebuild test-without-building -project ios/Turnkeeper.xcodeproj -scheme Turnkeeper-iPad \
        -destination "platform=iOS Simulator,id=$CLONE" -only-testing:TurnkeeperUITests/StoreScreenshots \
        -derivedDataPath "$WORK/build" > "$WORK/$1.log" 2>&1 || { tail -n 30 "$WORK/$1.log"; fail "the $1 tour failed"; }
    cleanup
    CLONE=""
    for picture in "$pictures"/*.png; do cp "$picture" "$WORK/final/$1-$(basename "$picture")"; done
}

rm -rf "$WORK/final" "$ART"
mkdir -p "$WORK/final"
scripts/store/prepare-art.sh "$ART" > /dev/null
build
for set in $DEVICES; do shoot "$set"; done
mkdir -p "$OUT_DIR"
# A set's older pictures go first, so a renamed shot doesn't leave its old one for the upload. The digit keeps
# "iphone" from matching "iphone-duo".
for set in $DEVICES; do rm -f "$OUT_DIR/$set"-[0-9]*.png; done
cp "$WORK"/final/*.png "$OUT_DIR"/
ls "$OUT_DIR"
