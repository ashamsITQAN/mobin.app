"""The app's copy of the waqf database (Ahmad, 8 Dec 2026), from waqf_build.py's waqf-ibtida.json: every stop inside an ayah
with the reciters who stopped there, as a bit for each of them in the order of "reciters", and where any of them went back
to before reading on. The page shading takes from it the stops of two thirds of the reciters who have that surah, or of two
or more who went back to the same word; the ayah window's tab lists them all.
Writes public/data/waqf.json: {"about", "reciters": [{id, name, mushaf}], "missing": {index: [surahs]},
  "s": {"<stop word key>": [bits] or [bits, {"<index>": "<word read again from>"}]},
  "m": {"صلى"|"قلى"|"ج"|"م": [keys of the words the printed mark follows]}}
Usage: python scripts/waqf/waqf_app.py <waqf-ibtida.json> public/data/waqf.json"""
import json, sys
d = json.load(open(sys.argv[1], encoding='utf8'))
ids = [r['id'] for r in d['reciters']]
out = {}
for x in d['waqf']:
    bits = sum(1 << ids.index(r) for r in x['by'])
    back = {str(ids.index(r)): k for r, k in x['resume'].items()}
    out[x['key']] = [bits, back] if back else [bits]
json.dump({'about': 'مواضع الوقف داخل الآيات عند ستة من القراء في تلاواتهم المزمّنة، ومن أين أعاد كل منهم. وصف لما فعلوه، لا حكم.',
           'reciters': [{'id': r['id'], 'name': r['name'], 'mushaf': r['mushaf']} for r in d['reciters']],
           'missing': {str(ids.index(r)): v for r, v in d.get('missing', {}).items()}, 's': out,
           'm': {m: [x['key'] for x in d.get('marks', []) if x['mark'] == m] for m in ('صلى', 'قلى', 'ج', 'م')}},
          open(sys.argv[2], 'w', encoding='utf8'), ensure_ascii=False, separators=(',', ':'))
print(len(out), 'stops')
