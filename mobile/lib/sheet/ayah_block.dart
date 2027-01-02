// The ayah exactly as printed, at the head of its window (the web app's ayahBlock()): its ink is taken from the page
// line by line. Each line keeps the size it has in the mushaf and is centred in the block. A short ayah printed
// across two lines is shown on one when it fits.
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../mushaf/page_data.dart';
import '../mushaf/page_layout.dart' show markLine;
import '../mushaf/page_painter.dart' show MarkInk, PageMarks;
import '../ui/colors.dart';
import '../ui/on_point.dart';
import '../ui/start_box.dart';
import '../ui/themes.dart';

/// One strip of the block: the part of the page it shows, how wide it is in the block, and the ink it holds.
class AyahStrip {
  AyahStrip(this.view, this.share, this.fragments, this.mark);

  /// In page units.
  final Rect view;

  /// Its width, as a part of the block's inner width (1: all of it).
  final double share;
  final List<MNode> fragments;
  final MNode? mark;
}

class AyahInk {
  AyahInk._(this.strips, this.oneLine, this.words);
  final List<AyahStrip> strips;
  final bool oneLine;

  /// The ayah's words (a touch on the ink of one chooses it).
  final List<MNode> words;

  static final _made = Expando<Map<String, AyahInk?>>();

  /// The printed copy of [ayah] ("2:7") from [page]; nothing when the page holds none of it.
  static AyahInk? of(MushafPage page, String ayah) => (_made[page] ??= {}).putIfAbsent('$ayah ${wearing?.theme.key ?? ''}', () => _make(page, ayah));

  static AyahInk? _make(MushafPage page, String key) {
    final frags = page.root.byClass('ayah-fragment').where((f) => f['data-ayah-key'] == key).toList();
    final order = {for (var i = 0; i < frags.length; i++) frags[i]: i};
    frags.sort((a, b) {
      final d = (double.tryParse(a['data-fragment'] ?? '') ?? 0).compareTo(double.tryParse(b['data-fragment'] ?? '') ?? 0);
      return d != 0 ? d : order[a]! - order[b]!;
    });
    final content = page.content?.box;
    if (frags.isEmpty || content == null || content.width <= 0) return null;
    // One strip per printed line. Some pages carry one fragment per word, so fragments are gathered by line first.
    final rows = <(MNode, List<MNode>)>[];
    for (final f in frags) {
      final ln = f.closest('line') ?? f.parent ?? f;
      if (rows.isNotEmpty && identical(rows.last.$1, ln)) {
        rows.last.$2.add(f);
      } else {
        rows.add((ln, [f]));
      }
    }
    MNode? markOf() {
      for (final m in page.root.byClass('ayah-mark')) {
        if (m['data-ayah-key'] == key) return m;
      }
      return null;
    }

    // (the mark alone on the line after: a piece of its own)
    final end = markOf(), endLine = end == null ? null : markLine(page, end), apart = endLine != null && !identical(endLine, rows.last.$1) && rows.every((r) => r.$1.cls == 'line');
    if (apart) rows.add((endLine, [end!]));

    // (On a phone the web app takes the ink from a copy of the page as printed, which has none of the page's touch
    // bands: a line's piece is as high as its own ink, and it is the ink that is measured.)
    final geo = <_Geo>[];
    for (final (i, row) in rows.indexed) {
      Rect? all;
      void grow(MNode n) {
        for (final x in n.all) {
          if (x.path != null && x.box != null) all = all?.expandToInclude(x.box!) ?? x.box;
        }
        // (a theme's own mark may reach past the page's)
        if (n.cls == 'ayah-mark' && all != null) all = all!.expandToInclude(wearing?.inkOf(n) ?? all!);
      }

      row.$2.forEach(grow);
      final mk = i == rows.length - 1 && !apart ? end : null;
      if (mk != null) grow(mk);
      if (all == null) continue;
      geo.add(_Geo(row.$2, mk, all!, (all!.width) / content.width * 100));
    }
    if (geo.isEmpty) return null;
    // A short ayah printed across two lines (two or three words) is shown on one line when it fits: its pieces then
    // stand side by side, each cut to the same reach above and below the middle of its own line.
    final oneLine = geo.length > 1 && geo.length == rows.length && geo.fold(0.0, (n, g) => n + g.w) + 1.6 * (geo.length - 1) <= 92;
    final reach = oneLine ? geo.map((g) => g.all.height / 2).reduce(math.max) : 0.0;
    final strips = <AyahStrip>[];
    for (final g in geo) {
      final a = g.all, t = oneLine ? a.center.dy - reach : a.top, b = oneLine ? a.center.dy + reach : a.bottom;
      strips.add(AyahStrip(Rect.fromLTRB(a.left - 1, t - 1, a.right + 1, b + 1), math.min(1, a.width / content.width), g.fragments, g.mark));
    }
    return AyahInk._(strips, oneLine, [for (final f in frags) ...f.byClass('word').where((w) => w.box != null)]);
  }
}

