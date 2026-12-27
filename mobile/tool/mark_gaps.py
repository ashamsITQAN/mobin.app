#!/usr/bin/env python3
"""assets/data/mark-gaps.json: where the line under a word of a recurring phrase is broken.

The web app underlines those words (17px Amiri Bold; `text-decoration-thickness:1px; text-underline-offset:5px`). A
browser draws that line one point thick from 5 to 6 points under the letters' line, and leaves it out round every
letter or sign that crosses it: for each drawn shape of the word (a letter, a sign under it) it asks Skia how far left
and right the shape's outline reaches between two levels, which for a line one point thick are both its middle
(Blink's PaintDecorationUnderOrOverLine takes half a point off each side "to ignore intersects less than 0.5px"), and
clears from a point before the one to a point after the other. The app has no way to ask its engine where a word's
shapes are, so this is worked out here, with the same shaping library a browser uses (HarfBuzz) on the same face, for
every word of the mushaf as data/search.json writes it, and kept in a file the app carries:

  {"size": 17, "top": 5.5, "bottom": 5.5, "words": {"<word>": [from, to, from, to, ...]}}

from/to: a shape's reach, in points at that size from the left end of the word (words that cross nowhere are left
out; the point before and after is added by the app).

Held against Chrome's picture of the window (390 x 844 at 2 points of the screen to one): the lines and their breaks
fall on the same points of the screen where the row's line of letters stands on a whole point; where a browser has
moved a row's letters to a whole point by a fraction, its level is off the middle by that fraction (5.9 for 5.5 was
seen) and a break's end may differ by one point of the screen. Not followed: it changes from phone to phone.

Run again when data/search.json changes (a word not in the file gets an unbroken line).
Needs: pip install fonttools uharfbuzz.   Usage: mark_gaps.py <Amiri-Bold.ttf> <search.json> <mark-gaps.json>
"""
import json, re, sys
import uharfbuzz as hb
from fontTools.misc.bezierTools import solveQuadratic, solveCubic
from fontTools.pens.basePen import BasePen
from fontTools.ttLib import TTFont

SIZE, TOP, BOTTOM = 17, 5.5, 5.5
PAUSE = re.compile(r"( [\u06D6-\u06DC])+$")


class Within(BasePen):
    """How far left and right an outline reaches between the levels lo and hi, as Skia reckons it for a browser
    (calculate_path_gap): where its lines and curves cross either level, and its points that lie between the two."""
    def __init__(self, glyphs, lo, hi):
        super().__init__(glyphs); self.lo, self.hi = lo, hi; self.xs = []; self.at = self.start = None

    def _moveTo(self, p): self.at = self.start = p

    def _points(self, *pts): self.xs += [x for x, y in pts if self.lo < y < self.hi]

    def _line(self, a, b):
        (x0, y0), (x1, y1) = a, b
        for level in (self.lo, self.hi):
            if y0 != y1 and 0 <= (level - y0) / (y1 - y0) < 1: self.xs.append(x0 + (level - y0) / (y1 - y0) * (x1 - x0))
        self._points(a, b)

    def _lineTo(self, p): self._line(self.at, p); self.at = p

    def _qCurveToOne(self, c, p):
        (x0, y0), (x1, y1), (x2, y2) = self.at, c, p
        if min(y0, y1, y2) <= self.hi and max(y0, y1, y2) >= self.lo:
            for level in (self.lo, self.hi):
                for t in solveQuadratic(y0 - 2 * y1 + y2, 2 * (y1 - y0), y0 - level):
                    if 0 <= t <= 1: self.xs.append((1 - t) ** 2 * x0 + 2 * (1 - t) * t * x1 + t * t * x2)
            self._points(self.at, c, p)
        self.at = p

    def _curveToOne(self, c1, c2, p):
        (x0, y0), (x1, y1), (x2, y2), (x3, y3) = self.at, c1, c2, p
        if min(y0, y1, y2, y3) <= self.hi and max(y0, y1, y2, y3) >= self.lo:
            for level in (self.lo, self.hi):
                for t in solveCubic(-y0 + 3 * y1 - 3 * y2 + y3, 3 * y0 - 6 * y1 + 3 * y2, -3 * y0 + 3 * y1, y0 - level):
                    if 0 <= t <= 1: self.xs.append((1 - t) ** 3 * x0 + 3 * (1 - t) ** 2 * t * x1 + 3 * (1 - t) * t * t * x2 + t ** 3 * x3)
            self._points(self.at, c1, c2, p)
        self.at = p

    def _closePath(self):
        if self.at != self.start: self._line(self.at, self.start)
        self.at = self.start

    _endPath = _closePath


def main(face_path, words_path, out_path):
    tt = TTFont(face_path); glyphs = tt.getGlyphSet(); upem = tt["head"].unitsPerEm
    font = hb.Font(hb.Face(hb.Blob.from_file_path(face_path)))
    hi, lo = -TOP * upem / SIZE, -BOTTOM * upem / SIZE; px = SIZE / upem
    words = sorted({PAUSE.sub("", w) for row in json.load(open(words_path, encoding="utf-8")) for w in row[3]})
    out = {}
    for word in words:
        buf = hb.Buffer(); buf.add_str(word); buf.direction = "rtl"; buf.script = "Arab"; buf.language = "ar"
        hb.shape(font, buf)
        x = 0; gaps = []
        for info, pos in zip(buf.glyph_infos, buf.glyph_positions):   # in the order they stand, from the left
            pen = Within(glyphs, lo - pos.y_offset, hi - pos.y_offset)
            glyphs[tt.getGlyphName(info.codepoint)].draw(pen)
            if pen.xs: gaps += [round((x + pos.x_offset + min(pen.xs)) * px, 2), round((x + pos.x_offset + max(pen.xs)) * px, 2)]
            x += pos.x_advance
        if gaps: out[word] = gaps
    with open(out_path, "w", encoding="utf-8") as f:
        json.dump({"size": SIZE, "top": TOP, "bottom": BOTTOM, "words": out}, f, ensure_ascii=False, separators=(",", ":"))
    print("words: %d, with crossings: %d" % (len(words), len(out)))


if __name__ == "__main__":
    main(*sys.argv[1:4])
