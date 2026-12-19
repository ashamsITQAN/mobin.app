"""The Madinah mushaf printed in 1405 AH (KFGQPC V1), as an optional view beside the current one (Ahmad, 8 Dec 2026).

Each page is drawn as vector paths, word by word, in the very structure of the current pages (quran.ws): g.line[data-line]
> g.ayah-fragment[data-ayah-key] > g.word[data-word-key], with the ayah ends in #ayah_markers, so every feature of the
app works on it unchanged. The letters are the outlines of the 1405 page fonts; nothing is redrawn or corrected.
The surah titles and the basmala are the current pages' own (Ahmad: the title stays as it is, plain).

Sources (public, no account):
  fonts  https://static-cdn.tarteel.ai/qul/fonts/quran_fonts/v1/woff2/p{N}.woff2   (QUL's own font server, "QPC V1 Font")
  words  https://api.quran.com/api/v4/verses/by_page/{N}?words=true&mushaf=2       (code_v1, line, location per word)
The page ranges were checked against QUL's 1405 layout list (qul.tarteel.ai/mushaf_layouts/2): all 604 the same.

Usage:
  python3 scripts/mushaf1405.py fetch <cache dir>                         downloads what is missing (fonts and words)
  python3 scripts/mushaf1405.py build <cache dir> <public dir>            writes public/pages-1405 and data/meta-1405.json
The build needs the current pages in <public>/pages (scripts/fetch-pages.sh) for the titles and the basmala.
Needs: pip install fonttools brotli
"""
import json, os, re, sys, time, urllib.request

def fetch(cache):
    os.makedirs(f'{cache}/fonts', exist_ok=True); os.makedirs(f'{cache}/pages', exist_ok=True)
    H = {'User-Agent': 'mobin-build/1.0'}
    def get(u):
        for i in range(5):
            try:
                with urllib.request.urlopen(urllib.request.Request(u, headers=H), timeout=60) as r: return r.read()
            except Exception:
                if i == 4: raise
                time.sleep(2 + 3 * i)
    for p in range(1, 605):
        f = f'{cache}/fonts/p{p}.woff2'
        if not os.path.exists(f):
            open(f, 'wb').write(get(f'https://static-cdn.tarteel.ai/qul/fonts/quran_fonts/v1/woff2/p{p}.woff2'))
        j = f'{cache}/pages/{p:03d}.json'
        if not os.path.exists(j):
            verses, n = [], 1
            while n:
                d = json.loads(get(f'https://api.quran.com/api/v4/verses/by_page/{p}?words=true&word_fields=code_v1,line_number,char_type_name,location,text_uthmani&per_page=50&page={n}&mushaf=2'))
                verses += d['verses']; n = d['pagination']['next_page']
            json.dump(verses, open(j, 'w', encoding='utf8'), ensure_ascii=False)
    print('fetched')

# --- the frame of the current pages (viewBox 0 0 345 550), measured on them
TEXT_W = 329.5                                  # a full line, from 6.5 to 336
X0 = 6.5
def y_line(n): return 24.2 + (n - 1) * 35.81    # the middle of line n
FIRST_Y = {1: 147.06, 2: 230.0}                 # pages 1 and 2: the title, then the basmala or the first line
def y_first(n): return FIRST_Y.get(n, 257.6 + (n - 3) * 28.75)
LINE_UNITS = 30600                              # a full line in font units (natural widths run 28.3k–30.4k)
K = TEXT_W / LINE_UNITS
MID = 561.5                                     # a line's middle above its baseline, in font units (median)
SHORT_GAP = 180                                 # between words of a line that is not full
# Words the source puts on the wrong line, against the printed page (word -> its line in the print). 36:52:11 «وَصَدَقَ»:
# the print begins line 13 of page 443 with it (Ahmad's page, 19 Dec 2026); on line 12 it ran the line over its width and
# the words into one another, and left line 13 short. 8:6:10 «وَهُمْ» begins line 12 of page 177 (his page of 19 Dec; the source has «بَعْدَمَا» as one word, so 8:6 has 11 words there).
# Words whose glyphs the page font groups otherwise than the source's code_v1 (word -> its number of glyphs in the font).
# The codes of a page run in order; the font of page 254 draws 13:37:8 «بَعْدَ مَا» as two glyphs, so the source gave every
# word after it the glyph of the word before it, and its last code (the mark of 13:42) was never drawn (Ahmad's page 254,
# 19 Dec 2026). The page's codes are given out again in order, with the codes that follow the last one where more are needed.
CODE_COUNT = {'13:37:8': 2}

LINE_FIX = {'36:52:11': 13, '8:6:10': 12}

def balanced(s, start):
    """The <g …>…</g> that opens at start."""
    depth, i = 0, start
    for m in re.finditer(r'<g\b|</g>', s[start:]):
        depth += 1 if m.group() == '<g' else -1
        if depth == 0: return s[start:start + m.end()]
    raise ValueError('unbalanced')

