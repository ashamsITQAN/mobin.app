"""Converts a three-level recitation timing file (ayah, breath group, word), as Munajjam writes it, into the app's compact form.
Usage: python3 scripts/timings.py <timing.json> <public dir or extracted quran.ws bundle dir> <out.json>

Both Munajjam formats are read: the first (surah_id, riwaya) and format_version 2 (surah_number, riwayah, audio_sha256,
is_repetition on words and breath groups). The printed words come from the app's own pages (public/pages/*.svg, their
data-word-key and data-rasm-uthmani), or from a quran.ws bundle (index/by-page).

The reciter sometimes takes a breath and goes back a few words, so the file can list more words for an
ayah than the mushaf has. Each timed word is matched to its position in the printed ayah; a repeated
word points back at the same position, which is what lets the highlight jump back with the reciter.
Output: {surah, ayahs: {n: [[word, start, end], ...]}, groups: [[start, end, first ayah, last ayah], ...],
         at: {n: [start, end]}} in milliseconds; "at" (the ayahs' own bounds) serves a recitation Fanar has not timed."""
import json, glob, os, re, sys
src, base, out = sys.argv[1:4]
MARKS = re.compile(r"[ؐ-ًؚ-ٰٟۖ-ۭـ࣓-ࣿ‌-‏]")   # the marks only (the letters 0621-064a stay)
def fold(w):
    w = MARKS.sub("", w)
    for a, b in (("ٱ", "ا"), ("أ", "ا"), ("إ", "ا"), ("آ", "ا"), ("ى", "ي"), ("ؤ", "و"), ("ئ", "ي"), ("ء", ""), ("ة", "ه"), ("ـ", "")):
        w = w.replace(a, b)
    return w.strip()
d = json.load(open(src, encoding="utf8"))
surah = int(d.get("surah_number", d.get("surah_id")))
canon = {}
svgs = sorted(glob.glob(os.path.join(base, "pages/*.svg")))
if svgs:
    for f in svgs:
        for k, w in re.findall(r'data-word-key="(\d+:\d+:\d+)"[^>]*? data-rasm-uthmani="([^"]*)"', open(f, encoding="utf8").read()):
            s, a, i = map(int, k.split(":"))
            if s == surah: canon.setdefault(a, {})[i] = fold(w)
else:
    for f in sorted(glob.glob(os.path.join(base, "index/by-page/*.json"))):
        for x in json.load(open(f, encoding="utf8"))["words"]:
            s, a, i = map(int, x["word_key"].split(":"))
            if s == surah: canon.setdefault(a, {})[i] = fold(x["rasm_uthmani"])
ms = lambda v: round(float(v) * 1000)
ayahs, at, stats = {}, {}, {"ayahs": 0, "words": 0, "repeats": 0, "unmatched": 0, "uncovered": []}
for a in d["ayahs"]:
    n = int(a["ayah_number"]); c = [canon[n][i] for i in sorted(canon[n])]
    p, rows, part = 0, [], None   # part: a printed word read so far in pieces, its row and the letters heard so far
    for w in a["words"]:
        t = fold(w["word"]); j = None
        # a word Munajjam heard as two (al-Qarafi, al-Hijr 7: «لَّوْمَا» as «لَّوْ» then «مَا»): the second piece
        # lengthens the first piece's row, and the reading goes on after the word
        if part and t and c[part[0]].startswith(part[1] + t):
            rows[-1][2] = ms(w["end"]); part = (part[0], part[1] + t) if part[1] + t != c[part[0]] else None
            continue
        part = None
        wi = w.get("word_index")
        if isinstance(wi, int) and 1 <= wi <= len(c):   # format_version 2 says the word's place in the printed ayah
            j = wi - 1
            if w.get("is_repetition"): stats["repeats"] += 1
        elif p < len(c) and c[p] == t: j = p
        else:
            back = [k for k in range(min(p, len(c)) - 1, -1, -1) if c[k] == t]      # the reciter went back
            fwd = [k for k in range(p + 1, min(len(c), p + 4)) if c[k] == t]
            if back: j = back[0]; stats["repeats"] += 1
            elif fwd: j = fwd[0]
            elif t and p < len(c) and c[p].startswith(t): j = p; part = (p, t)   # its first piece
            else: j = min(p, len(c) - 1); stats["unmatched"] += 1
        rows.append([j + 1, ms(w["start"]), ms(w["end"])]); p = j + 1
    seen = {r[0] for r in rows}
    if len(seen) != len(c): stats["uncovered"].append(n)
    ayahs[str(n)] = rows; at[str(n)] = [ms(a["start"]), ms(a["end"])]; stats["ayahs"] += 1; stats["words"] += len(rows)
groups = [[ms(g["start_time"]), ms(g["end_time"]), int(g["ayah_numbers"][0]), int(g["ayah_numbers"][-1])] for g in d["breath_groups"]]
os.makedirs(os.path.dirname(out), exist_ok=True)
json.dump({"surah": surah, "ayahs": ayahs, "groups": groups, "at": at}, open(out, "w", encoding="utf8"), separators=(",", ":"))
print(surah, stats, "groups", len(groups), "bytes", os.path.getsize(out))
