#!/usr/bin/env bash
# Tajweed colouring of the printed page (scripts/tajweed.py): quran.ws's quran-tajweed engine and corpus, at a pinned commit,
# run over the words of the letter pages that scripts/fetch-pages.sh left in $1.
# Usage: scripts/tajweed.sh <letters bundle dir> <public dir>
set -euo pipefail
QT_COMMIT=56f97dbbf07afd93de65019c437dcbdd0ccb02ea   # quran-ws/quran-tajweed main, 7 Dec 2026, corpus 0.4.2
BUNDLE="$1"; PUB="$2"; HERE="$(cd "$(dirname "$0")" && pwd)"
W="$(mktemp -d)"
git -C "$W" init -q qt && git -C "$W/qt" fetch -q --depth 1 https://github.com/quran-ws/quran-tajweed.git "$QT_COMMIT" && git -C "$W/qt" checkout -q FETCH_HEAD
(cd "$W/qt" && npx -y pnpm@9.15.0 install --frozen-lockfile --ignore-scripts >/dev/null)
python3 "$HERE/tajweed.py" edition "$BUNDLE" "$W/edition.json"
(cd "$W/qt" && node_modules/.bin/tsx scripts/check-edition.ts "$W/edition.json" | tail -3)
(cd "$W/qt" && node_modules/.bin/tsx scripts/annotate.ts "$W/edition.json" "$W/annotations.json" | tail -3)
python3 "$HERE/tajweed.py" build "$BUNDLE" "$W/annotations.json" "$W/qt/packages/rules/rules.json" "$PUB"
rm -rf "$W"
