# mydeen.tappstudio.in

Landing site and store-required pages for **My Deen: Namaz & Amal Tracker** (tappStudio). Plain static HTML on GitHub Pages: no build step, no framework. Work happens on `release`, and Pages publishes `release` from the repo root.

| URL | File | Notes |
|---|---|---|
| `/` | `index.html` | Landing, with inline CSS and JS: hero sea whose sky follows the visitor's time of day (dark mode is the "night sea", saved in `localStorage` as `mydeen.theme`), the tap-to-try Namaz strip, the Shipyard fleet rail and try-on swatches, Set sail with the lighthouse, an example weekly leaderboard with the hide switch, features, the screenshot gallery and lightbox, PRO, FAQ, a link to Misbaha and the footer |
| `/privacy-policy/` | `privacy-policy/index.html` | `noindex`, built from `legal-src/privacy-policy.md` |
| `/terms/` | `terms/index.html` | `noindex`, built from `legal-src/terms.md` |
| `/support/` | `support/index.html` | `noindex`, also the data-deletion page (`/support/#data-deletion`, the footer's "Delete my data") |

The old `tappstudio.in/mydeen/*` URLs redirect here.

## Local preview

```bash
python3 -m http.server 8126
```

Add `?h=6` (any hour 0 to 24) to the landing URL to see the hero sky at that time of day: dawn, day, dusk or night. Dark mode always shows the night sea.

## Editing the legal pages

Edit the Markdown in `legal-src/`, then regenerate the HTML (needs `pip install markdown`):

```bash
python3 tools/build_legal.py
```

The pages share `assets/legal.css` and follow the home page's light or dark choice.

## Rebuilding the assets

```bash
sh assets/build-assets.sh
```

It reads the My Deen app repo (`~/Projects/MyDeen`, or set `MYDEEN_REPO`) and needs Google Chrome, `cwebp`/`dwebp` (`brew install webp`), `sips`, and `pyftsubset` (`pip install fonttools brotli`) for the fonts:

- `assets/shots/` are the store slides, `store/screenshots_v3/png/01-namaz.png` to `10-pro.png`, at 660x1434 WebP.
- `assets/screens/` are the bare app screens (no caption, frame or floating card) inside the CSS `.device` frames in the hero and Set sail. Render them again with `sh assets/render-screens.sh` (needs Chrome and `cwebp`). The floating cards on top are plain HTML in `index.html`.
- `assets/icon-512.png`, `apple-touch-icon.png`, `favicon-48.png` and `icon-192.webp` come from `assets/icons/ios_icon.png`.
- `assets/ships/<id>.webp` are 17 of the 28 ships from `assets/images/ships/<id>/side*.webp`. The app's ship art is greyscale with a mask per zone, so `tools/render-ships.html` paints each one in headless Chrome with a loadout from the app's palette (`lib/pages/shipyard/fleet_catalog.dart`). `tryon_*.webp` keep the Royal dhow's greyscale art and its hull, sail and flag masks for the page's try-on swatches, which paint them the same way in the browser.
- `assets/fonts/prompt-{400,500,600,700}.woff2` are Latin subsets of the app's Prompt fonts, so the page makes no Google Fonts call.
- `assets/og.png` (1200x630) is rendered from `assets/og-src/og.html`. `favicon.ico` at the root is a 48 px copy of the icon for browsers that ask for it.
- `assets/appstore.webp` and `playstore.webp` are the official store badges, copied from the tappstudio-landing repo's `public/images/`; `assets/misbaha-icon.webp` is Misbaha's icon from the same repo.

## Hosting

- `CNAME` holds `mydeen.tappstudio.in`. DNS: a `CNAME` record `mydeen` → `ibrahimbroachwala.github.io` at the tappstudio.in DNS provider (Hostinger).
- On GitHub: Settings → Pages → Deploy from a branch → `release`, `/ (root)`. Set the custom domain to `mydeen.tappstudio.in`, then turn on Enforce HTTPS once the certificate is issued.
- `.nojekyll` turns off Jekyll, so `legal-src/` and `tools/` are served as plain files (they hold nothing secret).
