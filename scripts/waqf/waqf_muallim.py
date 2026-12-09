"""The stops inside ayat of al-Husary in the Mu'allim mushaf, from Ahmad's own alignment of it (breath groups; Ahmad, 9 Dec 2026:
the waqf guide takes this one reciter in place of al-Minshawi and Mustafa Ismail). Adds him to public/data/waqf.json as one more
reciter (id "muallim"): a breath group that ends before the last word of its ayah is a stop there, and a group that begins at a
word already read is where he went back to. Only the places are written, no timings.

The ayah and word are taken from the words each breath group holds (its text), not from word timings. Two kinds of group are
set right here and printed, so they can be put right in the alignment: a group shorter than 0.3 s has no pause before it, so its
words are joined to the group before; and a group whose last word is the first word of the next ayah after a pause ends, for the
stop, at the end of the ayah before (that word belongs to the next group).

Usage: python -I scripts/waqf/waqf_muallim.py <folder with the alignments> public/data/waqf.json"""
import json, re, sys, glob
sys.stdout.reconfigure(encoding='utf8')
SRC, OUT = sys.argv[1:3]
MARK = re.compile(r'^[ۖ-ۜ۞۩]+$')
DIAC = re.compile(r'[ؐ-ًؚ-ٰٟۖ-ۭـ]')
def norm(w): return DIAC.sub('', w).replace(' ', '').replace('ٱ', 'ا').replace('أ', 'ا').replace('إ', 'ا').replace('آ', 'ا')
app = {f'{r[0]}:{r[1]}': r[3] for r in json.load(open('public/data/search.json', encoding='utf8'))}
lens = {k: len(v) for k, v in app.items()}
def place(toks, words):
    """the app's word number of each token: tokens written apart where the mushaf has one word (15:7 «لَّوْمَا») share it"""
    if len(toks) == len(words): return list(range(1, len(toks) + 1))
    out, i = [], 0
    for wi, w in enumerate(words):
        acc = ''
        while i < len(toks) and (not acc or norm(acc) != norm(w)):
            acc += toks[i]; out.append(wi + 1); i += 1
    assert i == len(toks) and len(out) == len(toks), (toks, words)
    return out
j = json.load(open(OUT, encoding='utf8'))
R = [r for r in j['reciters'] if r['id'] != 'muallim']; RI = len(R)
R.append({'id': 'muallim', 'name': 'محمود خليل الحصري', 'mushaf': 'المصحف المعلّم'})
S = {k: [v[0] & ~(1 << RI)] + ([{x: y for x, y in v[1].items() if x != str(RI)}] if len(v) > 1 else []) for k, v in j['s'].items()}
left, stops, backs = [], 0, 0
for s in range(1, 115):
    a = json.load(open(glob.glob(f'{SRC}/alignments/{s:03d}_*.json')[0], encoding='utf8'))
    C = []   # every word of the surah: (ayah, word number in the ayah, text, normalised)
    for ay in a['ayahs']:
        toks = [t for t in ay['text'].split() if not MARK.match(t)]
        pl = place(toks, app[f"{s}:{ay['ayah_number']}"])
        C += [(ay['ayah_number'], pl[i], t, norm(t)) for i, t in enumerate(toks)]
    N, exp, prev = len(C), 0, None
    GW = []   # (group, its words); a group shorter than 0.3 s has no pause before it: its words go to the group before
    for g in sorted(a['breath_groups'], key=lambda g: g['start_time']):
        W = [w for w in g['words'] if w.get('ayah_number', 0) >= 1 and not MARK.match(w['word'])]
        if not W: continue
        if g['end_time'] - g['start_time'] < 0.3 and GW:
            left.append(f"{s}: group {g['group_index']} lasts {g['end_time'] - g['start_time']:.2f} s, joined to the one before: {g['text']}"); GW[-1][1].extend(W); continue
        GW.append((g, W))
    for g, W in GW:
        best = None
        for p in range(max(0, exp - 60), min(N, exp + 6)):
            sc = sum(1 for i, w in enumerate(W) if p + i < N and C[p + i][0] == w['ayah_number'] and (C[p + i][2] == w['word'] or C[p + i][3] == norm(w['word'])))
            k = (sc, -abs(p - exp))
            if best is None or k > best[0]: best = (k, p)
        p = best[1]; e = min(N - 1, p + len(W) - 1)
        if prev is not None and p < prev + 1 and C[p][0] == C[prev][0]:   # went back to a word of the same ayah
            k = f'{s}:{C[prev][0]}:{C[prev][1]}'
            if k in S: S[k] = [S[k][0], {**(S[k][1] if len(S[k]) > 1 else {}), str(RI): f'{s}:{C[p][0]}:{C[p][1]}'}]; backs += 1
        last = C[e]
        if last[1] == 1 and last[1] < lens[f'{s}:{last[0]}'] and e > p and C[e - 1][0] != last[0]:
            left.append(f"{s}: group {g['group_index']} ends on the first word of ayah {last[0]}: {g['text'][-40:]}"); last = C[e - 1]; e -= 1
        if last[1] < lens[f'{s}:{last[0]}']:   # a stop inside the ayah
            k = f'{s}:{last[0]}:{last[1]}'
            S.setdefault(k, [0]); S[k][0] |= 1 << RI; stops += 1
        prev = e; exp = max(exp, e + 1)
j['reciters'] = R
j['s'] = {k: v for k, v in sorted(S.items(), key=lambda kv: [int(x) for x in kv[0].split(':')]) if v[0]}
j['about'] = ("مواضع الوقف داخل الآيات: عند الحصري في المصحف المعلّم من تزمين أحمد له، وعند خمسة من القراء في المصحف المرتّل من تزمين الكلمات في "
              "Qur'anic Universal Audio (QUD Technologies)، الإصدار v5.1.0، برخصة QUA Dataset License 1.0. المواضع وحدها بلا أوقات.")
json.dump(j, open(OUT, 'w', encoding='utf8'), ensure_ascii=False, separators=(',', ':'))
print(stops, 'stops of the Mu\'allim,', backs, 'with a going back;', len(left), 'groups left out:')
for x in left: print('  ', x)
