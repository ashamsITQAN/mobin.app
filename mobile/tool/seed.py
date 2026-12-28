#!/usr/bin/env python3
"""The first copy of what colours the words of the page, carried in the app's bundle (assets/seed/): where the guide of
stopping («مرشد») stops, the phrases that recur, the words the readers differ on, the ghareeb's words and the colours of
tajweed of every page. They are the site's own files, taken from the site as they are on the day of the build, so the
colours show from the first opening and with no connection; the app goes on bringing them up to date from the site as
before (lib/data/content.dart, SiteFiles). A file of the site "content/tajweed/003.json" is kept as
"content~tajweed~003.json": one folder, so the bundle lists one.

    tool/seed.py <projects.json> <assets/seed>
"""
import json
import pathlib
import sys
import time
import urllib.request
from concurrent.futures import ThreadPoolExecutor

SITE = "https://mobin.app/"
PAGES = 604


def paths(projects):
    out = ["data/waqf.json", "data/mutashabihat.json", "data/qiraat.json", "data/tajweed-rules.json", "data/tajweed-schemes.json"]
    per_page = ["content/tajweed/{page}.json", "content/tajweed-schemes/{page}.json"]
    # the ghareeb: every book whose words the page may colour (Projects.gharibBooks), whichever the reader chooses
    listed = projects if isinstance(projects, list) else projects.get("projects", [])
    per_page += [p["file"] for p in listed if isinstance(p, dict) and p.get("marksWords") and p.get("file")]
    for f in per_page:
        out += [f.replace("{page}", "%03d" % n) for n in range(1, PAGES + 1)]
    return out


def fetch(path):
    last = None
    for attempt in range(4):
        try:
            req = urllib.request.Request(SITE + path, headers={"User-Agent": "mobin-build"})
            with urllib.request.urlopen(req, timeout=40) as res:
                raw = res.read()
            json.loads(raw)  # (only what reads as JSON is carried, as the app keeps only that)
            return path, raw, None
        except Exception as e:  # noqa: BLE001
            last = e
            time.sleep(1 + 2 * attempt)
    return path, None, last


def main():
    projects = json.load(open(sys.argv[1], encoding="utf-8"))
    out = pathlib.Path(sys.argv[2])
    out.mkdir(parents=True, exist_ok=True)
    for old in out.glob("*.json"):
        old.unlink()
    want = paths(projects)
    failed, size = [], 0
    with ThreadPoolExecutor(12) as pool:
        for path, raw, err in pool.map(fetch, want):
            if raw is None:
                failed.append("%s: %s" % (path, err))
                continue
            (out / path.replace("/", "~")).write_bytes(raw)
            size += len(raw)
    if failed:
        sys.exit("the site did not give %d of %d files:\n  %s" % (len(failed), len(want), "\n  ".join(failed[:20])))
    print("seed: %d files of the site, %.1f MB" % (len(want), size / 1e6))


if __name__ == "__main__":
    main()
