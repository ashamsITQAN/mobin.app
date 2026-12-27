#!/usr/bin/env python3
"""The App Store page's draft: the texts of page.json and the pictures of iphone/ and ipad/ written into the version of
App Store Connect that is still being prepared. Sends nothing for review and publishes nothing; leaves alone the price,
the countries, the age rating and the privacy answers. Run by the job `store-page` of mobile-ios.yml.
Needs ASC_KEY_ID, ASC_ISSUER_ID and ASC_KEY_P8, and the packages pyjwt[crypto] and requests."""
import hashlib, json, os, sys, time
from pathlib import Path

import jwt, requests

APP, HERE = '6851667647', Path(__file__).parent
P = json.loads((HERE / 'page.json').read_text(encoding='utf-8'))
PICTURES = {'APP_IPHONE_61': 'iphone', 'APP_IPAD_PRO_3GEN_129': 'ipad'}


def call(method, path, kind=None, id=None, attributes=None, relationships=None):
    now = int(time.time())
    token = jwt.encode({'iss': os.environ['ASC_ISSUER_ID'], 'iat': now, 'exp': now + 600, 'aud': 'appstoreconnect-v1'},
                       os.environ['ASC_KEY_P8'], algorithm='ES256', headers={'kid': os.environ['ASC_KEY_ID']})
    body = None
    if kind:
        data = {'type': kind}
        if id: data['id'] = id
        if attributes: data['attributes'] = attributes
        if relationships: data['relationships'] = {k: {'data': {'type': t, 'id': i}} for k, (t, i) in relationships.items()}
        body = {'data': data}
    r = requests.request(method, 'https://api.appstoreconnect.apple.com/v1/' + path, json=body, headers={'Authorization': f'Bearer {token}'}, timeout=60)
    if r.status_code >= 300:
        sys.exit(f'{method} {path}: {r.status_code} {r.text[:1500]}')
    return r.json()['data'] if r.content else None


version = next((v for v in call('GET', f'apps/{APP}/appStoreVersions?filter[platform]=IOS&limit=10')
                if v['attributes']['appStoreState'] in ('PREPARE_FOR_SUBMISSION', 'DEVELOPER_REJECTED', 'REJECTED', 'METADATA_REJECTED')), None)
if not version: sys.exit('no version being prepared')
vid = version['id']
print('version', version['attributes']['versionString'], version['attributes']['appStoreState'])
# (after the review the owner publishes it himself)
call('PATCH', f'appStoreVersions/{vid}', 'appStoreVersions', vid, {'copyright': P['copyright'], 'releaseType': 'MANUAL'})

texts = {'description': '\n'.join(P['description']), 'keywords': P['keywords'], 'supportUrl': P['supportUrl'], 'marketingUrl': P['marketingUrl']}
locs = call('GET', f'appStoreVersions/{vid}/appStoreVersionLocalizations')
print('languages', [l['attributes']['locale'] for l in locs])
loc = next(l for l in locs if l['attributes']['locale'] == P['locale'])
call('PATCH', f"appStoreVersionLocalizations/{loc['id']}", 'appStoreVersionLocalizations', loc['id'], texts)
print('texts written')

info = next(i for i in call('GET', f'apps/{APP}/appInfos') if i['attributes'].get('state', i['attributes'].get('appStoreState')) not in ('READY_FOR_DISTRIBUTION', 'READY_FOR_SALE'))
first, second = P['categories']
call('PATCH', f"appInfos/{info['id']}", 'appInfos', info['id'], None, {'primaryCategory': ('appCategories', first), 'secondaryCategory': ('appCategories', second)})
il = next(l for l in call('GET', f"appInfos/{info['id']}/appInfoLocalizations") if l['attributes']['locale'] == P['locale'])
call('PATCH', f"appInfoLocalizations/{il['id']}", 'appInfoLocalizations', il['id'], {'subtitle': P['subtitle'], 'privacyPolicyUrl': P['privacyPolicyUrl']})
print('subtitle, privacy page and categories written; name:', il['attributes']['name'])

sets = {s['attributes']['screenshotDisplayType']: s for s in call('GET', f"appStoreVersionLocalizations/{loc['id']}/appScreenshotSets")}
for size, folder in PICTURES.items():
    files = sorted((HERE / folder).glob('*.jpg'), key=lambda f: int(f.stem))
    sums = [hashlib.md5(f.read_bytes()).hexdigest() for f in files]
    shots_of = sets.get(size) or call('POST', 'appScreenshotSets', 'appScreenshotSets', None, {'screenshotDisplayType': size},
                                      {'appStoreVersionLocalization': ('appStoreVersionLocalizations', loc['id'])})
    there = call('GET', f"appScreenshotSets/{shots_of['id']}/appScreenshots")
    if [s['attributes'].get('sourceFileChecksum') for s in there] == sums:
        print(size, 'already there'); continue
    for s in there: call('DELETE', f"appScreenshots/{s['id']}")
    made = []
    for f, md5 in zip(files, sums):
        raw = f.read_bytes()
        s = call('POST', 'appScreenshots', 'appScreenshots', None, {'fileName': f'{folder}-{f.name}', 'fileSize': len(raw)}, {'appScreenshotSet': ('appScreenshotSets', shots_of['id'])})
        for op in s['attributes']['uploadOperations']:
            requests.request(op['method'], op['url'], data=raw[op['offset']:op['offset'] + op['length']],
                             headers={h['name']: h['value'] for h in op['requestHeaders']}, timeout=120).raise_for_status()
        call('PATCH', f"appScreenshots/{s['id']}", 'appScreenshots', s['id'], {'uploaded': True, 'sourceFileChecksum': md5})
        made.append(s['id'])
    states = {}
    for _ in range(30):
        states = {i: call('GET', f'appScreenshots/{i}')['attributes']['assetDeliveryState'] for i in made}
        if all(x['state'] in ('COMPLETE', 'FAILED') for x in states.values()): break
        time.sleep(5)
    print(size, [x['state'] for x in states.values()])
    if any(x['state'] != 'COMPLETE' for x in states.values()): sys.exit(json.dumps(states))

# (the review's details may not be there yet)
notes = {'notes': '\n'.join(P['reviewNotes']), 'demoAccountRequired': False}
detail = call('GET', f'appStoreVersions/{vid}/appStoreReviewDetail')
if detail: call('PATCH', f"appStoreReviewDetails/{detail['id']}", 'appStoreReviewDetails', detail['id'], notes)
else: call('POST', 'appStoreReviewDetails', 'appStoreReviewDetails', None, notes, {'appStoreVersion': ('appStoreVersions', vid)})
print('review notes written')
