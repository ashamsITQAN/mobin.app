"""The stops and restarts of six reciters, compared: a database (json + csv) and the numbers for the report."""
import json, glob, re, sys, csv, os
from collections import Counter, defaultdict
sys.stdout.reconfigure(encoding='utf8')
B, OUT = sys.argv[1], sys.argv[2]
os.makedirs(OUT, exist_ok=True)
P = json.load(open(f'{B}/parsed.json'))
W = {int(k): v for k, v in json.load(open(f'{B}/words.json', encoding='utf8')).items()}
REC = [
    ('husary_muallim', 'محمود خليل الحصري', 'المصحف المعلّم', 'تعليمي'),
    ('husary_idhaa', 'محمود خليل الحصري', 'المصحف المرتّل (الإذاعة)', 'مرتّل'),
    ('minshawi', 'محمد صديق المنشاوي', 'المصحف المرتّل', 'مرتّل'),
    ('abdulbasit', 'عبد الباسط عبد الصمد', 'المصحف المرتّل', 'مرتّل'),
    ('mustafa', 'مصطفى إسماعيل', 'المصحف المرتّل', 'مرتّل'),
    ('banna', 'محمود علي البنا', 'المصحف المرتّل', 'مرتّل'),
]
IDS = [r[0] for r in REC]
MARKS = {'ۖ': 'صلى', 'ۗ': 'قلى', 'ۚ': 'ج', 'ۙ': 'لا', 'ۘ': 'م', 'ۛ': '∴', 'ۜ': 'س'}

# the printed waqf mark after each word, from the ayah text
mark = {}
for f in glob.glob(f'{B}/banna/alignments/[0-9]*.json'):
    j = json.load(open(f, encoding='utf8')); s = j['surah_id']
    for a in j['ayahs']:
        i = 0
        for t in a['text'].split():
            if re.fullmatch(r'[ۖ-ۜ۞۩]+', t):
                if i and t in MARKS: mark[(s, a['ayah_number'], i)] = MARKS[t]
            else: i += 1

def app_key(s, a, w):
    """The word's key as in the app and quran.com; 15:7 is written «لَّوْ مَا» (two words) in these files and «لَّوْمَا» there."""
    if (s, a) == (15, 7) and w >= 2: w -= 1
    return f'{s}:{a}:{w}'
def is_end(s, i): return i == len(W[s]) - 1 or W[s][i + 1][0] != W[s][i][0]
alen = Counter((s, x[0]) for s in W for x in W[s])   # words in each ayah

# surahs whose breath groups in the source run several ayat together though the reciter stops at each (checked by ear-free
# evidence: groups fewer than ayat, cut mid-phrase): left out for that reciter
BROKEN = {'husary_muallim': {7, 8, 26}}
# a restart the alignment invented: the words "read again" are squeezed into the silence before the next phrase (al-Baqarah
# 74: «مِنْهُ» 0.08 s, the same in all six) though the ayah text has them once. The stop is kept, the restart left out.
FAKE_RESTART = {'2:74:25'}
# a stop the alignment put one word early: the group ends at «كَلَـٰمَ» (1.56 s, three times its 0.56 s when read again just
# after) with «ٱللَّهِ» missing, at al-Baqarah 75 for Mustafa Ismail and al-Banna; Ahmad: no one stops on «كَلَـٰمَ» there.
# Left out (with its restart) until the alignment is fixed: the stop most likely came after «ٱللَّهِ», which was not guessed.
FAKE_STOP = {'2:75:10'}
suspect = []                   # a boundary with no silence, or a last word too short to be read before a pause
waqf = defaultdict(dict)       # (s, i) -> {reciter: resume index}  stops inside an ayah
wasl = defaultdict(list)       # (s, i) ayah end read on without a pause
stat = {}
for r in IDS:
    st = Counter(); groups = 0; words_read = 0; long_ayah_stops = 0; surahs = 0
    for sk, G in P[r].items():
        s = int(sk)
        if s in BROKEN.get(r, ()): continue
        surahs += 1; groups += len(G)
        for g in G: words_read += g['e'] - g['s'] + 1
        stops_here = set()
        for g, h in zip(G, G[1:]):
            i = g['e']; stops_here.add(i)
            sil = h['t0'] - g['t1']
            if sil < 0.15 or g['ld'] < 0.25:
                a, w, txt = W[s][i]
                suspect.append({'reciter': r, 'key': app_key(s, a, w), 'word': txt, 'next_word': W[s][h['s']][2],
                                'silence_s': round(sil, 2), 'last_word_s': g['ld'], 'at_s': g['t1']})
                st['suspect'] += 1; stops_here.add(i - 1); continue   # the pause was most likely just before this word
            if app_key(s, *W[s][i][:2]) in FAKE_STOP:
                stops_here.add(i); continue
            fake = app_key(s, *W[s][i][:2]) in FAKE_RESTART
            if h['s'] <= i and not fake: st['restart'] += 1
            if is_end(s, i): st['end'] += 1; continue
            st['mid'] += 1; waqf[(s, i)][r] = i + 1 if fake else h['s']
            a = W[s][i][0]
            if mark.get((s, a, W[s][i][1])): st['onmark'] += 1
            if alen[(s, a)] >= 30: long_ayah_stops += 1
        for i in range(len(W[s]) - 1):
            if is_end(s, i) and i not in stops_here: wasl[(s, i)].append(r); st['wasl'] += 1
    stat[r] = dict(st, groups=groups, words=words_read, surahs=surahs, long=long_ayah_stops)

