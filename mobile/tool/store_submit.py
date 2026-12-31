#!/usr/bin/env python3
"""Sends a build that is already in TestFlight to App Store review, as a version of its own that the owner releases by
hand after Apple's approval, or, with «auto», that goes out by itself once Apple approves (first on his word of 31 Dec
2026: «قدمهما للمراجعة والنشر مباشرة»). Only on Ahmad's word, each time (first: 30 Dec 2026, «قدّمها الآن»). A
version in review stops it, unless «replace» is given: then that one is taken out of review first and this one takes its
place (his word too: 30 Dec 2026, «قدم النسخة الجديدة للمراجعة بدلا من النسخة الحالية»).

store_submit.py <version> <build number> <what is new, in Arabic> [replace|''] [auto]
Needs ASC_KEY_ID, ASC_ISSUER_ID and ASC_KEY_P8, and the packages pyjwt[crypto] and requests."""
import os, sys, time

import jwt, requests

APP = '6851667647'
OPEN = ('PREPARE_FOR_SUBMISSION', 'DEVELOPER_REJECTED', 'REJECTED', 'METADATA_REJECTED', 'INVALID_BINARY')  # still ours to write
DONE = ('READY_FOR_DISTRIBUTION', 'REPLACED_WITH_NEW_VERSION')  # out in the store, now or before


def call(method, path, data=None):
    now = int(time.time())
    token = jwt.encode({'iss': os.environ['ASC_ISSUER_ID'], 'iat': now, 'exp': now + 600, 'aud': 'appstoreconnect-v1'},
                       os.environ['ASC_KEY_P8'], algorithm='ES256', headers={'kid': os.environ['ASC_KEY_ID']})
    r = requests.request(method, 'https://api.appstoreconnect.apple.com/v1/' + path, json=None if data is None else {'data': data},
                         headers={'Authorization': f'Bearer {token}'}, timeout=60)
    if r.status_code >= 300: sys.exit(f'::error::{method} {path}: {r.status_code} {" ".join(r.text.split())[:1500]}')
    return r.json().get('data') if r.content else None


def to(kind, id): return {'data': {'type': kind, 'id': id}}


def main(name, number, notes, how='', release=''):
    kind = 'AFTER_APPROVAL' if release == 'auto' else 'MANUAL'
    if not notes.strip(): sys.exit('::error::what is new is empty')
    b = next(iter(call('GET', f'builds?filter[app]={APP}&filter[version]={number}&limit=1')), None)
    if not b or b['attributes']['processingState'] != 'VALID': sys.exit(f'::error::build {number} is not ready')
    if b['attributes']['usesNonExemptEncryption'] is None: sys.exit(f'::error::build {number} has no export compliance answer')
    of = call('GET', f"builds/{b['id']}/preReleaseVersion")['attributes']['version']
    if of != name: sys.exit(f'::error::build {number} is of version {of}, not {name}')
    versions = call('GET', f'apps/{APP}/appStoreVersions?filter[platform]=IOS&limit=20')
    state = lambda v: v['attributes'].get('appVersionState') or v['attributes'].get('appStoreState')
    print('::notice::versions', [(v['attributes']['versionString'], state(v)) for v in versions[:5]])
    busy = [v for v in versions if state(v) not in OPEN + DONE]
    if how == 'replace' and busy and all(state(v) in ('WAITING_FOR_REVIEW', 'IN_REVIEW') for v in busy):
        for s in call('GET', f'reviewSubmissions?filter[app]={APP}&filter[platform]=IOS&filter[state]=WAITING_FOR_REVIEW,IN_REVIEW'):
            call('PATCH', f"reviewSubmissions/{s['id']}", {'type': 'reviewSubmissions', 'id': s['id'], 'attributes': {'canceled': True}})
        for _ in range(40):  # (Apple takes a little while over it)
            time.sleep(10)
            versions = call('GET', f'apps/{APP}/appStoreVersions?filter[platform]=IOS&limit=20')
            busy = [v for v in versions if state(v) not in OPEN + DONE]
            if not busy: break
        print('::notice::after taking it out of review', [(v['attributes']['versionString'], state(v)) for v in versions[:3]])
    if busy: sys.exit(f"::error::{busy[0]['attributes']['versionString']} is {state(busy[0])}: nothing was changed")
    v = next((v for v in versions if state(v) in OPEN), None)
    if v and v['attributes']['versionString'] != name:
        v = call('PATCH', f"appStoreVersions/{v['id']}", {'type': 'appStoreVersions', 'id': v['id'], 'attributes': {'versionString': name}})
    if not v:
        v = call('POST', 'appStoreVersions', {'type': 'appStoreVersions', 'attributes': {'platform': 'IOS', 'versionString': name, 'releaseType': kind},
                                              'relationships': {'app': to('apps', APP)}})
    call('PATCH', f"appStoreVersions/{v['id']}", {'type': 'appStoreVersions', 'id': v['id'], 'attributes': {'releaseType': kind}})
    for l in call('GET', f"appStoreVersions/{v['id']}/appStoreVersionLocalizations"):
        call('PATCH', f"appStoreVersionLocalizations/{l['id']}", {'type': 'appStoreVersionLocalizations', 'id': l['id'], 'attributes': {'whatsNew': notes}})
        print('::notice::what is new written in', l['attributes']['locale'])
    call('PATCH', f"appStoreVersions/{v['id']}/relationships/build", {'type': 'builds', 'id': b['id']})
    s = next(iter(call('GET', f'reviewSubmissions?filter[app]={APP}&filter[platform]=IOS&filter[state]=READY_FOR_REVIEW')), None)
    if not s:
        s = call('POST', 'reviewSubmissions', {'type': 'reviewSubmissions', 'attributes': {'platform': 'IOS'}, 'relationships': {'app': to('apps', APP)}})
    if not call('GET', f"reviewSubmissions/{s['id']}/items"):
        call('POST', 'reviewSubmissionItems', {'type': 'reviewSubmissionItems', 'relationships': {
            'reviewSubmission': to('reviewSubmissions', s['id']), 'appStoreVersion': to('appStoreVersions', v['id'])}})
    call('PATCH', f"reviewSubmissions/{s['id']}", {'type': 'reviewSubmissions', 'id': s['id'], 'attributes': {'submitted': True}})
    time.sleep(10)
    v = call('GET', f"appStoreVersions/{v['id']}")
    print('::notice::', v['attributes']['versionString'], f'({number})', state(v), v['attributes']['releaseType'])


main(*sys.argv[1:])
