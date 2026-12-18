#!/usr/bin/env python3
"""Mushaf pages for the native app: public/pages/NNN.svg (as scripts/build.py leaves them) -> NNN.mbn.

The app draws the printed page itself, so it needs every outline in page units and the same tree the web app reads
(line, ayah-fragment, word, letter, marks) with its data-* attributes. Nothing of the ink is changed: every transform
is applied to the outlines, relative commands become absolute, and numbers are kept to 1/50 of a page unit
(the page is 345 x 550 units).

Format (little endian; "v" = unsigned LEB128, "z" = zigzag LEB128):
  "MBNP" u8 version(2)  v page  v scale (steps to a page unit, 50)  v vbW*100  v vbH*100
  v nStrings, each: v byteLength + UTF-8
  node (the root <svg>), recursively:
    v tag (string)  v class (string, "" if none)
    v nAttrs, each: v key (string) v value (string)     -- every attribute but d, transform, class; fill and fill-rule only
                                                            where they are not #231f20 and evenodd
    z x0 z y0 z x1 z y1                                  -- the ink's exact box, in 1/10000 units (0 0 0 0 if no ink):
                                                            of the outlines as the page gives them, before they are
                                                            kept to 1/50, since a browser measures those (the ayah's
                                                            printed copy in its window is sized from these boxes, and
                                                            a hundredth of a unit there moves a line of writing below
                                                            it to the next whole point)
    if tag == "path":  v nOps, each: u8 op (0 M, 1 L, 2 Q, 3 C, 4 Z) then z dx z dy per point, in steps, from the last point written
    else:              v nChildren, children
Usage: pages.py <pages dir> <out dir> [first last]
"""
import math, os, re, sys
import xml.etree.ElementTree as ET
from multiprocessing import Pool

SVG = "{http://www.w3.org/2000/svg}"
TOK = re.compile(r"([MmLlHhVvCcSsQqTtZzAa])|([-+]?(?:\d*\.\d+|\d+\.?)(?:[eE][-+]?\d+)?)")
NARG = dict(M=2, L=2, H=1, V=1, C=6, S=4, Q=4, T=2, Z=0)
OPS = {"M": 0, "L": 1, "Q": 2, "C": 3, "Z": 4}
SKIP = {"d", "transform", "class"}
USUAL = {"fill": "#231f20", "fill-rule": "evenodd"}   # written only where a path differs (the app assumes these)
ID = (1, 0, 0, 1, 0, 0)


def mul(m, n):   # m after n: a point goes through n first
    a, b, c, d, e, f = m; A, B, C, D, E, F = n
    return (a * A + c * B, b * A + d * B, a * C + c * D, b * C + d * D, a * E + c * F + e, b * E + d * F + f)


def transform(s):
    m = ID
    for name, args in re.findall(r"(\w+)\s*\(([^)]*)\)", s or ""):
        v = [float(x) for x in re.findall(r"[-+]?(?:\d*\.\d+|\d+\.?)(?:[eE][-+]?\d+)?", args)]
        if name == "matrix": t = tuple(v)
        elif name == "translate": t = (1, 0, 0, 1, v[0], v[1] if len(v) > 1 else 0)
        elif name == "scale": t = (v[0], 0, 0, v[1] if len(v) > 1 else v[0], 0, 0)
        elif name == "rotate":
            r = math.radians(v[0]); t = (math.cos(r), math.sin(r), -math.sin(r), math.cos(r), 0, 0)
            if len(v) == 3: t = mul(mul((1, 0, 0, 1, v[1], v[2]), t), (1, 0, 0, 1, -v[1], -v[2]))
        else: raise ValueError("transform " + name)
        m = mul(m, t)
    return m


def parse(d):
    out, cmd, args = [], None, []
    for m in TOK.finditer(d):
        if m.group(1):
            cmd = m.group(1)
            if cmd in "Aa": raise ValueError("arc")
            if cmd in "Zz": out.append(("Z", []))
        else:
            args.append(float(m.group(2)))
            if len(args) == NARG[cmd.upper()]:
                out.append((cmd, args)); args = []
                if cmd == "M": cmd = "L"
                elif cmd == "m": cmd = "l"
    return out


def absolute(cmds):
    x = y = sx = sy = px = py = 0.0; res = []; pc = None
    for c, a in cmds:
        C = c.upper(); rel = c.islower()
        if C == "Z": res.append(("Z", [])); x, y = sx, sy; pc = "Z"; continue
        if C == "H": a = [a[0] + (x if rel else 0), y]; C = "L"; rel = False
        elif C == "V": a = [x, a[0] + (y if rel else 0)]; C = "L"; rel = False
        if rel: a = [v + (x if i % 2 == 0 else y) for i, v in enumerate(a)]
        if C == "S": a = ([2 * x - px, 2 * y - py] if pc in ("C", "S") else [x, y]) + a; C = "C"
        if C == "T": a = ([2 * x - px, 2 * y - py] if pc in ("Q", "T") else [x, y]) + a; C = "Q"
        if C in ("C", "Q"): px, py = a[-4], a[-3]
        x, y = a[-2], a[-1]
        if C == "M": sx, sy = x, y
        res.append((C, a)); pc = C
    return res


