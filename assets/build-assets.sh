#!/bin/sh
# Regenerates the site's derived assets from the My Deen app repo. There is no
# build step for the site itself. Re-run this whenever the source art changes.
#
#   sh assets/build-assets.sh
#
# Requires: Google Chrome, cwebp (brew install webp), sips (macOS built-in),
# ffmpeg, python3, and for the fonts step pyftsubset (pip install fonttools brotli).
set -e
cd "$(dirname "$0")/.."

APP="${MYDEEN_REPO:-$HOME/Projects/MyDeen}"
STORE="$APP/store/screenshots_v3"
SHIPS="$APP/assets/images/ships"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# 1. Store slides -> gallery images. Source is 1320x2868 PNG; downscaled to
#    660x1434 and encoded as WebP.
mkdir -p assets/shots
for f in "$STORE"/png/[0-9][0-9]-*.png; do
  n=$(basename "$f" .png)
  cp "$f" "$TMP/$n.png"
  sips -Z 1434 "$TMP/$n.png" >/dev/null
  cwebp -q 82 -m 6 -sharp_yuv "$TMP/$n.png" -o "assets/shots/$n.webp" >/dev/null 2>&1
done

# 2. App icon: 512 source, favicon, touch icon, a small webp for the header.
sips -Z 512 "$APP/assets/icons/ios_icon.png" --out assets/icon-512.png >/dev/null
cp assets/icon-512.png assets/apple-touch-icon.png && sips -Z 180 assets/apple-touch-icon.png >/dev/null
cp assets/icon-512.png assets/favicon-48.png && sips -Z 48 assets/favicon-48.png >/dev/null
cwebp -q 90 -m 6 -sharp_yuv -resize 192 192 assets/icon-512.png -o assets/icon-192.webp >/dev/null 2>&1
cp assets/favicon-48.png favicon.ico

# 3. Ship art. The app's ship art is greyscale with a mask per zone (hull,
#    sail, flag) that the app tints at runtime. Each fleet ship's side view is
#    cropped to its own content box (from the screenshots' ships-data.js, which
#    is generated from the app), then tools/render-ships.html paints it with a
#    loadout from the app's palette in headless Chrome. The try-on ship keeps
#    its greyscale art and masks, cropped to the same box, for the page's
#    paint, sail and flag swatches.
mkdir -p assets/ships
python3 - "$STORE/src/ships-data.js" "$SHIPS" "$TMP" <<'PY'
import json, subprocess, sys
src, ships, tmp = sys.argv[1:]
text = open(src).read()
data = json.loads(text[text.index('{'):text.rindex('}') + 1])
# id: hull sail flag, colours from lib/pages/shipyard/fleet_catalog.dart
FLEET = {
    "rowing_boat": "#A0662F #F5EBD7 #2D90B5", "hori": "#F2A33A #F5EBD7 #C0392B",
    "felucca": "#F3EAD7 #FFFFFF #1E8E5A", "fishing_boat": "#2D90B5 #F5EBD7 #FFB302",
    "mashua": "#C0392B #E8CFA0 #2D90B5", "kettuvallam": "#A0662F #E8CFA0 #1E8E5A",
    "mtepe": "#1E8E5A #F5EBD7 #FFB302", "sambuk": "#2D90B5 #FFFFFF #FFB302",
    "dhangi": "#6C3B6E #F4C7C3 #FFB302", "battil": "#A0662F #CCE0FF #C0392B",
    "pattamar": "#17475A #F5EBD7 #FFB302", "kotia": "#F2A33A #FFFFFF #2D90B5",
    "baghlah": "#17475A #F5EBD7 #1E8E5A", "boom": "#A0662F #F5EBD7 #1E8E5A",
    "jong": "#C0392B #E8CFA0 #FFB302", "royal_dhow": "#F3EAD7 #F5EBD7 #2D90B5",
    "safina": "#17475A #CCE0FF #FFB302",
}
TRYON = "royal_dhow"
def box(sid):
    l, t, r, b = data[sid]["side"]["content"]
    p = max(r - l, b - t) * 0.04
    l, t, r, b = max(0, int(l - p)), max(0, int(t - p)), min(1200, int(r + p)), min(800, int(b + p))
    w, h = r - l, b - t
    k = min(1, 480 / w)
    return [str(l), str(t), str(w), str(h)], [str(round(w * k)), str(round(h * k))]
