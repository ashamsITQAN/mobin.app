"""The Madinah mushaf in the writing of the 1405 AH print, as an optional view beside the current one (Ahmad, 8 Dec 2026).

Since 31 Dec 2026 (Ahmad: «اسحب النص المحدث من موقع قرآن دبليو اس https://engine.quran.ws/ 1405») the pages are
quran.ws's own: quran-svg-elements v5.0.0, hafs-kfgqpc-1405, the letter bundle, which the page files of Quran Engine 1.0
(data-v1.1.0) are made from. Each word is divided into its letters, so tajweed colouring works on this print too, and
the outlines are smoother than those of the page fonts (QUL) they replace. They are in the very structure of the current
pages: g.line > g.ayah-fragment > g.word > g.letter, the sajdah and hizb marks among them.

What this script does to a page, and nothing else:
  - it writes the outlines shorter (the bundle's pages are 567 MB): a point is kept to a tenth of the page's inner unit,
    which is 1/92 of a page unit, each point rounded from its true place, so nothing drifts along an outline;
  - it leaves out attributes the app does not read;
  - it writes a word's text as the current pages have it (data-rasm-uthmani: the text in standard code points with its
    signs, made from the bundle's index), and counts a letter's place (data-at) in the word with the ۞ before it, as the
    tajweed files do (the bundle counts without the sign);
  - around the number of each ayah it draws the print's crowned ring (RING below), whose shape the header, the page's
    number and the marks beside the page follow (Ahmad, 30 Dec 2026), in place of the bundle's own six-sided mark. The
    number is the bundle's.

Usage: python3 scripts/mushaf1405.py <public dir> [the extracted bundle's dir]
Writes public/pages-1405 and data/meta-1405.json; needs data/meta.json and data/search.json (scripts/fetch-pages.sh).
"""
import hashlib, json, os, re, shutil, sys, tarfile, tempfile, urllib.request
from multiprocessing import Pool

VERSION = 'v5.0.0'
NAME = 'quran-svg-elements-hafs-kfgqpc-1405'
URL = f'https://github.com/quran-ws/quran-svg-elements/releases/download/{VERSION}/{NAME}-letters.tar.gz'
SHA = '65c39de7b4af8630b51ab08a565b72bc0aa00d49e76308bac873670430a725d1'

