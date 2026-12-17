#!/usr/bin/env bash
# Builds what the app carries in its bundle and the repository does not keep: the 604 pages (assets/pages/NNN.mbn) and the
# mushaf's index (assets/data/meta.json), from the same download and the same script as the web app's own.
set -euo pipefail
cd "$(dirname "$0")/../.."
[ -f public/pages/604.svg ] && [ -f public/data/meta.json ] || ./scripts/fetch-pages.sh
mkdir -p mobile/assets/pages mobile/assets/data
python3 mobile/tool/pages.py public/pages mobile/assets/pages
cp public/data/meta.json mobile/assets/data/meta.json
