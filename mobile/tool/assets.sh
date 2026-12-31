#!/usr/bin/env bash
# Builds what the app carries in its bundle and the repository does not keep: the 604 pages (assets/pages/NNN.mbn), the
# surahs' names as the mushaf draws them for the head of the page (assets/surah-names/NNN.svg, cut from the pages) and the
# mushaf's index and the words of its ayat (assets/data/meta.json, search.json), from the same download and the same script
# as the web app's own; the list of the place window's services with the surahs' introductions (projects.json,
# surah-intro.json), copied from the web app's data; and the site's files that colour the words of the page (assets/seed).
set -euo pipefail
cd "$(dirname "$0")/../.."
[ -f public/pages/604.svg ] && [ -f public/data/meta.json ] || ./scripts/fetch-pages.sh
mkdir -p mobile/assets/pages mobile/assets/data
python3 mobile/tool/pages.py public/pages mobile/assets/pages
python3 scripts/surah_names.py public mobile/assets   # (public/pages are the quran.ws pages as they came)
cp public/data/meta.json public/data/search.json public/data/projects.json public/data/surah-intro.json public/data/letters.json mobile/assets/data/
# and the first copy of what colours the words of the page, as the site has it today (tool/seed.py says what and why)
python3 mobile/tool/seed.py mobile/assets/data/projects.json mobile/assets/seed
# the article «تعرّف على مبين», for a first reading with no connection (read again from the site after)
cp public/data/about.json "mobile/assets/seed/data~about.json"
# the ornaments of printed mushafs («زخرفة المصحف») and the juz's names as the mushaf draws them, as the web app has them
mkdir -p mobile/assets/ornaments mobile/assets/juz-names
cp public/ornaments/*.json public/ornaments/*.webp mobile/assets/ornaments/
cp public/juz-names/*.svg mobile/assets/juz-names/