# The ayah's ring in the 1405 print, without a number, in the units of its drawing; RING_AT is the middle of its field.
RING = 'M2405 1042 2364 1018Q2364 1029 2351 1055Q2332 1080 2260 1142Q2189 1203 2173 1226Q2095 1335 2088 1449Q2003 1431 2003 1248Q2003 1160 2023 1110Q1997 1131 1971 1153Q1962 1201 1962 1248Q1962 1351 2004 1426Q2047 1502 2119 1523Q2122 1372 2210 1254Q2227 1230 2310 1158Q2384 1094 2397 1063Q2405 1033 2405 1042ZM2182 576Q2182 202 1916 -64Q1649 -330 1275 -330Q901 -330 634 -64Q368 202 368 576Q368 939 624 1202Q838 1423 1086 1461Q1140 1469 1182 1505Q1232 1547 1232 1602Q1232 1662 1189 1705Q1146 1748 1086 1748Q1028 1748 984 1705Q939 1662 939 1602Q939 1534 995 1488Q883 1475 746 1418Q653 1380 585 1315L539 1321Q603 1394 740 1457Q806 1487 932 1512Q902 1556 902 1614Q902 1688 961 1738Q1016 1785 1086 1785Q1161 1785 1217 1736Q1275 1684 1275 1610Q1275 1531 1214 1479Q1236 1481 1275 1481Q1315 1481 1336 1479Q1275 1531 1275 1610Q1275 1684 1332 1736Q1388 1785 1462 1785Q1535 1785 1589 1738Q1649 1689 1649 1614Q1649 1556 1620 1512Q1740 1488 1809 1457Q1945 1396 2011 1321L1966 1315Q1893 1382 1804 1418Q1664 1476 1555 1488Q1608 1532 1608 1602Q1608 1662 1565 1705Q1522 1748 1462 1748Q1404 1748 1360 1705Q1317 1662 1317 1602Q1317 1547 1367 1505Q1410 1469 1462 1461Q1712 1423 1927 1202Q2182 940 2182 576ZM580 1153Q525 1105 526 1110Q547 1161 547 1249Q547 1431 464 1449Q457 1333 379 1226Q362 1203 290 1142Q217 1081 198 1055Q185 1029 185 1018L147 1042Q147 1053 154 1063Q167 1094 241 1158Q325 1230 342 1254Q426 1368 433 1523Q504 1502 546 1426Q589 1350 589 1247Q589 1200 580 1153ZM2546 1105Q2478 1004 2486 819Q2487 784 2510 710Q2532 637 2534 605Q2536 569 2504 532Q2473 496 2440 496Q2391 496 2369 520Q2369 67 2050 -254Q1730 -574 1275 -574Q821 -574 500 -254Q180 67 180 520Q158 496 112 496Q79 496 46 532Q14 569 16 605Q17 637 40 711Q62 785 64 819Q71 1004 3 1105Q203 1092 263 945L259 822Q254 895 210 962Q154 1046 67 1049Q106 992 106 819Q106 787 85 718Q63 646 62 618Q58 542 132 542Q171 542 204 594Q215 609 226 623Q221 561 221 520Q221 91 532 -215Q843 -521 1275 -521Q1707 -521 2019 -215Q2331 91 2331 520Q2331 561 2325 623Q2337 609 2347 595Q2381 542 2418 542Q2494 542 2490 618Q2488 646 2465 718Q2443 787 2443 819Q2443 990 2484 1049Q2398 1046 2341 962Q2296 895 2291 822L2288 945Q2349 1092 2546 1105ZM2136 576Q2136 930 1896 1173Q1709 1362 1467 1418Q1386 1437 1275 1437Q1165 1437 1085 1418Q842 1362 655 1173Q416 931 416 576Q416 218 666 -34Q917 -285 1275 -285Q1634 -285 1885 -34Q2136 218 2136 576Z'
RING_AT = (1275, 576)
# Its width beside the bundle's mark, which is set to the room each page leaves it: the mark's own width (197.4 units, but
# 129.2 on the first two pages, whose lines are closer set: Ahmad, 31 Dec 2026, «كبير ومزاحم النص»), times its scale.
RING_K = 1.08 / 2543
MARK_W = {'-98.94': 197.4, '-64.62': 129.2}   # by where its outline begins: its leftmost point

DROP = re.compile(r' (?:data-kind="(?:mark|body)"|(?:data-(?:cut|mark|mark-family|form|iqlab|pair|text|index|w|standalone|sign|sign-word)|ayah:[xy]|xml:space|xmlns:ayah|fill)="[^"]*"|fill-rule="nonzero")')
TOK = re.compile(r'([A-Za-z])|([-+]?(?:\d*\.\d+|\d+\.?)(?:[eE][-+]?\d+)?)')
NARG = dict(M=2, L=2, H=1, V=1, C=6, S=4, Q=4, T=2, Z=0)


def short(d, f=10, step=1):
    """An outline f times as large, relative, in whole steps of 1/step; each point is rounded from where it truly stands."""
    out, cmd, a = [], None, []
    x = y = sx = sy = 0.0     # where the pen is, and where the contour began
    rx = ry = rsx = rsy = 0   # the same, as written
    last = None

    def put(c, nums):
        nonlocal last
        s = '' if c == last and c != 'm' else c
        for n in nums:
            t = str(n) if step == 1 else f'{n / step:g}'
            s += t if (not s or s[-1].isalpha() or t[0] == '-') else ' ' + t
        if out and s and not s[0].isalpha() and s[0] != '-': s = ' ' + s
        out.append(s); last = c

    toks = TOK.findall(d); i = 0
    while i < len(toks):
        if toks[i][0]:
            cmd = toks[i][0]; i += 1
            if cmd in 'Zz':
                out.append('z'); last = 'z'; x, y, rx, ry = sx, sy, rsx, rsy
                continue
        up = cmd.upper(); n = NARG[up]; rel = cmd != up
        assert n, 'numbers after a closed contour'
        a = [float(t[1]) for t in toks[i:i + n]]; assert len(a) == n and all(t[1] for t in toks[i:i + n]); i += n
        if up == 'H': a = [a[0] + (x if rel else 0), y]
        elif up == 'V': a = [x, a[0] + (y if rel else 0)]
        elif rel: a = [v + (y if k % 2 else x) for k, v in enumerate(a)]
        x, y = a[-2:]
        r = [round(v * f * step) for v in a]
        own = {'H': 'l', 'V': 'l'}.get(up, up.lower())
        put(own, [v - (ry if k % 2 else rx) for k, v in enumerate(r)])
        rx, ry = r[-2:]
        if up == 'M':
            sx, sy, rsx, rsy = x, y, rx, ry
            cmd = 'l' if rel else 'L'
    return ''.join(out)