for sid in FLEET:
    crop, size = box(sid)
    subprocess.run(["mkdir", "-p", f"{tmp}/{sid}"], check=True)
    for layer, name in (("", "base"), ("_hull", "hull"), ("_sail", "sail"), ("_flag", "flag")):
        subprocess.run(["dwebp", f"{ships}/{sid}/side{layer}.webp", "-crop", *crop, "-resize", *size,
                        "-o", f"{tmp}/{sid}/{name}.png"], check=True, capture_output=True)
        if sid == TRYON:
            subprocess.run(["cwebp", "-q", "86", "-m", "6", "-alpha_q", "100", f"{tmp}/{sid}/{name}.png",
                            "-o", f"assets/ships/tryon_{name}.webp"], check=True, capture_output=True)
json.dump(FLEET, open(f"{tmp}/ships.json", "w"))
PY
cp tools/render-ships.html "$TMP/render.html"
python3 -m http.server 8778 --directory "$TMP" >/dev/null 2>&1 &
SERVER=$!
sleep 1
"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" \
  --headless --disable-gpu --force-color-profile=srgb --virtual-time-budget=5000 \
  --dump-dom http://localhost:8778/render.html 2>/dev/null > "$TMP/dom.html"
kill $SERVER; wait $SERVER 2>/dev/null || true
python3 - "$TMP" <<'PY'
import base64, re, subprocess, sys
tmp = sys.argv[1]
dom = open(f"{tmp}/dom.html").read()
n = 0
for sid, b64 in re.findall(r"(\w+) data:image/png;base64,([A-Za-z0-9+/=]+)", dom):
    open(f"{tmp}/{sid}.png", "wb").write(base64.b64decode(b64))
    subprocess.run(["cwebp", "-q", "86", "-m", "6", "-alpha_q", "100", f"{tmp}/{sid}.png",
                    "-o", f"assets/ships/{sid}.webp"], check=True, capture_output=True)
    n += 1
print("ships painted:", n)
assert n, "no ships rendered"
PY

# 4. Nunito 400-800 (the app's font), Latin subset, vendored as woff2 so the
#    page makes no Google Fonts call.
if command -v pyftsubset >/dev/null 2>&1; then
  mkdir -p assets/fonts
  for w in Regular:400 Medium:500 SemiBold:600 Bold:700 ExtraBold:800; do
    pyftsubset "$APP/assets/fonts/Nunito-${w%%:*}.ttf" --flavor=woff2 \
      --unicodes="U+0000-00FF,U+0131,U+0152-0153,U+02BB-02BC,U+02C6,U+02DA,U+02DC,U+2000-206F,U+2190-2193,U+20AC,U+2122,U+2212,U+2215" \
      --layout-features='*' --output-file="assets/fonts/nunito-${w##*:}.woff2"
  done
  cp "$APP/assets/fonts/OFL-Nunito.txt" assets/fonts/
else
  echo "pyftsubset not found: fonts left as they are"
fi

# 5. Header video (the store's 21:9 loop), silent, 1600 px wide, and the
#    walnut mosque backdrop from the app's home header.
mkdir -p assets/video
VID="$APP/store/creative_assets/out/header_21x9_3840x1646_silent.mp4"
if command -v ffmpeg >/dev/null 2>&1 && [ -f "$VID" ]; then
  ffmpeg -loglevel error -y -i "$VID" -an -vf "scale=1600:-2,fps=30" -c:v libx264 -profile:v high -pix_fmt yuv420p -crf 29 -preset slow -movflags +faststart assets/video/sail.mp4
  ffmpeg -loglevel error -y -i "$VID" -an -vf "scale=1600:-2,fps=30" -c:v libvpx-vp9 -b:v 0 -crf 40 -row-mt 1 assets/video/sail.webm
  ffmpeg -loglevel error -y -ss 9.9 -i "$VID" -frames:v 1 -vf "scale=1600:-2" "$TMP/poster.png"
  cwebp -q 76 -m 6 "$TMP/poster.png" -o assets/video/sail-poster.webp >/dev/null 2>&1
else
  echo "ffmpeg or header video not found: video left as it is"
fi
cwebp -q 72 -m 6 -resize 1600 0 "$APP/assets/images/png/home_bg_walnut.png" -o assets/mosque.webp >/dev/null 2>&1

# 6. Open Graph card, rendered from assets/og-src/og.html at 1200x630. The site
#    is served locally so the card can load the fonts, icon and shots.
python3 -m http.server 8777 >/dev/null 2>&1 &
SERVER=$!
sleep 1
"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" \
  --headless --disable-gpu --hide-scrollbars --force-color-profile=srgb \
  --window-size=1200,630 --virtual-time-budget=3000 --screenshot=assets/og.png \
  http://localhost:8777/assets/og-src/og.html >/dev/null 2>&1
kill $SERVER; wait $SERVER 2>/dev/null || true

echo "Assets rebuilt."
