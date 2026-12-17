// The page on a phone held upright, as the web app's fitPage() sets it: the printed page is shown without its side
// margins, which makes the writing bigger, and its lines, each kept exactly as printed, are set further apart to reach
// down the screen. Everything here is in page units; nothing of the ink is redrawn.
import 'dart:math' as math;
import 'dart:ui';

import 'page_data.dart';

class PageLayout {
  PageLayout(this.viewBox, this.moves, this.height, this.opensWithBanner);

  /// The part of the page that is shown, in page units.
  final Rect viewBox;

  /// How far down each moved element is drawn (a line, or a mark that belongs to another line), in page units.
  final Map<MNode, double> moves;

  /// The height of the drawing's frame on the screen, borders and padding included.
  final double height;

  /// A page that opens with a surah's banner drops the gold line above its text.
  final bool opensWithBanner;

  /// The page as printed, whole.
  static PageLayout printed(MushafPage page, double height) =>
      PageLayout(Rect.fromLTWH(0, 0, page.width, page.height), const {}, height, _opens(page, const {}));

  /// [artWidth] and [room] are the width and the greatest height of the drawing's frame, in screen points.
  static PageLayout fit(MushafPage page, double artWidth, double room) {
    Rect lineBox(MNode el) {
      final ws = el.byClass('word').map((w) => w.box).whereType<Rect>().toList();
      if (ws.isEmpty) return el.box ?? Rect.zero;
      return ws.reduce((a, b) => a.expandToInclude(b));
    }

    final lines = [
      for (final el in page.lines)
        if (el.box != null) _Line(el, int.tryParse(el['data-line'] ?? '') ?? 0, lineBox(el), el.box!)
    ].where((l) => l.b.width > 0).toList()
      ..sort((a, b) => a.n.compareTo(b.n));
    if (lines.isEmpty) return printed(page, room);
    final marks = <_Mark>[
      for (final n in page.root.all)
        if (n.box != null && n.box!.width > 0 && (n.cls == 'ayah-mark' || n.cls == 'division-mark' || (n.tag == 'path' && n.closest('sajdah-mark') != null))) _Mark(n, n.box!)
    ];
    final byEl = {for (final l in lines) l.el: l};
    final all = [for (final l in lines) l.whole, for (final m in marks) m.b];
    final x0 = all.map((b) => b.left).reduce(math.min), x1 = all.map((b) => b.right).reduce(math.max);
    final y0 = all.map((b) => b.top).reduce(math.min), y1 = all.map((b) => b.bottom).reduce(math.max);
    const padX = 3.5, padY = 5.0;
    final w = x1 - x0 + 2 * padX, s = artWidth / w; // screen points per page unit once the margins are trimmed
    final first = lines.first, last = lines.last, span = last.b.center.dy - first.b.center.dy;
    var h = y1 - y0 + 2 * padY, f = 1.0;
    // only a full page is spread; a short one (the Fatiha, the last pages) keeps its printed spacing
    if (lines.length >= 12 && span > 0 && h * s < room) {
      f = math.min(1.6, 1 + (room / s - h) / span);
      h += span * (f - 1);
    }
    final moves = <MNode, double>{};
    if (f > 1.002) {
      double dy(double cy) => (cy - first.b.center.dy) * (f - 1);
      for (final l in lines) {
        moves[l.el] = dy(l.b.center.dy);
      }
      final lh = span / math.max(1, lines.length - 1);
      // Every mark belongs to one line of writing: the one it overlaps, else the one just beneath it (an overline sits
      // above its words), else the nearest. A mark drawn inside another line is moved by the difference between the two.
      _Line lineFor(_Mark t) {
        double over(_Line x) => math.min(x.b.bottom, t.b.bottom) - math.max(x.b.top, t.b.top);
        final hit = lines.fold(first, (a, x) => over(x) > over(a) ? x : a);
        if (over(hit) > 0) return hit;
        final below = lines.where((x) => x.b.top >= t.b.bottom - 0.5).toList()..sort((a, b) => a.b.top.compareTo(b.b.top));
        if (below.isNotEmpty && below.first.b.top - t.b.bottom < 0.9 * lh) return below.first;
        return lines.fold(first, (a, x) => (x.b.center.dy - t.b.center.dy).abs() < (a.b.center.dy - t.b.center.dy).abs() ? x : a);
      }

      for (final t in marks) {
        final host = t.el.closest('line'), hl = host == null ? null : byEl[host];
        final d = dy(lineFor(t).b.center.dy) - (hl == null ? 0 : dy(hl.b.center.dy));
        if (d.abs() > 0.01) moves[t.el] = d;
      }
    }
    // A short page still takes the full height, its writing in the middle as printed, so the page number stands at the
    // foot in the same place on every page.
    var top = y0 - padY;
    if (h * s < room) {
      final extra = room / s - h;
      top -= extra / 2;
      h += extra;
    }
    return PageLayout(Rect.fromLTWH(x0 - padX, top, w, h), moves, math.min(room, h * s).roundToDouble(), _opens(page, moves));
  }

  static bool _opens(MushafPage page, Map<MNode, double> moves) {
    MNode? first;
    var top = double.infinity;
    for (final l in page.lines) {
      if (l.box == null) continue;
      final y = l.box!.top + (moves[l] ?? 0);
      if (y < top) {
        top = y;
        first = l;
      }
    }
    return first != null && first.byClass('surah-name').isNotEmpty;
  }
}

class _Line {
  _Line(this.el, this.n, this.b, this.whole);
  final MNode el;
  final int n;
  final Rect b, whole;
}

class _Mark {
  _Mark(this.el, this.b);
  final MNode el;
  final Rect b;
}