def extrema(p0, p1, p2, p3=None):
    """Values of one coordinate of a Bezier where it turns, with its ends."""
    vals = [p0, p3 if p3 is not None else p2]
    if p3 is None:
        d = p0 - 2 * p1 + p2
        ts = [(p0 - p1) / d] if d else []
        f = lambda t: (1 - t) ** 2 * p0 + 2 * (1 - t) * t * p1 + t * t * p2
    else:
        a = -p0 + 3 * p1 - 3 * p2 + p3; b = 2 * (p0 - 2 * p1 + p2); c = p1 - p0
        if abs(a) < 1e-12: ts = [-c / b] if b else []
        else:
            q = b * b - 4 * a * c
            ts = [(-b + s * math.sqrt(q)) / (2 * a) for s in (1, -1)] if q >= 0 else []
        f = lambda t: (1 - t) ** 3 * p0 + 3 * (1 - t) ** 2 * t * p1 + 3 * (1 - t) * t * t * p2 + t ** 3 * p3
    return vals + [f(t) for t in ts if 0 < t < 1]


class Out:
    def __init__(self): self.b = bytearray(); self.strings = {}
    def v(self, n):
        while True:
            x = n & 0x7F; n >>= 7
            if n: self.b.append(x | 0x80)
            else: self.b.append(x); return
    def z(self, n): self.v((n << 1) ^ (n >> 63))
    def s(self, text):
        i = self.strings.get(text)
        if i is None: i = self.strings[text] = len(self.strings)
        self.v(i)


SCALE = 50   # steps to a page unit


BOX = 10000   # a box's numbers to a page unit


def q(v): return int(round(v * SCALE))


def node(e, m, o):
    """Writes e and returns its ink box (x0, y0, x1, y1) in 1/BOX units, or None."""
    tag = e.tag.replace(SVG, "")
    m = mul(m, transform(e.get("transform")))
    attrs = [(k.split("}")[-1], v) for k, v in e.attrib.items() if k.split("}")[-1] not in SKIP and not k.startswith("{http://www.w3.org/XML") and USUAL.get(k) != v]
    if tag == "path" and e.get("fill-rule") is None: attrs.append(("fill-rule", "nonzero"))
    # the surah's banner is drawn round its name in the units the name was drawn in: how many page units one of them is
    if e.get("class") == "surah-name": attrs.append(("data-scale", "%.5f" % math.sqrt(abs(m[0] * m[3] - m[1] * m[2]))))
    if tag == "path":
        body = Out(); xs, ys = [], []; lx = ly = 0; cx = cy = 0.0; n = 0
        for C, a in absolute(parse(e.get("d"))):
            n += 1; body.b.append(OPS[C])
            pts = [(m[0] * a[i] + m[2] * a[i + 1] + m[4], m[1] * a[i] + m[3] * a[i + 1] + m[5]) for i in range(0, len(a), 2)]
            # (the box is the true outline's, as a browser measures it; the outline itself is kept to 1/50)
            if C == "M" or C == "L": xs.append(pts[0][0]); ys.append(pts[0][1])
            elif C == "Q": xs += extrema(cx, pts[0][0], pts[1][0]); ys += extrema(cy, pts[0][1], pts[1][1])
            elif C == "C": xs += extrema(cx, pts[0][0], pts[1][0], pts[2][0]); ys += extrema(cy, pts[0][1], pts[1][1], pts[2][1])
            for x, y in pts:
                X, Y = q(x), q(y); body.z(X - lx); body.z(Y - ly); lx, ly = X, Y
            if pts: cx, cy = pts[-1]
        box = tuple(int(round(v * BOX)) for v in (min(xs), min(ys), max(xs), max(ys))) if xs else None
        head = lambda: (o.v(n), o.b.extend(body.b))
        kids = None
    else:
        sub = Out(); sub.strings = o.strings; boxes = [node(c, m, sub) for c in e]; boxes = [b for b in boxes if b]
        box = (min(b[0] for b in boxes), min(b[1] for b in boxes), max(b[2] for b in boxes), max(b[3] for b in boxes)) if boxes else None
        head = lambda: (o.v(len(e)), o.b.extend(sub.b))
    # strings are numbered in the order of first use; the children were written first, so this node's own come after theirs
    o.s(tag); o.s(e.get("class") or ""); o.v(len(attrs))
    for k, v in attrs: o.s(k); o.s(v)
    for v in box or (0, 0, 0, 0): o.z(v)
    head()
    return box


def convert(job):
    src, dst = job
    root = ET.parse(src).getroot()
    vb = [float(x) for x in root.get("viewBox").split()]
    if vb[0] or vb[1]: raise ValueError("viewBox origin")
    o = Out(); node(root, ID, o)
    f = Out(); f.b += b"MBNP\x02"; f.v(int(root.get("data-page"))); f.v(SCALE); f.v(int(round(vb[2] * 100))); f.v(int(round(vb[3] * 100)))
    f.v(len(o.strings))
    for text in o.strings: t = text.encode(); f.v(len(t)); f.b += t
    f.b += o.b
    with open(dst, "wb") as w: w.write(f.b)
    return len(f.b)


if __name__ == "__main__":
    src, dst = sys.argv[1], sys.argv[2]
    first, last = (int(sys.argv[3]), int(sys.argv[4])) if len(sys.argv) > 4 else (1, 604)
    os.makedirs(dst, exist_ok=True)
    jobs = [(os.path.join(src, "%03d.svg" % p), os.path.join(dst, "%03d.mbn" % p)) for p in range(first, last + 1)]
    with Pool() as pool: sizes = pool.map(convert, jobs)
    print("pages: %d, %.1f MB" % (len(sizes), sum(sizes) / 1e6))
