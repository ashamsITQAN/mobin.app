"""Tajweed colouring of the printed mushaf page itself (Ahmad, Dec 2026).

Usage (scripts/tajweed.sh runs both):
  python3 scripts/tajweed.py edition <letters bundle dir> <edition.json>      the page words as an edition for the engine
  python3 scripts/tajweed.py build <letters bundle dir> <annotations.json> <rules.json> <public dir>

The page is quran.ws's letter bundle (quran-svg-elements v2.0.1): every letter of every word is its own <g class="letter">,
and every path in it carries, directly or through its letter, `data-at`: the code-point offset in the word's KFGQPC text
(`qpc`) of the character it draws. The rulings are quran.ws's quran-tajweed engine and corpus (CC BY 4.0) run over that very
text, the words of each ayah joined by one space (the annotations' own edition digest is checked against it here).
Nothing is corrected: a span is carried onto the characters it covers, and a letter it covers takes its own marks with it.

Writes:
  public/content/tajweed/{page}.json  {"s:a:w": [[at, hukum, ...], ...]}  the hukums on each character of each word
  public/data/tajweed-rules.json      the hukums' names and their category and topic, in Arabic
"""
import glob, hashlib, json, os, sys, unicodedata

mode, src = sys.argv[1:3]

words, page_of = {}, {}
for f in sorted(glob.glob(os.path.join(src, "index/by-page/*.json"))):
    side = json.load(open(f, encoding="utf8"))
    for w in side["words"]:
        s, a, n = map(int, w["word_key"].split(":"))
        words.setdefault(f"{s}:{a}", []).append((n, w["qpc"], w["word_key"]))
        page_of[w["word_key"]] = side["page"]
for k in words: words[k].sort()
text = {k: " ".join(q for _, q, _ in ws) for k, ws in words.items()}
order = sorted(text, key=lambda k: tuple(map(int, k.split(":"))))
if mode == "edition":
    json.dump({"id": "quran-svg-elements-kfgqpc", "riwayah": "hafs-an-asim", "script": "uthmani", "ayahs": {k: text[k] for k in order}},
              open(sys.argv[3], "w", encoding="utf8"), ensure_ascii=False)
    sys.exit(print(f"tajweed: edition of {len(order)} ayahs from the page words"))
ann_path, rules_path, out = sys.argv[3:6]
ann = json.load(open(ann_path, encoding="utf8"))
rules = json.load(open(rules_path, encoding="utf8"))
digest = hashlib.sha256("\u0001".join(k + "\u0000" + text[k] for k in order).encode("utf8")).hexdigest()
if digest != ann["edition"]["sha256"]:
    sys.exit(f"tajweed: the page words give {digest}, the annotations were made on {ann['edition']['sha256']}; not used")

by_rule = {r["id"]: r["hukum"] for r in rules["rules"]}
hukums = [h["id"] for h in rules["hukums"]]
hidx = {h: i for i, h in enumerate(hukums)}
is_mark = lambda c: unicodedata.category(c) in ("Mn", "Me")

pages = {}
for k, spans in ann["spans"].items():
    t = text[k]
    base, owner = [], []   # for every code point of the ayah: (word key, offset in the word) or None at a space
    for _, q, wk in words[k]:
        if owner: owner.append(None)
        owner.extend((wk, i) for i in range(len(q)))
    on = {}
    for sp in spans:
        start, end, rule = sp[:3]
        fs, fe = (sp[3], sp[4]) if len(sp) > 4 else (start, end)
        h = hidx[by_rule[ann["ruleIds"][rule]]]
        cover = set(range(fs, fe))
        # a letter in the focus takes the marks written on it (the shaddah, the harakah, the sukoon) with it
        for i in range(fs, fe):
            if not is_mark(t[i]):
                j = i + 1
                while j < len(t) and is_mark(t[j]): cover.add(j); j += 1
        for i in cover:
            o = owner[i]
            if o: on.setdefault(o, set()).add(h)
    for (wk, at), hs in on.items():
        pages.setdefault(page_of[wk], {}).setdefault(wk, []).append([at, *sorted(hs)])

folder = os.path.join(out, "content/tajweed")
os.makedirs(folder, exist_ok=True)
for p, rows in pages.items():
    for v in rows.values(): v.sort()
    json.dump(rows, open(os.path.join(folder, f"{p:03d}.json"), "w", encoding="utf8"), ensure_ascii=False, separators=(",", ":"))
cats = {c["id"]: c for c in rules["categories"]}
meta = {
    "corpus": ann["corpusVersion"],
    "topics": [[t["id"], t["label"]["ar"]] for t in rules["topics"]],
    "cats": [[c["id"], c["label"]["ar"], c["topic"]] for c in rules["categories"] if not c.get("empty")],
    "hukums": [[h["id"], h["label"]["ar"], h["category"]] for h in rules["hukums"]],
}
json.dump(meta, open(os.path.join(out, "data/tajweed-rules.json"), "w", encoding="utf8"), ensure_ascii=False, separators=(",", ":"))
print(f"tajweed {ann['corpusVersion']}: {len(pages)} pages, {sum(len(r) for r in pages.values())} words coloured")
