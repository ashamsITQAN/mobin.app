#!/usr/bin/env python3
"""Gives a build waiting in TestFlight to the testers (Ahmad, 30 Dec 2026: «ارفع النسخ واجعلها للاختبار مباشرة»): waits
until Apple has processed it, carries over the export compliance answer the owner gave for the build before it, writes
what is new, and sends it to the outside testers' group, through Apple's beta review. Never the App Store itself.

testflight.py <look|send> <build number> <group> [what is new, in Arabic]     («look» only reads)
Needs ASC_KEY_ID, ASC_ISSUER_ID and ASC_KEY_P8, and the packages pyjwt[crypto] and requests."""
import json, os, sys, time

import jwt, requests

APP = '6851667647'


def call(method, path, data=None, ok=()):
    now = int(time.time())
    token = jwt.encode({'iss': os.environ['ASC_ISSUER_ID'], 'iat': now, 'exp': now + 600, 'aud': 'appstoreconnect-v1'},
                       os.environ['ASC_KEY_P8'], algorithm='ES256', headers={'kid': os.environ['ASC_KEY_ID']})
    r = requests.request(method, 'https://api.appstoreconnect.apple.com/v1/' + path, json=None if data is None else {'data': data},
                         headers={'Authorization': f'Bearer {token}'}, timeout=60)
    if r.status_code in ok: return None
    if r.status_code >= 300: sys.exit(f'::error::{method} {path}: {r.status_code} {" ".join(r.text.split())[:900]}')
    return r.json().get('data') if r.content else None


def declaration(build):
    return call('GET', f'builds/{build}/appEncryptionDeclaration', ok=(404,))


def say(b):
    a, d = b['attributes'], declaration(b['id'])
    beta = call('GET', f"builds/{b['id']}/buildBetaDetail")
    print('::notice::build', a['version'], a['processingState'], 'encryption', a['usesNonExemptEncryption'],
          'declaration', d and [d['id'], d['attributes'].get('appEncryptionDeclarationState')], 'testers', beta and beta['attributes'].get('externalBuildState'))
    return a, d


def main(how, number, group, notes=''):
    find = lambda n: next(iter(call('GET', f'builds?filter[app]={APP}&filter[version]={n}&limit=1')), None)
    if how == 'look':
        for b in call('GET', f'builds?filter[app]={APP}&sort=-uploadedDate&limit=5'): say(b)
        print('::notice::groups', json.dumps([(g['attributes']['name'], g['attributes']['isInternalGroup']) for g in call('GET', f'betaGroups?filter[app]={APP}')], ensure_ascii=False))
        return
    for _ in range(80):
        b = find(number)
        if b and b['attributes']['processingState'] != 'PROCESSING': break
        time.sleep(45)
    if not b or b['attributes']['processingState'] != 'VALID': sys.exit(f"::error::build {number} is not ready: {b and b['attributes']['processingState']}")
    a, own = say(b)
    if a['usesNonExemptEncryption'] is None:
        # the same app, the same answer: the owner's own for the newest build that has one; with none, it is his to give
        last = next((x for x in call('GET', f'builds?filter[app]={APP}&sort=-uploadedDate&limit=20') if x['attributes']['usesNonExemptEncryption'] is not None), None)
        if not last: sys.exit('::error::no earlier build has the export compliance answer: it is to be given in App Store Connect')
        used, given = last['attributes']['usesNonExemptEncryption'], declaration(last['id'])
        if used and not given: sys.exit('::error::the earlier answer has no declaration to carry over: it is to be given in App Store Connect')
        if used: call('PATCH', f"builds/{b['id']}/relationships/appEncryptionDeclaration", {'type': 'appEncryptionDeclarations', 'id': given['id']})
        else: call('PATCH', f"builds/{b['id']}", {'type': 'builds', 'id': b['id'], 'attributes': {'usesNonExemptEncryption': False}})
        print('::notice::export compliance carried over from build', last['attributes']['version'])
    if notes:
        locs = call('GET', f"builds/{b['id']}/betaBuildLocalizations")
        for l in locs: call('PATCH', f"betaBuildLocalizations/{l['id']}", {'type': 'betaBuildLocalizations', 'id': l['id'], 'attributes': {'whatsNew': notes}})
        if not locs:
            call('POST', 'betaBuildLocalizations', {'type': 'betaBuildLocalizations', 'attributes': {'locale': 'ar-SA', 'whatsNew': notes},
                                                    'relationships': {'build': {'data': {'type': 'builds', 'id': b['id']}}}})
    g = next((g for g in call('GET', f'betaGroups?filter[app]={APP}') if g['attributes']['name'] == group), None)
    if not g: sys.exit(f'::error::no testers group named {group}')
    call('POST', f"betaGroups/{g['id']}/relationships/builds", [{'type': 'builds', 'id': b['id']}])
    state = call('GET', f"builds/{b['id']}/buildBetaDetail")['attributes']['externalBuildState']
    if state == 'READY_FOR_BETA_SUBMISSION':
        call('POST', 'betaAppReviewSubmissions', {'type': 'betaAppReviewSubmissions', 'relationships': {'build': {'data': {'type': 'builds', 'id': b['id']}}}})
    say(find(number))


main(*sys.argv[1:])
