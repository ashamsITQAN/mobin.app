"""The stops inside ayat of al-Husary in the Mu'allim mushaf, for the waqf guide (Ahmad, 9 Dec 2026: the guide takes this one
reciter in place of al-Minshawi and Mustafa Ismail), from the waqf database built from Rased's timings alone (Ahmad, 11 Dec 2026:
«انس القديم، ابن على التزمين الذي نتج من راصد فقط»; https://github.com/ashamsITQAN/waqf-ibtida, data/waqf-ibtida.json, reciter
"husary_muallim"). Rased keeps every word each time it is read and cuts the sentences at real silence, so the words he read again
after a stop are there, which Ahmad's earlier alignment dropped (the reason the guide was hidden on 9 Dec 2026).

Writes public/data/waqf.json with him alone, as the reciter "muallim": a bit on each word he stopped after inside an ayah, and the word
he went back to. The word keys are Rased's, which takes its words from this app's data/search.json, so they are the page's own.
Nothing else is in the file (Ahmad, 11 Dec 2026: the murattal reciters and the printed marks taken out). Only the places, no timings.

Usage: python -I scripts/waqf/waqf_muallim.py <waqf-ibtida.json> public/data/waqf.json"""
import json, sys
SRC, OUT = sys.argv[1:3]
db = json.load(open(SRC, encoding='utf8'))
assert 'Rased' in db.get('source', ''), 'not the database built from Rased: ' + SRC
assert not db['missing'].get('husary_muallim'), 'surahs missing for al-Husary in the Mu\'allim: ' + str(db['missing'].get('husary_muallim'))
import os
ver = json.load(open(os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(SRC))), 'version.json'), encoding='utf8'))['version']
S, stops, backs = {}, 0, 0
for x in db['waqf']:
    if 'husary_muallim' not in x['by']: continue
    to = x['resume'].get('husary_muallim'); stops += 1; backs += bool(to)
    S[x['key']] = [1, {'0': to}] if to else [1]
out = {'about': "مواضع الوقف داخل الآيات عند الشيخ محمود خليل الحصري في المصحف المعلّم، من تزمين «راصد» له (قاعدة مواضع الوقف والابتداء، الإصدار " + ver + "). المواضع وحدها بلا أوقات.",
       'reciters': [{'id': 'muallim', 'name': 'محمود خليل الحصري', 'mushaf': 'المصحف المعلّم'}],
       's': {k: v for k, v in sorted(S.items(), key=lambda kv: [int(t) for t in kv[0].split(':')])}}
json.dump(out, open(OUT, 'w', encoding='utf8'), ensure_ascii=False, separators=(',', ':'))
print(stops, "stops of the Mu'allim,", backs, 'with a going back')