have = {r: {int(k) for k in P[r]} - BROKEN.get(r, set()) for r in IDS}
rows = []
for (s, i), by in sorted(waqf.items()):
    a, w, txt = W[s][i]
    of = [r for r in IDS if s in have[r]]
    resume = {}
    for r, j in by.items():
        if j <= i: resume[r] = app_key(s, W[s][j][0], W[s][j][1])   # read again from this word
    rows.append({'key': app_key(s, a, w), 'word': txt, 'next': W[s][i + 1][2], 'mark': mark.get((s, a, w)),
                 'ayah_words': alen[(s, a)], 'by': [r for r in IDS if r in by], 'n': len(by), 'of': len(of),
                 'resume': resume})
agree = Counter(); agree_by_n = Counter()
for x in rows:
    agree_by_n[x['n']] += 1
    agree['all' if x['n'] == x['of'] else 'some'] += 1
restarts = defaultdict(list)
for x in rows:
    for r, k in x['resume'].items(): restarts[(k, x['key'])].append(r)
ib = [{'from': k, 'after': stop, 'by': [r for r in IDS if r in by], 'n': len(by)} for (k, stop), by in restarts.items()]
ib.sort(key=lambda x: (-x['n'], [int(t) for t in x['after'].split(':')]))

db = {
    'title': 'مواضع الوقف والابتداء عند ستة من القراء',
    'about': 'مستخرجة من تزمين تلاوات كاملة (مجموعات النَّفَس: ما قرأه القارئ بين وقفتين). كل موضع وقف داخل آية، ومن وقف عنده، وأين ابتدأ بعده إن أعاد. وصف لما فعله القراء في هذه التلاوات، لا حكم بما يجوز الوقف عليه. مفتاح الكلمة سورة:آية:كلمة كما في quran.com، والوقف بعد الكلمة.',
    'reciters': [{'id': r[0], 'name': r[1], 'mushaf': r[2], 'style': r[3], 'surahs': stat[r[0]]['surahs']} for r in REC],
    'missing': {r: sorted(set(range(1, 115)) - have[r]) for r in IDS if len(have[r]) < 114},
    'fields': {'key': 'الكلمة التي وُقف عليها', 'word': 'نصها', 'next': 'الكلمة بعدها', 'mark': 'علامة الوقف المطبوعة بعدها إن وُجدت',
               'ayah_words': 'عدد كلمات الآية', 'by': 'القراء الذين وقفوا هنا', 'n': 'عددهم', 'of': 'عدد القراء الذين في تزمينهم هذه السورة',
               'marks': 'كل علامة وقف مطبوعة داخل الآيات: الكلمة التي بعدها العلامة، ونوعها', 'resume': 'من أعاد بعد الوقف: الكلمة التي ابتدأ منها (ومن لم يُذكر ابتدأ بالكلمة التالية)'},
    'waqf': rows,
    'ibtida_with_repeat': ib,
    'left_out': {'husary_muallim': 'سور الأعراف والأنفال والشعراء: مجموعات النَّفَس في تزمينها تجمع عدة آيات مع أن القارئ يقف على كل آية', 'suspect': 'مواضع حدّ بلا سكوت أو كلمة أخيرة أقصر من ربع ثانية: الأغلب أن التزمين ألحق كلمة بما قبل الوقفة'},
    'suspect': suspect,
    'marks': [{'key': app_key(s, a, w), 'mark': m} for (s, a, w), m in sorted(mark.items())],   # every printed waqf mark inside an ayah
    'ayah_ends_read_on': [{'key': app_key(s, W[s][i][0], W[s][i][1]), 'by': [r for r in IDS if r in by]} for (s, i), by in sorted(wasl.items())],
}
json.dump(db, open(f'{OUT}/waqf-ibtida.json', 'w', encoding='utf8'), ensure_ascii=False, indent=0)
names = {r[0]: r[1] + (' – ' + r[2] if r[2] else '') for r in REC}
with open(f'{OUT}/waqf.csv', 'w', encoding='utf-8-sig', newline='') as f:
    c = csv.writer(f); c.writerow(['السورة', 'الآية', 'الكلمة', 'نص الكلمة', 'التي بعدها', 'العلامة المطبوعة', 'كلمات الآية', 'عدد الواقفين', 'من', 'الحالة'] + [names[r] for r in IDS])
    for x in rows:
        s, a, w = x['key'].split(':')
        c.writerow([s, a, w, x['word'], x['next'], x['mark'] or '', x['ayah_words'], x['n'], x['of'], 'اتفاق' if x['n'] == x['of'] else 'اختلاف'] +
                   [('أعاد من ' + x['resume'][r] if r in x['resume'] else 'وقف') if r in x['by'] else '' for r in IDS])
with open(f'{OUT}/ibtida.csv', 'w', encoding='utf-8-sig', newline='') as f:
    c = csv.writer(f); c.writerow(['وقف على', 'ثم ابتدأ من', 'عدد القراء'] + [names[r] for r in IDS])
    for x in ib: c.writerow([x['after'], x['from'], x['n']] + ['✓' if r in x['by'] else '' for r in IDS])
summary = {'suspect': len(suspect), 'stat': stat, 'agree': agree, 'agree_by_n': dict(agree_by_n), 'rows': len(rows), 'ib': len(ib),
           'ib_shared': sum(1 for x in ib if x['n'] > 1), 'wasl_places': len(wasl),
           'marks_at_stops': Counter(x['mark'] or '—' for x in rows), 'all_marks': Counter(mark.values()),
           'all6_marks': Counter(x['mark'] or '—' for x in rows if x['n'] == x['of'])}
json.dump(summary, open(f'{B}/summary.json', 'w', encoding='utf8'), ensure_ascii=False, indent=1, default=dict)
print(json.dumps(summary, ensure_ascii=False, indent=1, default=dict))
