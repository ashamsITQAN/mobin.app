"""Word and sentence timings from Fanar, for every recitation Fanar times by the word (timing_level "word").

python3 scripts/fanar_timings.py public [store] [--kept]

Reading them all takes a request per surah of each recitation, some 45 minutes at the pace Fanar allows (Ahmad, 27 Dec
2026: why does the site take so long?). So what was read is kept in "store" between builds: the daily build (and one
started by hand) reads everything again, and with --kept a build uses what is kept and reads only a recitation it lacks.
A recitation Fanar will not give at a full reading keeps its last copy.

Fanar's public API gives them with a recitation's surah (include_words, include_sentences). Each surah becomes
public/timings/<id>/NNN.json in the form scripts/timings.py writes (the app reads only that form), and the recitation is
listed in public/data/timings.json. Read every day, so a recitation Fanar times is followed word by word
in the app the next morning (Ahmad, 20 Dec 2026: al-Daghriri's new timings did not show). Where Fanar times a surah
by the word, its timing replaces the file kept in the repository (Munajjam's, listed in data/timings.json), so a new
timing uploaded to Fanar reaches the app (Ahmad, 22 Dec 2026: Mobin did not get the updates); a kept file stays only for
a surah Fanar does not time by the word. Shown as Fanar gives them: nothing is mended.
Output: {surah, ayahs: {n: [[word, start, end], ...]}, groups: [[start, end, first ayah, last ayah], ...], at: {n: [start, end]}}.
"""
import json, os, shutil, sys, time, urllib.request
from concurrent.futures import ThreadPoolExecutor

API = "https://api.cms.itqan.dev"
# The app's key, where the build has it, so that Fanar knows these requests are Mobin's
HEADERS = {"Accept-Language": "ar", "User-Agent": "iqra-build", "X-Client-Name": "mobin-build"}
if os.environ.get("ITQAN_API_KEY", "").strip():
    HEADERS["X-API-Key"] = os.environ["ITQAN_API_KEY"].strip()
args = [a for a in sys.argv[1:] if not a.startswith("--")]
pub, store, kept_only = args[0], args[1] if len(args) > 1 else "fanar-timings", "--kept" in sys.argv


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


listed_file = os.path.join(pub, "data", "timings.json")
listed = json.load(open(listed_file, encoding="utf8"))
have = {d for d in (os.listdir(store) if os.path.isdir(store) else []) if d.isdigit()}
try:
    recs = [x for x in get("/recitations/?page_size=200")["results"] if x.get("timing_level") == "word"]
except Exception as e:   # Fanar not answering: the site goes out with what is kept
    if not have:
        raise
    print("Fanar timings: the list was not read, the kept copy is used:", e)
    recs = [{"id": int(d), "reciter": {"name": ""}} for d in sorted(have, key=int)]
    kept_only = True


blank = []


def surah(rid, n, into):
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
    out = os.path.join(into, f"{n:03d}.json")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    json.dump({"surah": n, "ayahs": ayahs, "groups": groups, "at": at}, open(out, "w", encoding="utf8"), separators=(",", ":"))
    return n


fresh = 0
for x in recs:
    rid, folder = x["id"], os.path.join(store, str(x["id"]))
    if not (kept_only and str(rid) in have):
        into = folder + ".new"
        shutil.rmtree(into, ignore_errors=True)
        os.makedirs(into)
        try:   # one recitation Fanar will not give now must not cost the others theirs
            with ThreadPoolExecutor(3) as ex:
                done = sorted(n for n in ex.map(lambda n: surah(rid, n, into), range(1, 115)) if n)
        except Exception as e:
            print("Fanar timings:", rid, "not read:", e, "(its last copy stays)" if str(rid) in have else "")
            shutil.rmtree(into, ignore_errors=True)
        else:
            shutil.rmtree(folder, ignore_errors=True)
            os.rename(into, folder)
            fresh += 1
            print("Fanar timings:", rid, x["reciter"]["name"], "surahs with words:", len(done), "missing:", [n for n in range(1, 115) if n not in done],
                  "pieces with no word:", len(blank), blank[:5])
        blank.clear()
    files = sorted(os.listdir(folder)) if os.path.isdir(folder) else []
    if files:
        shutil.copytree(folder, os.path.join(pub, "timings", str(rid)), dirs_exist_ok=True)
        listed[str(rid)] = sorted(set(listed.get(str(rid), [])) | {int(f[:3]) for f in files})
json.dump(listed, open(listed_file, "w", encoding="utf8"), separators=(",", ":"))
print(f"Fanar timings: {len(recs)} recitations, {fresh} read now, the rest from the kept copy")
if os.environ.get("GITHUB_OUTPUT"):
    open(os.environ["GITHUB_OUTPUT"], "a").write(f"fresh={fresh}\n")
