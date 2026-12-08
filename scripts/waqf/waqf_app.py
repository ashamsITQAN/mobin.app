"""The stops the app draws (Ahmad, 8 Dec 2026): from the database of six reciters' stops (waqf_build.py -> waqf-ibtida.json),
each stop inside an ayah where at least two thirds of the reciters who have that surah stopped, or where at least two of them
stopped and went back to the same word before reading on (the stop a long sentence forces, and where to go back to). Writes public/data/waqf.json:
  {"about": ..., "reciters": [...], "s": {"<stop word key>": "<word read again from>" or ""}}
Usage: python scripts/waqf/waqf_app.py <waqf-ibtida.json> public/data/waqf.json"""
import json, sys
from collections import Counter
d = json.load(open(sys.argv[1], encoding='utf8'))
out = {}
for x in d['waqf']:
    back = Counter(x['resume'].values()).most_common(1)
    again = back[0][0] if back and back[0][1] >= 2 else ''
    if x['n'] * 3 >= x['of'] * 2 or again: out[x['key']] = again
names = [r['name'] + (' (' + r['mushaf'] + ')' if r['mushaf'] else '') for r in d['reciters']]
json.dump({'about': 'مواضع وقف داخل الآيات اتفق عليها ثلثا القراء الستة أو أكثر في تلاواتهم المزمّنة، ومواضع وقف أعاد بعدها اثنان منهم أو أكثر من كلمة واحدة. إرشاد لا حكم.',
           'reciters': names, 's': out}, open(sys.argv[2], 'w', encoding='utf8'), ensure_ascii=False, separators=(',', ':'))
print(len(out), 'stops,', sum(1 for v in out.values() if v), 'with a word to read again from')
