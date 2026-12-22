"""Each surah's name as the mushaf draws it, for the head of the page: public/surah-names/NNN.svg from the quran.ws pages.

The page where a surah begins carries its name as ink (g.surah-name[data-sid] > path[data-kind=header_ink], FORMAT.md §6.7).
Every name begins with the same word «سورة», whose body is the ink's rightmost outline: the names are scaled so that this
word has one size (pages 1 and 2 are set smaller), and stood in one frame with this word at one height, so the head of
every page carries its name at the same size and on the same line.  Nothing of the ink itself is changed.
Usage: python3 scripts/surah_names.py <extracted quran.ws bundle dir> <public dir>"""
import math, os, re, statistics, sys

TOK = re.compile(r"[MmLlHhVvCcSsZz]|[-+]?(?:\d*\.\d+|\d+\.?)(?:[eE][-+]?\d+)?")
NARGS = {"m": 2, "l": 2, "h": 1, "v": 1, "c": 6, "s": 4}
NAME = re.compile(r'<g class="surah-name" data-sid="(\d+)"[^>]*>\s*<path data-kind="header_ink" d="([^"]+)"([^>]*)/>')

def cubic(p0, p1, p2, p3):
    """The least and greatest value one coordinate of a cubic curve takes."""
    lo, hi = min(p0, p3), max(p0, p3)
    a, b, c = -p0 + 3 * p1 - 3 * p2 + p3, 2 * (p0 - 2 * p1 + p2), p1 - p0   # its derivative over 3: a t² + b t + c
    ts = []
    if abs(a) < 1e-12:
        if abs(b) > 1e-12: ts.append(-c / b)
    elif b * b - 4 * a * c >= 0:
        r = math.sqrt(b * b - 4 * a * c); ts += [(-b + r) / (2 * a), (-b - r) / (2 * a)]
    for t in ts:
        if 0 < t < 1:
            v = (1 - t) ** 3 * p0 + 3 * (1 - t) ** 2 * t * p1 + 3 * (1 - t) * t * t * p2 + t ** 3 * p3
            lo, hi = min(lo, v), max(hi, v)
    return lo, hi

def outlines(d):
    """The box [x0, y0, x1, y1] of every outline (subpath) of a path, in the path's own units."""
    toks = TOK.findall(d); i = 0; x = y = sx = sy = 0.0; cmd = None; last = None; out = []   # last: the cubic before's second control point, for "s"
    def grow(px, py):
        b = out[-1]; b[0] = min(b[0], px); b[1] = min(b[1], py); b[2] = max(b[2], px); b[3] = max(b[3], py)
    while i < len(toks):
        first = toks[i].isalpha()
        if first: cmd = toks[i]; i += 1
        low, rel = cmd.lower(), cmd.islower()
        if low == "z": x, y, last = sx, sy, None; continue
        a = [float(v) for v in toks[i:i + NARGS[low]]]; i += NARGS[low]
        if low == "m" and first:
            x, y = (x + a[0], y + a[1]) if rel else (a[0], a[1]); sx, sy = x, y; out.append([x, y, x, y]); last = None
        elif low in "ml": x, y = (x + a[0], y + a[1]) if rel else (a[0], a[1]); grow(x, y); last = None   # pairs after a move's first are lines
        elif low == "h": x = x + a[0] if rel else a[0]; grow(x, y); last = None
        elif low == "v": y = y + a[0] if rel else a[0]; grow(x, y); last = None
        else:
            if low == "s": a = [2 * x - last[0], 2 * y - last[1]] if last else [x, y]; a += [float(v) for v in toks[i - 4:i]]; c1rel = False
            else: c1rel = rel
            c1 = (x + a[0], y + a[1]) if c1rel else (a[0], a[1])
            c2 = (x + a[2], y + a[3]) if rel else (a[2], a[3]); e = (x + a[4], y + a[5]) if rel else (a[4], a[5])
            for lo_hi, k in ((cubic(x, c1[0], c2[0], e[0]), 0), (cubic(y, c1[1], c2[1], e[1]), 1)):
                b = out[-1]; b[k] = min(b[k], lo_hi[0]); b[k + 2] = max(b[k + 2], lo_hi[1])
            x, y = e; last = c2
    return out

def main(src, dst):
    inks = {}
    for f in sorted(os.listdir(os.path.join(src, "pages"))):
        if f.endswith(".svg"):
            for m in NAME.finditer(open(os.path.join(src, "pages", f), encoding="utf8").read()): inks[int(m.group(1))] = (m.group(2), ' fill-rule="evenodd"' if 'fill-rule="evenodd"' in m.group(3) else "")
    if sorted(inks) != list(range(1, 115)): sys.exit("surah names: expected the 114 names, found %d" % len(inks))
    rows = {}
    for s, (d, rule) in inks.items():
        o = outlines(d); word = max(o, key=lambda b: b[2])   # the body of «سورة»
        rows[s] = (d + '"' + rule, min(b[0] for b in o), min(b[1] for b in o), max(b[2] for b in o), max(b[3] for b in o), word)
    size = statistics.median(r[5][3] - r[5][1] for r in rows.values())   # the height of «سورة» on an ordinary page
    k = {s: size / (r[5][3] - r[5][1]) for s, r in rows.items()}
    above = max(k[s] * (r[4] - r[5][3]) for s, r in rows.items()); below = max(k[s] * (r[5][1] - r[2]) for s, r in rows.items())
    pad = size * .04; height = above + size + below + 2 * pad
    out = os.path.join(dst, "surah-names"); os.makedirs(out, exist_ok=True)
    n = lambda v: ("%.3f" % v).rstrip("0").rstrip(".")
    for s, (d, x0, y0, x1, y1, word) in rows.items():   # the ink is drawn upwards (y grows up) in the page: turned over here
        t = "matrix(%s 0 0 %s %s %s)" % (n(k[s]), n(-k[s]), n(pad - k[s] * x0), n(pad + above + k[s] * word[3]))
        with open(os.path.join(out, "%03d.svg" % s), "w", encoding="utf8") as f:
            f.write('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %s %s"><path transform="%s" d="%s/></svg>' % (n(k[s] * (x1 - x0) + 2 * pad), n(height), t, d))
    print("surah names: %d, frame height %s, «سورة» %s" % (len(rows), n(height), n(size)))

if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
