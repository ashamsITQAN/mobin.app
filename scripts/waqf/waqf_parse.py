"""Read the six alignments: each breath group (what the reciter read between two pauses) mapped to word positions.
Output: parsed.json  {reciter: {surah: [ {s,e,t0,t1,ok}, ... in time order ]}}  s,e are 0-based indexes in the surah's words."""
import json, glob, re, sys, os
sys.stdout.reconfigure(encoding='utf8')
B = sys.argv[1]
REC = ['banna', 'mustafa', 'minshawi', 'husary_idhaa', 'abdulbasit', 'husary_muallim']
MARK = re.compile(r'^[ۖ-ۜ۞۩]+$')
DIAC = re.compile(r'[ؐ-ًؚ-ٰٟۖ-ۭـ]')
def norm(w): return DIAC.sub('', w).replace(' ', '').replace('ٱ', 'ا').replace('أ', 'ا').replace('إ', 'ا').replace('آ', 'ا')

def canon(j):
    C = []
    for a in j['ayahs']:
        toks = [t for t in a['text'].split() if not MARK.match(t)]
        for i, t in enumerate(toks): C.append((a['ayah_number'], i + 1, t, norm(t)))
    return C

out, stats = {}, {}
for r in REC:
    out[r] = {}; low = tot = 0
    files = {}
    for f in glob.glob(f'{B}/{r}/alignments/*.json'):
        if 'manifest' in f: continue
        j = json.load(open(f, encoding='utf8')); s = j.get('surah_id') or j.get('surah_number')
        if s in files and not re.search(r'[\\/]\d{3}_', f): continue   # a stray duplicate: keep the numbered file
        files[s] = j
    for s, j in sorted(files.items()):
        C = canon(j); N = len(C); exp = 0; groups = []
        pos = {}
        for p, c in enumerate(C): pos.setdefault((c[0], c[2]), []).append(p)
        for g in sorted(j['breath_groups'], key=lambda g: g['start_time']):
            W = [w for w in g['words'] if 1 <= w.get('ayah_number', 0) and not MARK.match(w['word'])]
            if not W: continue
            best = None
            for p in range(max(0, exp - 60), min(N, exp + 6)):
                sc = sum(1 for i, w in enumerate(W) if p + i < N and C[p + i][0] == w['ayah_number'] and (C[p + i][2] == w['word'] or C[p + i][3] == norm(w['word'])))
                key = (sc, -abs(p - exp))
                if best is None or key > best[0]: best = (key, p)
            (sc, _), p = best
            e = min(N - 1, p + len(W) - 1); ok = sc / len(W)
            tot += 1; low += ok < 0.8
            groups.append({'s': p, 'e': e, 't0': W[0]['start'], 't1': W[-1]['end'], 'ld': round(W[-1]['end'] - W[-1]['start'], 3), 'fd': round(W[0]['end'] - W[0]['start'], 3), 'ok': round(ok, 2)})
            exp = e + 1
        out[r][s] = groups
    stats[r] = (tot, low)
    print(r, 'groups', tot, 'weak matches', low, flush=True)
json.dump(out, open(f'{B}/parsed.json', 'w'), separators=(',', ':'))
# the words of each surah (one reciter's text is enough: all six share it), for the database
words = {}
for f in glob.glob(f'{B}/banna/alignments/[0-9]*.json'):
    j = json.load(open(f, encoding='utf8')); words[j['surah_id']] = [[c[0], c[1], c[2]] for c in canon(j)]
json.dump(words, open(f'{B}/words.json', 'w', encoding='utf8'), ensure_ascii=False, separators=(',', ':'))
