#!/usr/bin/env python3
"""Puts the signed .aab on a testing track of Google Play (the Android Publisher API, version 3). No key is kept anywhere:
the job gets a short-lived token from Google for this repository alone (PLAY_TOKEN).

play_upload.py <file.aab> <version name> <draft|completed> [track] [what is new, in Arabic]

"draft" only puts the file and its release in Play Console: the developer opens it there and sends it. "completed" sends
it to the track's testers, after Google's review. Never the production track."""
import json, os, sys, urllib.error, urllib.request

PACKAGE = "mobin.app"
API = os.environ.get("PLAY_API", "https://androidpublisher.googleapis.com")
APP = f"/androidpublisher/v3/applications/{PACKAGE}/edits"


def call(method, path, body=None, kind="application/json", size=None):
    data = body if size is not None or body is None else json.dumps(body).encode()
    req = urllib.request.Request(API + path, data=data if data is not None else (b"" if method == "POST" else None), method=method)
    req.add_header("Authorization", "Bearer " + os.environ["PLAY_TOKEN"])
    req.add_header("Content-Type", kind)
    if size is not None:
        req.add_header("Content-Length", str(size))
    with urllib.request.urlopen(req, timeout=900) as r:
        text = r.read()
    return json.loads(text) if text else {}


def main(aab, name, status, track="alpha", notes=""):
    if status not in ("draft", "completed") or track not in ("internal", "alpha", "beta"):
        raise SystemExit(f"not allowed here: {status} on {track}")
    edit = call("POST", APP, {})["id"]
    with open(aab, "rb") as f:
        code = call("POST", f"/upload{APP}/{edit}/bundles?uploadType=media", f, "application/octet-stream", os.path.getsize(aab))["versionCode"]
    print("uploaded: version code", code)
    release = {"name": f"{code} ({name})", "versionCodes": [str(code)], "status": status}
    if notes:
        release["releaseNotes"] = [{"language": "ar", "text": notes[:500]}]
    call("PUT", f"{APP}/{edit}/tracks/{track}", {"track": track, "releases": [release]})
    end = f"{APP}/{edit}:commit?changesInReviewBehavior=ERROR_IF_IN_REVIEW"  # (a review under way is never cancelled)
    try:
        # a draft: nothing is sent for review from here
        call("POST", end + ("&changesNotSentForReview=true" if status == "draft" else ""))
    except urllib.error.HTTPError as e:
        why = e.read().decode(errors="replace")
        # (Google refuses that word for an app that has nothing held back; a draft is not reviewed anyway)
        if status != "draft" or "changesNotSentForReview" not in why:
            print(why)
            raise
        call("POST", end)
    print(f"{name} ({code}) is on «{track}» as {status}")


if __name__ == "__main__":
    try:
        main(*sys.argv[1:])
    except urllib.error.HTTPError as e:
        try:
            print(e.read().decode(errors="replace"))
        except Exception:
            pass
        raise SystemExit(f"::error::Google Play answered {e.code} to {e.url.split('?')[0]}")
