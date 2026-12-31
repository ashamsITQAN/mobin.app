// The page on a phone held upright, as the web app's fitPage() sets it: the printed page is shown without its side
// margins, which makes the writing bigger, and its lines, each kept exactly as printed, are set further apart to reach
// down the screen. Everything here is in page units; nothing of the ink is redrawn.
import 'dart:math' as math;
import 'dart:ui';

import 'page_data.dart';

/// Where an element of the page is set again: drawn [k] times its size, then moved by [dx], [dy] (page units).
class Shift {
  const Shift(this.k, this.dx, this.dy);
  final double k, dx, dy;
  Rect of(Rect r) => Rect.fromLTRB(r.left * k + dx, r.top * k + dy, r.right * k + dx, r.bottom * k + dy);
}

class PageLayout {
  PageLayout(this.viewBox, this.moves, this.height, this.opensWithBanner, {this.shifts = const {}, this.hidden = const {}, this.rows, this.content});

  /// The part of the page that is shown, in page units.
  final Rect viewBox;

  /// How far down each moved element is drawn (a line, or a mark that belongs to another line), in page units.
  final Map<MNode, double> moves;

  /// The height of the drawing's frame on the screen, borders and padding included.
  final double height;

  /// A page that opens with a surah's banner drops the gold line above its text.
  final bool opensWithBanner;

  /// The page's words set again in bigger lines («تكبير وتصغير النص», [flowLayout]): where each element moved, what
  /// is not drawn (a prostration's rule over its words, which cannot follow them), the rows of words as they now
  /// stand, and the box of the writing where it now lies.
  final Map<MNode, Shift> shifts;
  final Set<MNode> hidden;
  final List<List<MNode>>? rows;
  final Rect? content;

  /// A node's ink where the layout has put it.
  Rect placed(MNode n, [Rect? box]) {
    var r = box ?? n.box!;
    var dy = 0.0;
    for (MNode? a = n; a != null; a = a.parent) {
      dy += moves[a] ?? 0;
      final s = shifts[a];
      if (s != null) r = s.of(r);
    }
    return dy == 0 ? r : r.shift(Offset(0, dy));
  }

  /// The page as printed, whole.
  static PageLayout printed(MushafPage page, double height) => PageLayout(Rect.fromLTWH(0, 0, page.width, page.height), const {}, height, (_measures[page] ??= _Measure(page)).opens(const {}));

  /// [artWidth] and [room] are the width and the height of the drawing's frame, in screen points. (Asked for at every
  /// step while the page's room opens or closes, so what does not depend on the room is measured once: [_Measure].)
  static PageLayout fit(MushafPage page, double artWidth, double room) {
    final m = _measures[page] ??= _Measure(page);
    if (m.lines.isEmpty) return printed(page, room);
    const padX = 3.5, padY = 5.0;
    final w = m.x1 - m.x0 + 2 * padX, s = artWidth / w; // screen points per page unit once the margins are trimmed
    final first = m.lines.first, span = m.span;
    var h = m.y1 - m.y0 + 2 * padY, f = 1.0;
    // only a full page is spread; a short one (the Fatiha, the last pages) keeps its printed spacing
    if (m.lines.length >= 12 && span > 0 && h * s < room) {
      f = math.min(1.6, 1 + (room / s - h) / span);
      h += span * (f - 1);
    }
    final moves = <MNode, double>{};
    if (f > 1.002) {
      double dy(double cy) => (cy - first.b.center.dy) * (f - 1);
      for (final l in m.lines) {
        moves[l.el] = dy(l.b.center.dy);
      }
      // a mark drawn inside another line than its own is moved by the difference between the two
      for (final t in m.marks) {
        final d = dy(t.line.b.center.dy) - (t.host == null ? 0 : dy(t.host!.b.center.dy));
        if (d.abs() > 0.01) moves[t.el] = d;
      }
    }
    // A short page still takes the full height, its writing in the middle as printed, so the page number stands at the
    // foot in the same place on every page.
    var top = m.y0 - padY;
    if (h * s < room) {
      final extra = room / s - h;
      top -= extra / 2;
      h += extra;
    }
    // (the frame is as high as its room, to the last fraction: whoever gives the room rounds it, once, for the screen
    // at rest. Rounded here at every step of a change, the foot of the page would tremble by half a point.)
    return PageLayout(Rect.fromLTWH(m.x0 - padX, top, w, h), moves, math.min(room, h * s), m.opens(moves));
  }

  static final _measures = Expando<_Measure>();
}

