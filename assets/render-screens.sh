#!/bin/sh
# Render bare app screens (no store panel, caption, frame or lifted card) from the
# MyDeen store screenshot sources, for the CSS device frames on the home page.
#   sh assets/render-screens.sh            -> assets/screens/NN-name.webp (628x1376)
# Needs Google Chrome, cwebp and network (Google Fonts). Source: ~/Projects/MyDeen/store/screenshots_v4/src
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
SRC="${SRC:-$HOME/Projects/MyDeen/store/screenshots_v4/src}"
CHROME="${CHROME:-/Applications/Google Chrome.app/Contents/MacOS/Google Chrome}"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
mkdir -p "$HERE/screens"

for name in 01-namaz 03-widgets 04-sail 09-qibla; do
  # Same panel, with everything but the phone screen hidden and the phone at 0,0.
  sed "s#<head>#<head><base href=\"file://$SRC/\">#" "$SRC/$name.html" \
    | sed "s#</head>#<style>body{background:transparent!important;margin:0!important}body::before,body::after,.caption,.float,.lift,.bg-art,.mascot,.speech,.focus-fade,.bg-layer,.arch,.lantern,.crescent,.k8,.phone.back{display:none!important}.stage{transform:none!important;inset:0!important}.phone:not(.back){position:absolute!important;left:0!important;top:0!important;padding:0!important;background:none!important;box-shadow:none!important;border-radius:0!important}.phone::before,.phone::after{display:none!important}.screen{border-radius:0!important}</style></head>#" \
    > "$TMP/$name.html"
  png="$TMP/$name.png"
  "$CHROME" --headless=new --hide-scrollbars --no-first-run --disable-extensions \
    --user-data-dir="$TMP/profile" --allow-file-access-from-files \
    --force-device-scale-factor=2 --window-size=314,688 --virtual-time-budget=5000 \
    --screenshot="$png" "file://$TMP/$name.html" >/dev/null 2>&1 &
  pid=$!; i=0
  while [ ! -s "$png" ] && [ $i -lt 60 ]; do sleep 0.5; i=$((i + 1)); done
  sleep 0.5; kill $pid 2>/dev/null || true; wait $pid 2>/dev/null || true
  cwebp -quiet -q 84 "$png" -o "$HERE/screens/$name.webp"
  echo "rendered screens/$name.webp"
done