def written(w):
    """A word as the current pages write it, and how many characters stand before its first letter."""
    signs = w.get('signs', [])
    before = ''.join(x['sign'] + '\u00a0' for x in signs if x['side'] == 'before')
    return before + w['text_standard'] + ''.join(x['sign'] for x in signs if x['side'] == 'after' and x['kind'] != 'sajdah_line'), len(before)


def page(job):
    src, dst, p = job
    texts = {w['word_key']: written(w) for w in json.load(open(f'{src}/index/by-page/{p:03d}.json', encoding='utf8'))['words']}
    s = open(f'{src}/pages/{p:03d}.svg', encoding='utf8').read()
    s = re.sub(r'^<\?xml[^>]*\?>\s*', '', s)
    s = re.sub(r'<metadata>.*?</metadata>', '', s, flags=re.S)
    m = re.search(r'<g transform="matrix\(([\d.]+) 0 0 ([\d.]+) (-?[\d.]+) (-?[\d.]+)\)">', s)
    k, ky, ex, ey = map(float, m.groups()); assert k == ky

    def word(g):
        text, by = texts[g[1]]
        at = lambda t: ' data-at="' + ' '.join(str(int(v) + by) for v in t[1].split()) + '"'
        return f'<g class="word" data-word-key="{g[1]}" data-rasm-uthmani="{text}">' + (re.sub(r' data-at="([\d ]+)"', at, g[2]) if by else g[2])
    s, n = re.subn(r'<g class="word" data-word-key="([\d:]+)" data-text="[^"]*">(.*?)(?=<g class="word"|<g class="ayah-fragment"|<g class="line"|$)', word, s, flags=re.S)
    assert n == len(texts), (p, n)
    s = s.replace(m.group(0), f'<g transform="matrix({k / 10:.7f} 0 0 {k / 10:.7f} {ex} {ey})">', 1)

    def ring(g):
        tx, ty, ring_k = float(g.group(1)), float(g.group(2)), RING_K * MARK_W[g.group(4)] * float(g.group(3)) * 10
        t = f'translate({tx * 10 - RING_AT[0] * ring_k:.1f} {ty * 10 + RING_AT[1] * ring_k:.1f}) scale({ring_k:.5f} {-ring_k:.5f})'
        return f'<path data-kind="ayah_mark_ornament" transform="{t}" d="{RING}"/>'
    s, rings = re.subn(r'<g class="ayah-mark-ornament" transform="translate\((-?[\d.]+) (-?[\d.]+)\) scale\(([\d.]+)\)"><path data-kind="ayah_mark_ornament"[^>]*? d="M(-?[\d.]+) [^>]*/></g>', ring, s)
    assert rings == s.count('class="ayah-mark"'), (p, rings)
    # what is moved inside the page is moved in the shorter outlines' units too
    head, body = s.split('<g transform="matrix(', 1); at = body.index('>') + 1
    body = body[:at] + re.sub(r' transform="translate\((-?[\d.]+) (-?[\d.]+)\)( scale\([\d.]+\))?"(?! d=)',
                              lambda t: f' transform="translate({float(t[1]) * 10:g} {float(t[2]) * 10:g}){t[3] or ""}"', body[at:])
    s = head + '<g transform="matrix(' + body
    # the surah's title and the basmala stand in a frame of the current pages' scale: the app draws the title's ornament round
    # it with a margin in the frame's units
    big = 1.3333 / (k / 10)

    def head_of(t):
        ink = re.sub(r'(?<= )d="([^"]*)"', lambda o: f'd="{short(o[1], k / 1.3333, 1000)}" data-done=""', t[3])
        return f'<g transform="{t[1]} scale({big:.4f})">{t[2]}{ink}</g></g>'
    s, heads = re.subn(r'<g transform="(translate\([^)]*\))">(<g class="(?:surah-name|basmalah)"[^>]*>)((?:<path [^>]*/>)+)</g></g>', head_of, s)
    assert heads == s.count('class="surah-name"') + s.count('class="basmalah"'), p
    s = re.sub(r'(?<= )d="([^"]*)"(?: data-done="")?', lambda t: t[0].replace(' data-done=""', '') if t[1] == RING or 'data-done' in t[0] else f'd="{short(t[1])}"', s)
    s = DROP.sub('', s)
    open(f'{dst}/pages-1405/{p:03d}.svg', 'w', encoding='utf8').write(s)
    return len(re.findall(r'<g class="word"', s)), s.count('class="letter"'), rings