/// The line of writing the end mark of an ayah stands level with: the 1405 print draws some of them at the head of the line after
/// the ayah's last words (Ahmad, 31 Dec 2026: «الأسطر متباعدة جدا بالطول»; the web app's markLine).
MNode? markLine(MushafPage page, MNode mark) {
  MNode? best;
  var far = double.infinity;
  if (mark.box == null) return null;
  for (final l in page.root.byClass('line')) {
    Rect? band;
    for (final w in l.byClass('word')) {
      if (w.box != null) band = band?.expandToInclude(w.box!) ?? w.box;
    }
    if (band == null) continue;
    final d = (band.center.dy - mark.box!.center.dy).abs();
    if (d < far) {
      far = d;
      best = l;
    }
  }
  return best;
}

/// What the fitting needs of a page and never changes: its lines of writing in order, the marks that go with them, and
/// the box of all its ink.
class _Measure {
  _Measure(MushafPage page) {
    Rect lineBox(MNode el) {
      final ws = el.byClass('word').map((w) => w.box).whereType<Rect>().toList();
      if (ws.isEmpty) return el.box ?? Rect.zero;
      return ws.reduce((a, b) => a.expandToInclude(b));
    }

    lines = [
      for (final el in page.lines)
        if (el.box != null) _Line(el, int.tryParse(el['data-line'] ?? '') ?? 0, lineBox(el), el.box!, el.byClass('surah-name').isNotEmpty),
    ].where((l) => l.b.width > 0).toList()..sort((a, b) => a.n.compareTo(b.n));
    final byEl = {for (final l in lines) l.el: l};
    _others = [
      for (final l in page.lines)
        if (l.box != null && !byEl.containsKey(l)) _Line(l, 0, l.box!, l.box!, l.byClass('surah-name').isNotEmpty),
    ];
    if (lines.isEmpty) return;
    final first = lines.first;
    span = lines.last.b.center.dy - first.b.center.dy;
    final lh = span / math.max(1, lines.length - 1);
    // Every mark belongs to one line of writing: the one it overlaps, else the one just beneath it (an overline sits
    // above its words), else the nearest.
    _Line lineFor(Rect t) {
      double over(_Line x) => math.min(x.b.bottom, t.bottom) - math.max(x.b.top, t.top);
      final hit = lines.fold(first, (a, x) => over(x) > over(a) ? x : a);
      if (over(hit) > 0) return hit;
      final below = lines.where((x) => x.b.top >= t.bottom - 0.5).toList()..sort((a, b) => a.b.top.compareTo(b.b.top));
      if (below.isNotEmpty && below.first.b.top - t.bottom < 0.9 * lh) return below.first;
      return lines.fold(first, (a, x) => (x.b.center.dy - t.center.dy).abs() < (a.b.center.dy - t.center.dy).abs() ? x : a);
    }

    marks = [
      for (final n in page.root.all)
        if (n.box != null && n.box!.width > 0 && (n.cls == 'ayah-mark' || n.cls == 'division-mark' || (n.tag == 'path' && n.closest('sajdah-mark') != null)))
          _Mark(n, n.box!, lineFor(n.box!), byEl[n.closest('line')]),
    ];
    final all = [for (final l in lines) l.whole, for (final m in marks) m.b];
    x0 = all.map((b) => b.left).reduce(math.min);
    x1 = all.map((b) => b.right).reduce(math.max);
    y0 = all.map((b) => b.top).reduce(math.min);
    y1 = all.map((b) => b.bottom).reduce(math.max);
  }

  late final List<_Line> lines;
  List<_Mark> marks = const [];
  late final List<_Line> _others; // lines with no ink of words in them
  double x0 = 0, x1 = 0, y0 = 0, y1 = 0, span = 0;

  /// A page that opens with a surah's banner: its topmost line, once the lines are moved, holds a surah's name.
  bool opens(Map<MNode, double> moves) {
    _Line? first;
    var top = double.infinity;
    for (final l in lines.followedBy(_others)) {
      final y = l.whole.top + (moves[l.el] ?? 0);
      if (y < top) {
        top = y;
        first = l;
      }
    }
    return first != null && first.banner;
  }
}

class _Line {
  _Line(this.el, this.n, this.b, this.whole, this.banner);
  final MNode el;
  final int n;
  final Rect b, whole;
  final bool banner; // a surah's name is written on it
}

class _Mark {
  _Mark(this.el, this.b, this.line, this.host);
  final MNode el;
  final Rect b;
  final _Line line; // the line of writing it belongs to
  final _Line? host; // the line it is drawn inside
}
