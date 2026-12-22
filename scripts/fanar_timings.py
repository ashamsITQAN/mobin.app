"""Word and sentence timings from Fanar, for every recitation Fanar times by the word (timing_level "word").

python3 scripts/fanar_timings.py public

Fanar's public API gives them with a recitation's surah (include_words, include_sentences). Each surah becomes
public/timings/<id>/NNN.json in the form scripts/timings.py writes (the app reads only that form), and the recitation is
listed in public/data/timings.json. Read at every build (daily), so a recitation Fanar times is followed word by word
in the app the next morning (Ahmad, 20 Dec 2026: al-Daghriri's new timings did not show). Where Fanar times a surah
by the word, its timing replaces the file kept in the repository (Munajjam's, listed in data/timings.json), so a new
timing uploaded to Fanar reaches the app (Ahmad, 22 Dec 2026: Mobin did not get the updates); a kept file stays only for
a surah Fanar does not time by the word. Shown as Fanar gives them: nothing is mended.
Output: {surah, ayahs: {n: [[word, start, end], ...]}, groups: [[start, end, first ayah, last ayah], ...], at: {n: [start, end]}}.
"""
import json, os, sys, time, urllib.request
from concurrent.futures import ThreadPoolExecutor

API = "https://api.cms.itqan.dev"
pub = sys.argv[1]


def get(path):
    # Fanar answers 429 (Too Many Requests) when asked too fast: wait as long as it says (Retry-After), or longer each time.
    for attempt in range(7):
        try:
            req = urllib.request.Request(API + path, headers={"Accept-Language": "ar", "User-Agent": "iqra-build"})
            with urllib.request.urlopen(req, timeout=180) as r:
                return json.load(r)
        except Exception as e:
            if attempt == 6:
                raise
            wait = 5 * 2 ** attempt
            if getattr(e, "code", None) == 429:
                try:
                    wait = max(wait, int(e.headers.get("Retry-After") or 0))
                except ValueError:
                    pass
            time.sleep(min(wait, 120))


listed_file = os.path.join(pub, "data", "timings.json")
listed = json.load(open(listed_file, encoding="utf8"))
recs = [x for x in get("/recitations/?page_size=200")["results"] if x.get("timing_level") == "word"]


blank = []


def surah(rid, n):
    res = get(f"/recitations/{rid}/?surah={n}&page_size=1&include_words=true&include_sentences=true")["results"]
    t = next((x for x in res if x.get("surah_number") == n), None)
    if not t or not t.get("words_timings"):
        return None
    num = lambda k: int(str(k).split(":")[1])
    ayahs, at = {}, {}
    for w in sorted(t["words_timings"], key=lambda w: (num(w["ayah_key"]), w["start_ms"], w["order"])):
        if w.get("position") is None:   # a timed piece Fanar names no word for (text ""): nothing to light; counted for the report
            blank.append(f'{w["ayah_key"]} {w["start_ms"]}-{w["end_ms"]}')
            continue
        ayahs.setdefault(str(num(w["ayah_key"])), []).append([int(w["position"]), int(w["start_ms"]), int(w["end_ms"])])
    for a in t.get("ayahs_timings") or []:
        at[str(num(a["ayah_key"]))] = [int(a["start_ms"]), int(a["end_ms"])]
    groups = [[int(g["start_ms"]), int(g["end_ms"]), num(g["start_ayah_key"]), num(g["end_ayah_key"])]
              for g in sorted(t.get("sentences_timings") or [], key=lambda g: g["start_ms"])]
    out = os.path.join(pub, "timings", str(rid), f"{n:03d}.json")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    json.dump({"surah": n, "ayahs": ayahs, "groups": groups, "at": at}, open(out, "w", encoding="utf8"), separators=(",", ":"))
    return n


for x in recs:
    rid = x["id"]
    try:   # one recitation Fanar will not give now must not cost the others theirs
        with ThreadPoolExecutor(3) as ex:
            done = sorted(n for n in ex.map(lambda n: surah(rid, n), range(1, 115)) if n)
    except Exception as e:
        print("Fanar timings:", rid, "not read:", e)
        continue
    if done:
        listed[str(rid)] = sorted(set(listed.get(str(rid), [])) | set(done))
    print("Fanar timings:", rid, x["reciter"]["name"], "surahs with words:", len(done), "missing:", [n for n in range(1, 115) if n not in done],
          "pieces with no word:", len(blank), blank[:5])
    blank.clear()
json.dump(listed, open(listed_file, "w", encoding="utf8"), separators=(",", ":"))
