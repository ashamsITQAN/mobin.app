"""«المفصل في تجويد كلام الله المنزل»، إعداد أحمد محمود شمس، from its public API (https://almufassal.com/api.html)
into the app's per-page content files.
Usage: python3 scripts/mufassal.py <public dir>

The API's terms: an app takes this content from the API and keeps it updated from it, not a frozen copy. The daily
build runs this script, so every build carries the API's latest version; nothing of it is kept in this repository.
Run after the mushaf pages are fetched: it reads public/content/ayah-text to know which page each ayah is on.

Each ayah becomes {"النص": one line per word, "{word}: its rules", "الهامش": the ayah's own notes}. A note a word
points to is set right after that word's line as ¬…¥, which the app shows as a numbered note under the text;
a note of the ayah as a whole (heading_footnotes) goes under the text unnumbered. The text is the API's, unchanged."""
import glob, json, os, sys, urllib.request

API = "https://almufassal.com/api/v1/all.json?app=mubeen"
dst = sys.argv[1]
ayah_page = {}
for f in sorted(glob.glob(os.path.join(dst, "content/ayah-text/*.json"))):
    for k, v in json.load(open(f, encoding="utf8")).items():
        ayah_page[k] = v["الصفحة"]
if not ayah_page:
    sys.exit("public/content/ayah-text is empty: fetch the pages first")

req = urllib.request.Request(API, headers={"User-Agent": "mubeen-quran-app build", "Accept-Encoding": "identity"})
data = json.load(urllib.request.urlopen(req, timeout=180))
by_page, missing, ayat, other_page = {}, [], 0, 0
for s in data["surahs"]:
    for a in s["ayat"]:
        ayat += 1
        key = f"{a['surah']}:{a['ayah']}"
        if key not in ayah_page: missing.append(key); continue
        if a.get("page") and a["page"] != ayah_page[key]: other_page += 1
        notes = {m["n"]: m["text"].strip() for m in a.get("margin") or []}
        lines, used = [], set()
        for r in a.get("rules") or []:
            line = f"{r['word']}: {r['text'].strip()}"
            for n in r.get("footnotes") or []:
                if n in notes: line += f"¬{notes[n]}¥"; used.add(n)
            lines.append(line)
        if not lines: continue
        entry = {"النص": "\n".join(lines)}
        rest = [notes[n] for n in (a.get("heading_footnotes") or []) if n in notes and n not in used]
        rest += [t for n, t in notes.items() if n not in used and n not in (a.get("heading_footnotes") or [])]
        if rest: entry["الهامش"] = "\n".join(rest)
        by_page.setdefault(ayah_page[key], {})[key] = entry
out = os.path.join(dst, "content", "mufassal-tajweed"); os.makedirs(out, exist_ok=True)
for n in set(ayah_page.values()):
    json.dump(by_page.get(n, {}), open(os.path.join(out, f"{n:03d}.json"), "w", encoding="utf8"), ensure_ascii=False, separators=(",", ":"))
print(f"mufassal-tajweed: API version {data.get('version')} of {data.get('version_date')}, {ayat} ayat, "
      f"{sum(len(v) for v in by_page.values())} placed on {len(by_page)} pages, page differs from the API's in {other_page}, not placed: {missing[:10]}")
if missing or ayat < 6236: sys.exit(1)
