#!/usr/bin/env bash
# Downloads the mushaf pages from quran.ws, divided into words and each word into its letters (the letter bundle, which the
# tajweed colouring needs), and builds public/pages, public/data, public/content.
# With QSVG_DIR set, the extracted bundle is kept there for scripts/tajweed.sh.
set -euo pipefail
cd "$(dirname "$0")/.."
QSVG_VERSION=v2.0.1
TMP="$(mktemp -d)"
curl -fsSL --retry 3 -o "$TMP/q.tar.gz" "https://github.com/quran-ws/quran-svg-elements/releases/download/$QSVG_VERSION/quran-svg-elements-hafs-kfgqpc-letters.tar.gz"
tar xzf "$TMP/q.tar.gz" -C "$TMP" && rm "$TMP/q.tar.gz"
python3 scripts/build.py "$TMP/quran-svg-elements-hafs-kfgqpc" public
python3 scripts/surah_names.py "$TMP/quran-svg-elements-hafs-kfgqpc" public   # the surahs' names as the mushaf draws them, for the head of the page
if [ -n "${QSVG_DIR:-}" ]; then rm -rf "$QSVG_DIR"; mv "$TMP/quran-svg-elements-hafs-kfgqpc" "$QSVG_DIR"; fi
rm -rf "$TMP"
