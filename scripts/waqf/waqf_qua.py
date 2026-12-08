"""The stops inside ayat of five reciters of the murattal (the guide takes al-Minshawi and Mustafa Ismail), from the word timings of Qur'anic Universal Audio (QUD Technologies,
https://github.com/QUD-Technologies/quranic-universal-audio, release v5.1.0, QUA Dataset License 1.0), for the waqf guide and the ayah tab «الوقف والابتداء» (Ahmad, 8 Dec 2026: «اعتمد على التزمين الجديد وانس القديم»).
A silence between two words of one reading of an ayah is a stop; a word read again after it is where the reciter went back to.
Only the places are written (no timings). The printed marks صلى، قلى، ج، م (`m`, from the mushaf text) are kept from the file
being replaced. Usage: python -I scripts/waqf/waqf_qua.py <folder with the release zips> public/data/waqf.json"""
import zipfile, gzip, json, sys, os
DL, OUT = sys.argv[1:3]
REC = [('minshawi', 'mohammed_siddiq_al_minshawi_mp3quran', 'محمد صديق المنشاوي'), ('mustafa', 'mustafa_ismail_mp3quran', 'مصطفى إسماعيل'),
       ('abdulbasit', 'abdulbasit_abdulsamad_tarteel', 'عبد الباسط عبد الصمد'), ('banna', 'mahmoud_ali_al_banna_qdc', 'محمود علي البنا'),
       ('husary', 'mahmoud_khalil_al_husary_qdc_128k', 'محمود خليل الحصري')]
marks = json.load(open(OUT, encoding='utf8')).get('m', {}) if os.path.exists(OUT) else {}
GAP = 200   # ms; the shortest silence between words in these recordings is about 400 ms, so any silence is a stop
s = {}
for ri, (rid, slug, _) in enumerate(REC):
    rows = json.loads(gzip.decompress(zipfile.ZipFile(f'{DL}/{slug}.zip').read('word_timestamps.json.gz')))['rows']
    seen = set()
    for ref, t0, t1, canon, sil, ws in rows:
        if ref in seen or not ws: continue   # an ayah read twice (37:151): the first reading
        seen.add(ref)
        for (w0, s0, e0), (w1, s1, e1) in zip(ws, ws[1:]):
            if w1 <= w0 or (w1 == w0 + 1 and s1 - e0 >= GAP):
                v = s.setdefault(f'{ref}:{w0}', [0, {}]); v[0] |= 1 << ri
                if w1 <= w0: v[1][str(ri)] = f'{ref}:{w1}'
out = {'about': "مواضع الوقف داخل الآيات عند خمسة من القراء في المصحف المرتّل، من تزمين الكلمات في Qur'anic Universal Audio (QUD Technologies)، الإصدار v5.1.0، برخصة QUA Dataset License 1.0. المواضع وحدها بلا أوقات.",
       'credit': "QUD Technologies - Quranic Universal Audio",
       'reciters': [{'id': r[0], 'name': r[2], 'mushaf': 'المصحف المرتّل (الإذاعة)' if r[0] == 'husary' else 'المصحف المرتّل'} for r in REC],
       's': {k: (v if v[1] else [v[0]]) for k, v in sorted(s.items(), key=lambda kv: [int(x) for x in kv[0].split(':')])}, 'm': marks}
assert marks, 'the printed marks were not found in ' + OUT
json.dump(out, open(OUT, 'w', encoding='utf8'), ensure_ascii=False, separators=(',', ':'))
print(len(s), 'stops,', sum(1 for v in s.values() if v[1]), 'with a restart')
