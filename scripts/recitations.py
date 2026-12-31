"""The Hafs recitations in Fanar, each with the surahs it has and the surahs that carry ayah timings.

python3 scripts/recitations.py public/data/recitations.json

Fanar's public API (api.cms.itqan.dev) is read at build time, every day, so a recitation timed in Fanar is offered for
memorising in the app the next morning, surah by surah, without each device asking Fanar about every recitation.
Output: [{id, reciter, riwayah, title, publisher, surahs: [n, ...], timed: [n, ...]}], timed recitations first.
If Fanar cannot be read the file is left as it was and the app asks Fanar itself, as it did before.
"""
import json, os, re, sys, time, urllib.request
from concurrent.futures import ThreadPoolExecutor

API = "https://api.cms.itqan.dev"
# The app's key, where the build has it, so that Fanar knows these requests are Mobin's
HEADERS = {"Accept-Language": "ar", "User-Agent": "iqra-build", "X-Client-Name": "mobin-build"}
if os.environ.get("ITQAN_API_KEY", "").strip():
    HEADERS["X-API-Key"] = os.environ["ITQAN_API_KEY"].strip()
out = sys.argv[1]


def get(path):
    # Fanar's cache tells answers apart by address only, not by language: without a name of our own, Arabic asked for may
    # come back in English, as another had asked just before (28 Dec 2026: the site went out with no reciters for it).
    path += "&client=mobin-ar"
    # Fanar answers 429 (Too Many Requests) when asked too fast: wait as long as it says (Retry-After), or longer each time.
    for attempt in range(7):
        try:
            req = urllib.request.Request(API + path, headers=HEADERS)
            with urllib.request.urlopen(req, timeout=180) as r:
                return json.load(r)
        except Exception as e:
            if attempt == 6:
                raise
            if getattr(e, "code", None) == 401 and HEADERS.pop("X-API-Key", None):   # a revoked key: go on without one
                print("::warning::Fanar refused FANAR_API_KEY; read without it")
                continue
            wait = 5 * 2 ** attempt
            if getattr(e, "code", None) == 429:
                try:
                    wait = max(wait, int(e.headers.get("Retry-After") or 0))
                except ValueError:
                    pass
            time.sleep(min(wait, 120))


recs = [x for x in get("/recitations/?page_size=200")["results"]
        if x.get("riwayah") and "حفص" in x["riwayah"]["name"] and (x.get("surahs_count") or 0) > 0]


def title(x):
    """The recitation's title without its reciter's name: a list shows the title after the name, to tell two recitations of
    one reciter apart (Ahmad, 31 Dec 2026: al-Husary's name stood twice in both of his)."""
    return re.sub(r"\s+لل(?:قارئ|شيخ)(?:\s+الشيخ)?\s+" + re.escape(x["reciter"]["name"]), "", x.get("name") or "").strip()


def one(x):
    tracks = get(f"/recitations/{x['id']}/?page_size=114")["results"]
    have = sorted({t["surah_number"] for t in tracks if t.get("audio_url")})
    timed = sorted({t["surah_number"] for t in tracks if t.get("audio_url") and t.get("ayahs_timings")})
    row = {"id": str(x["id"]), "reciter": x["reciter"]["name"], "riwayah": x["riwayah"]["name"], "title": title(x),
           "publisher": (x.get("publisher") or {}).get("name") or "", "surahs": have, "timed": timed}
    return row


with ThreadPoolExecutor(3) as ex:
    rows = [r for r in ex.map(one, recs) if r["surahs"]]
if not rows:   # an empty list is a fault, not an answer: without the file the app asks Fanar itself
    sys.exit("::warning::no Hafs recitations read from Fanar; the list was not written")
# Timings kept in the app itself (public/timings, listed in data/timings.json; Munajjam's work, as for al-Minshawi, which
# Fanar has untimed) count as timed too: they carry each ayah's bounds as well as its words and sentences.
try:
    local = json.load(open(os.path.join(os.path.dirname(out), "timings.json"), encoding="utf8"))
    for r in rows:
        mine = [n for n in local.get(r["id"], []) if os.path.exists(os.path.join(os.path.dirname(out), "..", "timings", r["id"], f"{n:03d}.json"))]
        r["timed"] = sorted(set(r["timed"]) | (set(mine) & set(r["surahs"])))
except FileNotFoundError:
    pass
rows.sort(key=lambda r: (-len(r["timed"]), r["reciter"]))
json.dump(rows, open(out, "w", encoding="utf8"), ensure_ascii=False, separators=(",", ":"))
print("recitations:", len(rows), "fully timed:", sum(len(r["timed"]) == len(r["surahs"]) for r in rows),
      "partly timed:", sum(0 < len(r["timed"]) < len(r["surahs"]) for r in rows), "untimed:", sum(not r["timed"] for r in rows))
