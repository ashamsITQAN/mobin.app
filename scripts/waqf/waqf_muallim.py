"""The stops inside ayat of al-Husary in the Mu'allim mushaf, for the waqf guide (Ahmad, 9 Dec 2026: the guide takes this one
reciter in place of al-Minshawi and Mustafa Ismail), from the waqf database built from Rased's timings alone (Ahmad, 11 Dec 2026:
«انس القديم، ابن على التزمين الذي نتج من راصد فقط»; https://github.com/ashamsITQAN/waqf-ibtida, data/waqf-ibtida.json, reciter
"husary_muallim"). Rased keeps every word each time it is read and cuts the sentences at real silence, so the words he read again
after a stop are there, which Ahmad's earlier alignment dropped (the reason the guide was hidden on 9 Dec 2026).

Sets him in public/data/waqf.json as the reciter "muallim": a bit on each word he stopped after inside an ayah, and the word he went
back to. The word keys are Rased's, which takes its words from this app's data/search.json, so they are the page's own.
The other reciters and the printed marks are kept as they are. Only the places are written, no timings.

Usage: python -I scripts/waqf/waqf_muallim.py <waqf-ibtida.json> public/data/waqf.json"""
import json, sys
SRC, OUT = sys.argv[1:3]
db = json.load(open(SRC, encoding='utf8'))
assert 'Rased' in db.get('source', ''), 'not the database built from Rased: ' + SRC
assert not db['missing'].get('husary_muallim'), 'surahs missing for al-Husary in the Mu\'allim: ' + str(db['missing'].get('husary_muallim'))
j = json.load(open(OUT, encoding='utf8'))
R = [r for r in j['reciters'] if r['id'] != 'muallim']; RI = len(R)
R.append({'id': 'muallim', 'name': 'محمود خليل الحصري', 'mushaf': 'المصحف المعلّم'})
# the others as they are, with any old bit or going back of this reciter taken out
S = {}
for k, v in j['s'].items():
    bits = v[0] & ~(1 << RI); back = {x: y for x, y in (v[1] if len(v) > 1 else {}).items() if x != str(RI)}
    if bits: S[k] = [bits, back] if back else [bits]
stops = backs = 0
for x in db['waqf']:
    if 'husary_muallim' not in x['by']: continue
    v = S.setdefault(x['key'], [0]); v[0] |= 1 << RI; stops += 1
    to = x['resume'].get('husary_muallim')
    if to:
        if len(v) == 1: v.append({})
        v[1][str(RI)] = to; backs += 1
j['reciters'] = R
j['s'] = {k: v for k, v in sorted(S.items(), key=lambda kv: [int(t) for t in kv[0].split(':')])}
import os
ver = json.load(open(os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(SRC))), 'version.json'), encoding='utf8'))['version']
j['about'] = ("مواضع الوقف داخل الآيات: عند الحصري في المصحف المعلّم من تزمين «راصد» له (قاعدة مواضع الوقف والابتداء، الإصدار " + ver +
              ")، وعند خمسة من القراء في المصحف المرتّل من تزمين الكلمات في Qur'anic Universal Audio (QUD Technologies)، الإصدار v5.1.0، "
              "برخصة QUA Dataset License 1.0. المواضع وحدها بلا أوقات.")
json.dump(j, open(OUT, 'w', encoding='utf8'), ensure_ascii=False, separators=(',', ':'))
print(stops, "stops of the Mu'allim,", backs, 'with a going back')