class _Geo {
  _Geo(this.fragments, this.mark, this.all, this.w);
  final List<MNode> fragments;
  final MNode? mark;
  final Rect all;
  final double w;
}

class AyahBlock extends StatelessWidget {
  const AyahBlock({super.key, required this.ink, required this.colors, this.word, this.marks = PageMarks.none, this.onWord, this.maxHeight = double.infinity, this.maxWidth = 500});
  final AyahInk ink;
  final MobinColors colors;

  /// The word chosen ("2:7:3"), when the window is at the level of the word.
  final String? word;

  /// The printed copy wears the colours of the page on screen («تمييز الكلمات»: words, or the letters of tajweed).
  final PageMarks marks;

  /// A touch on a word of the block (only when the window is at the level of the word).
  final ValueChanged<MNode>? onWord;
  final double maxHeight;

  /// (in the window 500 at most; under «آية وتفسير» as wide as what is under it)
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final c = colors;
    return Semantics(
      image: true,
      label: onWord != null ? 'نص الآية برسم المصحف، المس كلمة لعرض محتواها' : 'نص الآية برسم المصحف',
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: maxHeight),
        child: SizedBox(
          width: double.infinity,
          child: StartBox(
            fill: c.paper,
            line: c.line,
            start: c.mark,
            startWidth: 3,
            radius: 10,
            padding: EdgeInsets.zero,
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: LayoutBuilder(
                builder: (context, box) {
                  final inner = box.maxWidth;
                  Widget strip(AyahStrip s) {
                    // (a browser keeps lengths in 64ths of a point, cut off: the strip's width first, then the height
                    // that width gives; what stands under the block counts from these)
                    final w = _cut(inner * s.share), size = Size(w, _cut(w * s.view.height / s.view.width));
                    // (and a browser draws each strip from a whole point of the window, down and across)
                    return OnPoint(
                      across: true,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapUp: onWord == null
                            ? null
                            : (d) {
                                final at = Offset(s.view.left + d.localPosition.dx / size.width * s.view.width, s.view.top + d.localPosition.dy / size.height * s.view.height);
                                for (final w in ink.words.reversed) {
                                  if (w.box!.inflate(1).contains(at) && s.fragments.any((f) => identical(w.closest('ayah-fragment'), f))) return onWord!(w);
                                }
                              },
                        child: CustomPaint(size: size, painter: _StripPainter(s, ink, c, word, marks)),
                      ),
                    );
                  }

                  if (ink.oneLine) {
                    // side by side, the first on the right
                    return Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      textDirection: TextDirection.rtl,
                      children: [
                        for (final (i, s) in ink.strips.indexed) ...[if (i > 0) SizedBox(width: _cut(inner * .016)), strip(s)],
                      ],
                    );
                  }
                  return Column(
                    children: [
                      for (final (i, s) in ink.strips.indexed) ...[if (i > 0) const SizedBox(height: 8), strip(s)],
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

double _cut(double v) => (v * 64).floorToDouble() / 64;

class _StripPainter extends CustomPainter {
  _StripPainter(this.strip, this.ink, this.colors, this.word, this.marks);
  final AyahStrip strip;
  final AyahInk ink;
  final MobinColors colors;
  final String? word;
  final PageMarks marks;
  final OrnArt? art = wearing;

  @override
  void paint(Canvas canvas, Size size) {
    final v = strip.view;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(size.width / v.width, size.height / v.height);
    canvas.translate(-v.left, -v.top);
    final black = Paint()..color = colors.ink, gold = Paint()..color = colors.mark, accent = Paint()..color = colors.accent;
    final inks = marks.isEmpty ? null : MarkInk(marks, colors);
    // (the word chosen is written in the accent colour; the printed copy has no band to shade under it)
    void draw(MNode n, Paint p, [Map<int, String>? tj, int? at]) {
      if (n.isWord) {
        final k = n['data-word-key'];
        if (k != null && k == word) {
          p = accent;
          tj = null;
        } else if (inks != null) {
          p = inks.word(k) ?? p;
          tj = inks.letters(k);
        }
      }
      if (tj != null) at = int.tryParse(n['data-at'] ?? '') ?? at;
      if (art != null && n.cls == 'ayah-mark') art!.drawMark(canvas, n, dark: colors.dark);
      if (n.path != null) {
        if (art != null && n['data-kind'] == 'ayah_mark_ornament') return;
        OrnArt.drawPath(art, canvas, n, n['data-kind'] == 'ayah_mark_ornament' ? gold : (inks?.letter(tj, at) ?? p));
        return;
      }
      for (final c in n.children) {
        draw(c, p, tj, at);
      }
    }

    for (final f in strip.fragments) {
      draw(f, black);
    }
    if (strip.mark != null) draw(strip.mark!, black);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StripPainter old) => old.strip != strip || old.colors != colors || old.word != word || !identical(old.marks, marks) || !identical(old.art, art);
}
