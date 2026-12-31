#!/usr/bin/env python3
"""The version each store gives now, for the phone apps' notice of an update (public/app-version.json, read by the app
from 1.0.8 on). Apple says its own on every (daily) build. Google Play has no such address: its version is written in the
file by hand, only after it is really published there. If Apple does not answer, the file goes out as it is."""
import json, re, sys, urllib.request

at = sys.argv[1] + "/app-version.json"
kept = json.load(open(at, encoding="utf-8"))
try:
    with urllib.request.urlopen("https://itunes.apple.com/lookup?id=6851667647&country=sa", timeout=20) as r:
        got = json.load(r)["results"][0]["version"]
    if not re.fullmatch(r"\d+(\.\d+){1,3}", got):
        raise ValueError(got)
    print("App Store:", kept["ios"]["version"], "->", got)
    # (for hours after a release Apple's address may still give the version before it: the file's own number stands if it is newer)
    kept["ios"]["version"] = max(got, kept["ios"]["version"], key=lambda v: [int(n) for n in v.split(".")])
except Exception as e:
    print("::warning::the App Store's version was not read (%s); app-version.json stays as it is" % e)
json.dump(kept, open(at, "w", encoding="utf-8"), ensure_ascii=False)
