#!/usr/bin/env bash
# Copies the App Store screenshots' art (scripts/store/art.txt) into <out-dir> as "<name>.png", with any white
# background made transparent: a flood fill from every edge pixel, so white inside the figure stays. A picture whose
# corner is already transparent keeps its own transparency, soft shadows included.
#
# Usage: scripts/store/prepare-art.sh <out-dir>
# BLOG   the Paizo Blog Community Use folder (default ~/git/tableside-toolkit/community-use-artwork/paizo-blog)
set -euo pipefail
cd "$(dirname "$0")/../.."
OUT="${1:?usage: scripts/store/prepare-art.sh <out-dir>}"
BLOG="${BLOG:-$HOME/git/tableside-toolkit/community-use-artwork/paizo-blog}"
mkdir -p "$OUT"
grep -v '^#' scripts/store/art.txt | while IFS='|' read -r name file; do
    [[ -f "$BLOG/$file" ]] || { echo "prepare-art failed: no $file in $BLOG" >&2; exit 1; }
    if [[ "$(magick "$BLOG/$file" -format '%[fx:p{0,0}.a]' info:)" == 0 ]]; then
        magick "$BLOG/$file" -trim +repage "$OUT/$name.png"
        continue
    fi
    # A 1-pixel white border joins every edge, so one fill from the corner reaches the whole background.
    magick "$BLOG/$file" -alpha set -bordercolor white -border 1 -fuzz 6% -fill none \
        -draw "color 0,0 floodfill" -shave 1x1 -trim +repage "$OUT/$name.png"
done
ls "$OUT"
