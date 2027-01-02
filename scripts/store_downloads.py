#!/usr/bin/env python3
"""How many times Mobin was downloaded from each store, for the statistics page (public/data/downloads.json). The stores
count it themselves: nothing is asked of a reader's device.

store_downloads.py <public dir>
  App Store   Apple's daily sales report (first downloads and downloads again, by iPhone/iPad; updates are not counted).
              ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_P8 and ASC_VENDOR_NUMBER.
  Google Play the monthly install files in the developer's bucket (3 to 7 days late, by Google's own word).
              PLAY_REPORTS_BUCKET (pubsite_prod_...) and PLAY_TOKEN (scope devstorage.read_only).
A store whose settings are missing, or that does not answer, keeps the numbers published before. The days already
published are read from the live site, so only the last ones are asked for again."""
import csv, datetime as dt, gzip, io, json, os, sys, time, urllib.error, urllib.parse, urllib.request

APP, PACKAGE = "6851667647", "mobin.app"
FIRST = dt.date(2026, 12, 28)   # released in the App Store
LIVE = "https://mobin.app/data/downloads.json"
AGAIN = 5                       # days asked for again: Apple may still be adding to them


def get(url, headers=None):
    with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "curl/8", **(headers or {})}), timeout=60) as r:
        return r.read()


def apple_rows(text):
    """One day's report -> {n: first downloads, re: downloads again, dev: {device: both}}"""
    out = {"n": 0, "re": 0, "dev": {}}
    for r in csv.DictReader(io.StringIO(text), delimiter="\t"):
        kind = r["Product Type Identifier"].strip()
        if r["Apple Identifier"].strip() != APP or kind[:1] not in ("1", "3"): continue   # (7: an update)
        units = int(float(r["Units"]))
        out["n" if kind[0] == "1" else "re"] += units
        dev = r["Device"].strip() or "?"
        out["dev"][dev] = out["dev"].get(dev, 0) + units
    return out


def apple(days):
    import jwt
    now = int(time.time())
    token = jwt.encode({"iss": os.environ["ASC_ISSUER_ID"], "iat": now, "exp": now + 900, "aud": "appstoreconnect-v1"},
                       os.environ["ASC_KEY_P8"], algorithm="ES256", headers={"kid": os.environ["ASC_KEY_ID"]})
    today = dt.datetime.now(dt.timezone.utc).date()
    d = max(FIRST, today - dt.timedelta(days=364))   # (Apple keeps the daily reports a year)
    while d < today:
        key, age = d.isoformat(), (today - d).days
        d += dt.timedelta(days=1)
        if key in days and age > AGAIN: continue
        q = {"filter[frequency]": "DAILY", "filter[reportType]": "SALES", "filter[reportSubType]": "SUMMARY", "filter[version]": "1_0",
             "filter[reportDate]": key, "filter[vendorNumber]": os.environ["ASC_VENDOR_NUMBER"].strip()}
        try:
            days[key] = apple_rows(gzip.decompress(get("https://api.appstoreconnect.apple.com/v1/salesReports?" + urllib.parse.urlencode(q),
                                                       {"Authorization": "Bearer " + token, "Accept": "application/a-gzip"})).decode())
        except urllib.error.HTTPError as e:
            if e.code != 404: raise
            if age > 3: days[key] = {"n": 0, "re": 0, "dev": {}}   # (404: no download that day, or the report is not out yet)
    return days


def play_rows(raw, dim=None):
    """An install file -> [(day, the dimension's value, users who installed that day, devices that have it now)]"""
    text = raw.decode("utf-16" if raw[:2] in (b"\xff\xfe", b"\xfe\xff") else "utf-8-sig")
    # (Google writes the same column «Package Name» in one file and «Package name» in another: the names are read in small letters)
    rows = [{(k or "").strip().lower(): v for k, v in r.items()} for r in csv.DictReader(io.StringIO(text))]
    if rows and not {"date", "package name", "daily user installs", "current device installs"} <= rows[0].keys(): raise ValueError("columns: " + ", ".join(rows[0]))
    return [(r["date"], r.get(dim.lower(), "") if dim else "", int(r["daily user installs"] or 0), int(r["current device installs"] or 0))
            for r in rows if r["package name"] == PACKAGE]


def play(had):
    base = f"https://storage.googleapis.com/storage/v1/b/{urllib.parse.quote(os.environ['PLAY_REPORTS_BUCKET'].strip())}/o"
    auth = {"Authorization": "Bearer " + os.environ["PLAY_TOKEN"]}
    items = json.loads(get(f"{base}?prefix=stats/installs/installs_{PACKAGE}_&maxResults=1000", auth)).get("items", [])
    names = sorted(i["name"] for i in items)
    read = lambda n: get(f"{base}/{urllib.parse.quote(n, safe='')}?alt=media", auth)
    days = dict(had.get("days") or {})
    for n in names:
        if n.endswith("_overview.csv"):
            for d, _, new, _ in play_rows(read(n)): days[d] = new
    os_now, last = {}, [n for n in names if n.endswith("_os_version.csv")][-1:]
    for n in last:
        rows = play_rows(read(n), "Android OS Version")
        end = max((r[0] for r in rows), default="")
        os_now = {v or "?": now for d, v, _, now in rows if d == end and now > 0}
    return {"days": days, "os": os_now or had.get("os") or {}}


def main(public):
    try: out = json.loads(get(LIVE))
    except Exception as e:
        # (a 404: nothing published yet; otherwise the stores are asked for all the days again)
        if not (isinstance(e, urllib.error.HTTPError) and e.code == 404): print("::warning::the published downloads were not read:", e)
        out = {}
    for name, needs, read in (("apple", "ASC_VENDOR_NUMBER", lambda: {"days": apple(dict((out.get("apple") or {}).get("days") or {}))}),
                              ("play", "PLAY_TOKEN", lambda: play(out.get("play") or {}))):
        if not os.environ.get(needs, "").strip(): print(name, "is not set up:", needs); continue
        try: out[name] = read(); print(name, len(out[name]["days"]), "days")
        except Exception as e: print(f"::warning::{name}: downloads not read ({type(e).__name__} {e}); the numbers before stay")
    with open(public + "/data/downloads.json", "w", encoding="utf-8") as f: json.dump(out, f, ensure_ascii=False, separators=(",", ":"))


if __name__ == "__main__": main(sys.argv[1])
