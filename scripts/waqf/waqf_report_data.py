"""The report's tables, from the waqf database (waqf-ibtida.json) and the per-reciter counts (summary.json).
Each file is {rows, meta}; meta carries this script so a reader can see how every number was made."""
import json, sys, os
from collections import Counter
DB, SUM, OUT = sys.argv[1], sys.argv[2], sys.argv[3]
os.makedirs(OUT, exist_ok=True)
CODE = open(__file__, encoding='utf8').read()
d = json.load(open(DB, encoding='utf8')); S = json.load(open(SUM, encoding='utf8'))
def save(name, rows, note):
    meta = [{'label': 'waqf_report_data.py', 'value': CODE, 'type': 'code', 'lang': 'python'},
            {'label': 'المصدر', 'value': 'تزمين ستة مصاحف (مجموعات النَّفَس) ← waqf-ibtida.json'}, {'label': 'ملاحظة', 'value': note}]
    json.dump({'rows': rows, 'meta': meta}, open(f'{OUT}/{name}.json', 'w', encoding='utf8'), ensure_ascii=False)

# 1. each reciter: stops inside ayat, per 1000 words read, on a printed mark, restarts
rows = []
for r in d['reciters']:
    st = S['stat'][r['id']]
    rows.append({'id': r['id'], 'القارئ': r['name'] + (' – ' + r['mushaf'] if r['mushaf'] else ''), 'الأسلوب': r['style'],
                 'السور': st['surahs'], 'الكلمات': st['words'], 'وقف_داخل_الآيات': st['mid'],
                 'لكل_ألف_كلمة': round(st['mid'] / st['words'] * 1000, 1), 'كلمات_بين_وقفتين': round(st['words'] / st['groups'], 1),
                 'على_علامة_مطبوعة_٪': round(100 * st['onmark'] / st['mid']), 'إعادة': st['restart'],
                 'في_الآيات_الطويلة': st['long'], 'مشكوك': st['suspect']})
rows.sort(key=lambda x: -x['لكل_ألف_كلمة'])
save('reciters', rows, 'الوقف على رؤوس الآيات غير محسوب هنا؛ «لكل ألف كلمة» يقارن القراء وإن اختلف عدد السور في تزمينهم. الآيات الطويلة: ٣٠ كلمة فأكثر.')

# 2. how many reciters stopped at each place
c = Counter(x['n'] for x in d['waqf'])
save('agreement', [{'عدد_القراء': n, 'المواضع': c[n]} for n in range(6, 0, -1)],
     'كل موضع وقف داخل آية، بعدد القراء الذين وقفوا عنده.')

# 3. the printed marks: how often all, some or none stopped there
NAMES = {'ج': 'ج (جائز)', 'قلى': 'قلى', 'صلى': 'صلى', 'م': 'م', 'لا': 'لا', '∴': 'المعانقة ∴', 'س': 'س (سكتة)'}
at = {x['key']: x for x in d['waqf']}
total = Counter(S['all_marks'])
allc, some = Counter(), Counter()
for x in d['waqf']:
    if x['mark']: (allc if x['n'] == x['of'] else some)[x['mark']] += 1
mr = [{'العلامة': NAMES[m], 'في_المصحف': total[m], 'وقف_الجميع': allc[m], 'وقف_بعضهم': some[m],
       'لم_يقف_أحد': total[m] - allc[m] - some[m]} for m in ['ج', 'قلى', 'صلى', 'م', 'لا', '∴', 'س']]
nm = Counter(x['n'] == x['of'] for x in d['waqf'] if not x['mark'])
mr.append({'العلامة': 'بلا علامة', 'في_المصحف': None, 'وقف_الجميع': nm[True], 'وقف_بعضهم': nm[False], 'لم_يقف_أحد': None})
save('marks', mr, 'العلامة المطبوعة بعد الكلمة في نص التزمين (الرسم العثماني).')

# 4. one long ayah, al-Baqarah 282, word by word: who stopped where
ws = json.load(open(os.path.join(os.path.dirname(SUM), 'words.json'), encoding='utf8'))['2']
ay = [w for w in ws if w[0] == 282]
ids = [r['id'] for r in d['reciters']]
rows = []
for a, w, t in ay:
    x = at.get(f'2:282:{w}')
    if x: rows.append({'الكلمة': w, 'النص': t, 'العلامة': x['mark'] or '', 'عددهم': x['n'], **{i: (1 if i in x['by'] else 0) for i in ids}})
save('ayah282', rows, 'المواضع التي وقف عندها قارئ واحد على الأقل في آية الدَّين (البقرة ٢٨٢، ١٢٨ كلمة).')

# 5. where the source data needs fixing
iss = [{'النوع': 'سور مجموعاتها مدموجة', 'القارئ': 'الحصري – المصحف المعلّم', 'المواضع': 'الأعراف، الأنفال، الشعراء', 'العدد': 3},
       {'النوع': 'سور ليست في التزمين', 'القارئ': 'الحصري – المصحف المعلّم', 'المواضع': 'المطففين، الانشقاق', 'العدد': 2},
       {'النوع': 'كلمة أُلحقت بما قبل الوقفة', 'القارئ': 'الستة', 'المواضع': 'مثل «لَا» في يس ٤٠، و«وَءَاتُوا۟» في النساء ٤', 'العدد': len(d['suspect'])}]
save('issues', iss, 'مواضع خرجت من الإحصاء لأن التزمين نفسه فيها خلل، وقائمتها كاملة في الملف suspect داخل waqf-ibtida.json.')
print('ok')