def blocks_1441(pages_dir, meta):
    """The title and the basmala of each surah, as drawn in the current pages, with where each sat."""
    out, cache = {}, {}
    for s in range(1, 115):
        p = meta['surahs'][str(s)]['page']
        if p not in cache: cache[p] = open(f'{pages_dir}/{p:03d}.svg', encoding='utf8').read()
        svg = cache[p]
        root = re.search(r'<g transform="(matrix\([^)]*\))">', svg).group(1)
        rec = {}
        for cls in ('surah-name', 'basmalah'):
            m = re.search(rf'<g class="{cls}" data-sid="{s}"', svg)
            if not m: continue
            line = list(re.finditer(r'<g class="line" data-line="(\d+)">\s*<g transform="([^"]*)">', svg[:m.start()]))[-1]
            n = int(line.group(1))
            rec[cls] = {'xml': balanced(svg, m.start()), 'tr': f'{root} {line.group(2)}', 'y': (y_first(n) if p <= 2 else y_line(n))}
        out[s] = rec
    return out

def build(cache, pub):
    from fontTools.ttLib import TTFont
    from fontTools.pens.svgPathPen import SVGPathPen
    meta = json.load(open(f'{pub}/data/meta.json', encoding='utf8'))
    blocks = blocks_1441(f'{pub}/pages', meta)
    # word counts per ayah in the current pages, to be sure the word keys mean the same words
    counts = {f'{r[0]}:{r[1]}': len(r[3]) for r in json.load(open(f'{pub}/data/search.json', encoding='utf8'))}
    os.makedirs(f'{pub}/pages-1405', exist_ok=True)
    pages, firsts, mism, over = [], {}, [], []
    for p in range(1, 605):
        f = TTFont(f'{cache}/fonts/p{p}.woff2'); gs = f.getGlyphSet(); cmap = f.getBestCmap(); hmtx = f['hmtx']
        verses = json.load(open(f'{cache}/pages/{p:03d}.json', encoding='utf8'))
        nxt = json.load(open(f'{cache}/pages/{p + 1:03d}.json', encoding='utf8'))[0]['verse_key'] if p < 604 else None
        if any(w['location'] in CODE_COUNT for v in verses for w in v['words']):   # regroup the page's codes (see CODE_COUNT)
            ws_ = [w for v in verses for w in v['words']]
            stream = [c for w in ws_ for c in w['code_v1'] if c != ' ']
            need = sum(CODE_COUNT.get(w['location'], len([c for c in w['code_v1'] if c != ' '])) for w in ws_)
            while len(stream) < need:
                stream.append(chr(ord(stream[-1]) + 1)); assert ord(stream[-1]) in cmap, f'page {p} font has no {ord(stream[-1]):x}'
            at = 0
            for w in ws_:
                own = [c for c in w['code_v1'] if c != ' ']
                n = CODE_COUNT.get(w['location'], len(own))
                if n != len(own) or at < len(stream) and stream[at:at + n] != own: w['code_v1'] = ''.join(stream[at:at + n])
                at += n
            assert at == len(stream), f'CODE_COUNT on page {p} leaves {len(stream) - at} codes'
        lines = {}
        for v in verses:
            nw = sum(1 for w in v['words'] if w['char_type_name'] == 'word')
            if counts.get(v['verse_key']) != nw:
                mism.append((v['verse_key'], nw, counts.get(v['verse_key'])))
            for w in v['words']:
                lines.setdefault(LINE_FIX.get(w['location'], w['line_number']), []).append(w)
        small = p <= 2
        nlines = 8 if small else 15
        k = K * (0.68 if small else 1)
        yl = y_first if small else y_line
        # lines without words: each surah that starts below them (or on the next page) takes its title, then its basmala
        empty = [n for n in range(1, nlines + 1) if n not in lines]
        heads = {}
        starts = [(n, int(lines[n][0]['location'].split(':')[0])) for n in sorted(lines)
                  if lines[n][0]['location'].split(':')[1:] == ['1', '1']]
        if nxt and nxt.endswith(':1'): starts.append((nlines + 1, int(nxt.split(':')[0])))
        for n0, s in starts:
            need = ['surah-name'] if s in (1, 9) else ['surah-name', 'basmalah']
            free = [n for n in empty if n < n0 and n not in heads][-len(need):]
            if not free: continue
            # a surah whose text begins on the next page: its title here, its basmala there; one that begins here
            # after a page break: what is left of the two (the basmala) at the top
            got = need[:len(free)] if n0 > nlines else need[-len(free):]
            for n, cls in zip(free, got): heads[n] = (s, cls)
        content, markers = [], []
        frag_n = {}
        for n in range(1, nlines + 1):
            y = yl(n)
            if n in heads:
                s, cls = heads[n]; b = blocks[s].get(cls)
                if b: content.append(f'<g class="line" data-line="{n}"><g transform="translate(0 {y - b["y"]:.2f})"><g transform="{b["tr"]}">{b["xml"]}</g></g></g>')
                continue
            if n not in lines: continue
            ws = [(w, [cmap[ord(c)] for c in w['code_v1']]) for w in lines[n]]
            nat = sum(hmtx[g][0] for _, gl in ws for g in gl)
            full = not small and nat > 0.86 * LINE_UNITS
            if full and nat > LINE_UNITS: over.append(f'{p}:{n} {nat}')   # (a line wider than the line: see LINE_FIX)
            if full and nat > LINE_UNITS * 1.02:   # (clearly over, not a page set wide: its words and its neighbours', for LINE_FIX)
                for m in (n - 1, n, n + 1):
                    print(f'  {p}:{m}', ' '.join(f"{w['location']}={w.get('text_uthmani', '')}" for w in lines.get(m, []) if w['char_type_name'] == 'word'))
            gap = (LINE_UNITS - nat) / max(1, len(ws) - 1) if full else SHORT_GAP
            width = (nat + gap * (len(ws) - 1)) * k
            x = (X0 + TEXT_W) if full else (172.0 + width / 2)
            base = y + MID * k
            frags, cur = [], None
            for w, gl in ws:
                d = []
                for g in gl:
                    adv = hmtx[g][0] * k; x -= adv
                    pen = SVGPathPen(gs, ntos=lambda v: f'{v:.0f}'); gs[g].draw(pen)
                    d.append(f'<path transform="translate({x:.2f} {base:.2f}) scale({k:.6f} {-k:.6f})" d="{pen.getCommands()}"/>')
                x -= gap * k
                s_, a_, _ = w['location'].split(':'); key = f'{s_}:{a_}'
                if w['char_type_name'] == 'end':
                    markers.append(f'<g class="ayah-mark" id="mk-{s_}-{a_}" data-ayah-key="{key}">{"".join(d).replace("<path ", "<path data-kind=\"ayah_mark_ornament\" ")}</g>')
                    continue
                if not cur or cur[0] != key: cur = (key, []); frags.append(cur)
                ut = w.get('text_uthmani', '').replace('"', '&quot;')
                cur[1].append(f'<g class="word" data-word-key="{w["location"]}" data-rasm-uthmani="{ut}">{"".join(d)}</g>')
            parts = []
            for key, words in frags:
                frag_n[key] = frag_n.get(key, 0) + 1
                s_, a_ = key.split(':')
                parts.append(f'<g class="ayah-fragment" data-ayah-key="{key}" data-ayah-mark="mk-{s_}-{a_}" data-fragment="{frag_n[key]}" data-ayah-fragments="@{key}@">{"".join(words)}</g>')
            content.append(f'<g class="line" data-line="{n}"><g>{"".join(parts)}</g></g>')
        body = ''.join(content)
        for key, c in frag_n.items(): body = body.replace(f'data-ayah-fragments="@{key}@"', f'data-ayah-fragments="{c}"')
        svg = (f'<svg data-mushaf="hafs-kfqc" data-qiraah="asim" data-riwayah="hafs" data-edition="kfgqpc-1405" data-page="{p}" '
               f'xmlns="http://www.w3.org/2000/svg" version="1.1" viewBox="0 0 345 550">'
               f'<g id="ayah_markers" class="ayah_markers">{"".join(markers)}</g><g id="content">{body}</g></svg>')
        open(f'{pub}/pages-1405/{p:03d}.svg', 'w', encoding='utf8').write(svg)
        surahs = sorted({int(v['verse_key'].split(':')[0]) for v in verses} | {s for s, _ in heads.values()})
        last = verses[-1]
        pages.append({'page': p, 'surahs': surahs, 'first': verses[0]['verse_key'], 'last': last['verse_key'],
                      'juz': last['juz_number'], 'hizb': last['hizb_number'], 'rub': (last['rub_el_hizb_number'] - 1) % 4 + 1})
        for v in verses: firsts[v['verse_key']] = p
        if p % 100 == 0: print('page', p, flush=True)
    m = {'first': 1, 'last': 604, 'edition': '1405', 'pages': pages,
         'surahs': {s: dict(v, page=firsts[f'{s}:1']) for s, v in meta['surahs'].items()},
         'juz': [dict(r, page=firsts[r['ayah']]) for r in meta['juz']],
         'rub': [dict(r, page=firsts[r['ayah']]) for r in meta['rub']],
         'hizb': [dict(r, page=firsts[r['ayah']]) for r in meta['hizb']]}
    json.dump(m, open(f'{pub}/data/meta-1405.json', 'w', encoding='utf8'), ensure_ascii=False, separators=(',', ':'))
    if mism: print('word counts that differ from the current pages:', len(mism), mism[:10])
    print('lines wider than a line (words that may belong on the next one):', len(over), over[:60])
    print('pages-1405 built')

if __name__ == '__main__':
    if sys.argv[1] == 'fetch': fetch(sys.argv[2])
    else: build(sys.argv[2], sys.argv[3])
