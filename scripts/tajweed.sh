#!/usr/bin/env bash
# Tajweed colouring of the printed page (scripts/tajweed.py): quran.ws's quran-tajweed engine and corpus, at a pinned commit,
# run over the words of the letter pages that scripts/fetch-pages.sh left in $1.
# Usage: scripts/tajweed.sh <letters bundle dir> <public dir>
set -euo pipefail
QT_COMMIT=18efc6e299a54d3ac36ec293f09dab634b3a4719   # quran-ws/quran-tajweed main, 19 Dec 2026, corpus 0.5.0, schemes 0.3.0
BUNDLE="$1"; PUB="$2"; HERE="$(cd "$(dirname "$0")" && pwd)"
W="$(mktemp -d)"
git -C "$W" init -q qt && git -C "$W/qt" fetch -q --depth 1 https://github.com/quran-ws/quran-tajweed.git "$QT_COMMIT" && git -C "$W/qt" checkout -q FETCH_HEAD
(cd "$W/qt" && npx -y pnpm@9.15.0 install --frozen-lockfile --ignore-scripts >/dev/null)
python3 "$HERE/tajweed.py" edition "$BUNDLE" "$W/edition.json"
(cd "$W/qt" && node_modules/.bin/tsx scripts/check-edition.ts "$W/edition.json" | tail -3)
(cd "$W/qt" && node_modules/.bin/tsx scripts/annotate.ts "$W/edition.json" "$W/annotations.json" | tail -3)
# the colourings of the printed tajweed mushafs (quran.ws's schemes), over the same words
cp "$HERE/tajweed_schemes.ts" "$W/qt/scripts/mobin-schemes.ts"
(cd "$W/qt" && node_modules/.bin/tsx scripts/mobin-schemes.ts "$W/edition.json" "$W/schemes.json")
python3 "$HERE/tajweed.py" build "$BUNDLE" "$W/annotations.json" "$W/qt/packages/rules/rules.json" "$PUB" "$W/schemes.json"
rm -rf "$W"