def build(src, pub):
    J = lambda f: json.load(open(f, encoding='utf8'))
    meta = J(f'{pub}/data/meta.json'); recs = J(f'{src}/index/pages.json')['pages']
    prev = {r['page']: r for r in recs}
    counts = {f'{r[0]}:{r[1]}': len(r[3]) for r in J(f'{pub}/data/search.json')}
    assert len(recs) == 604
    # every ayah has the words it has in the current pages, so a word's key means the same word in both prints
    seen = {}
    for w in J(f'{src}/index/words.json')['rows']: k = w[0].rsplit(':', 1)[0]; seen[k] = seen.get(k, 0) + 1
    assert seen == counts, 'the two prints do not count the same words'
    out = f'{pub}/pages-1405'; shutil.rmtree(out, ignore_errors=True); os.makedirs(out)
    with Pool() as pool: got = pool.map(page, [(src, pub, p) for p in range(1, 605)], 8)
    for r, (words, letters, marks) in zip(recs, got): assert (words, letters, marks) == (r['words'], r['letters'], r['ayahs']), r['page']
    g = lambda k: tuple(map(int, k.split(':')))
    page_of = lambda k: next(r['page'] for r in recs if g(r['first_ayah']) <= g(k) <= g(r['last_ayah']))
    def div(kind, p):   # the division the page's last ayah stands in
        return [r for r in meta[kind] if g(r['ayah']) <= g(prev[p]['last_ayah'])][-1]
    pages = [{'page': p, 'surahs': sorted(set(prev[p]['surahs']) | set(prev[p]['banners'])), 'first': prev[p]['first_ayah'], 'last': prev[p]['last_ayah'],
              'juz': div('juz', p)['n'], 'hizb': div('hizb', p)['n'], 'rub': div('rub', p)['n']} for p in range(1, 605)]
    m = {'first': 1, 'last': 604, 'edition': '1405', 'pages': pages,
         'surahs': {s: dict(v, page=page_of(f'{s}:1')) for s, v in meta['surahs'].items()},
         **{kind: [dict(r, page=page_of(r['ayah'])) for r in meta[kind]] for kind in ('juz', 'rub', 'hizb')}}
    json.dump(m, open(f'{pub}/data/meta-1405.json', 'w', encoding='utf8'), ensure_ascii=False, separators=(',', ':'))
    print('pages-1405 built:', sum(os.path.getsize(f'{out}/{f}') for f in os.listdir(out)) >> 20, 'MB')


if __name__ == '__main__':
    if len(sys.argv) > 2: build(sys.argv[2], sys.argv[1])
    else:
        with tempfile.TemporaryDirectory() as tmp:
            f = f'{tmp}/b.tgz'
            for i in range(3):
                try: urllib.request.urlretrieve(URL, f); break
                except OSError:
                    if i == 2: raise
            h = hashlib.sha256()
            with open(f, 'rb') as b:
                while c := b.read(1 << 20): h.update(c)
            assert h.hexdigest() == SHA, 'the bundle is not the one named'
            with tarfile.open(f) as t: t.extractall(tmp, filter='data')
            build(f'{tmp}/{NAME}', sys.argv[1])
