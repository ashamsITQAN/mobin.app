#!/usr/bin/env bash
# Builds what the app carries in its bundle and the repository does not keep: the 604 pages (assets/pages/NNN.mbn), the
# surahs' names as the mushaf draws them for the head of the page (assets/surah-names/NNN.svg, cut from the pages) and the
# mushaf's index and the words of its ayat (assets/data/meta.json, search.json), from the same download and the same script
# as the web app's own; and the list of the place window's services with the surahs' introductions (projects.json,
# surah-intro.json), copied from the web app's data.
set -euo pipefail
cd "$(dirname "$0")/../.."
[ -f public/pages/604.svg ] && [ -f public/data/meta.json ] || ./scripts/fetch-pages.sh
mkdir -p mobile/assets/pages mobile/assets/data
python3 mobile/tool/pages.py public/pages mobile/assets/pages
python3 scripts/surah_names.py public mobile/assets   # (public/pages are the quran.ws pages as they came)
cp public/data/meta.json public/data/search.json public/data/projects.json public/data/surah-intro.json public/data/letters.json mobile/assets/data/
