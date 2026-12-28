// Turning a page by hand (the web app's TURN: turnOpen, turnMove, turnEnd, foldSet). Ahmad, 28 Dec 2026, with pictures
// and a film of another mushaf app: «في وضع الكتاب أو في الوضع العادي أريد أن تظهر الصفحة المواجهة بدلا من هذا الفراغ،
// وحين الانتقال لصفحتين جديدتين يظهر فاصل كما في الصورة، انظر في الفيديو كيفية الانتقال».
//
// The mushaf lies open and the screen looks at one page of it (or at its two). To the facing page the screen only moves
// over ("side"). To a new pair of pages: in the ordinary look the pages move over with the book's edges between them
// ("gap"); with «شكل الكتاب» the leaf itself is folded over by the finger ("fold"), the page on its back showing and the
// next page under it, and the screen then moves to the page on its back.
//
// The pages beside the one shown are the app's own page widgets, each behind a repaint boundary: while a finger moves,
// only where they stand and how they are cut changes, and no page is drawn again.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

enum TurnKind { side, gap, fold }

/// One side of a turn that moves the pages over: its way (1 on, -1 back), the pages that come from it, how far they
/// stand from the pages shown, and whether the book's edges show between ([TurnKind.gap]) or the spine's line.
class TurnSide {
  TurnSide(this.dir, this.kind, this.pages, this.off, {this.framed = false});
  final int dir;
  final TurnKind kind;
  final List<int> pages;
  final double off;

  /// The book's edges stand between ([BookGap]).
  final bool framed;

  /// Where its pages stand when the pages shown have not moved: later pages lie to the left.
  double get at => dir > 0 ? -off : off;
}

class Turn extends ChangeNotifier {
  Turn.slide(this.dir, this.sides) : kind = TurnKind.gap, leaf = Rect.zero, backBox = RRect.zero, backAt = Offset.zero, under = 0, back = 0, y = 1, from = 0, shift = 0, radius = 0, scroll = 0;
  Turn.fold(
    this.dir, {
    required this.leaf,
    required this.backBox,
    required Offset backSlot,
    required this.under,
    required this.back,
    required this.y,
    required this.from,
    required this.radius,
    this.scroll = 0,
  }) : kind = TurnKind.fold,
       sides = const [],
       backAt = backSlot + Offset(backBox.left, backBox.top),
       shift = (leaf.left - backSlot.dx - backBox.left + dir * leaf.width).abs();

  /// The way the turn began to (pages that move over may still be let go the other way).
  final int dir;
  final TurnKind kind;
  final List<TurnSide> sides;

  TurnSide? side(int dir) {
    for (final s in sides) {
      if (s.dir == dir) return s;
    }
    return null;
  }

  // ---- a leaf folded over ----
  /// The leaf lifted, over the stage; the page under it lies in the same place.
  final Rect leaf;

  /// The leaf of the page on its back, inside that page's own box; where it lies over the stage when it is the one
  /// shown; and the two pages' numbers.
  final RRect backBox;
  final Offset backAt;
  final int under, back;

  /// The height the finger holds the leaf at, from the leaf's top; how far in from its outer edge the finger came down.
  final double y, from;

  /// How far the screen moves to the page on the leaf's back once it is over (nothing with two pages: it lands in sight).
  final double shift;

  /// The leaf's outer corners.
  final double radius;

  /// How far down the stage was read when the leaf rose (a phone held sideways).
  final double scroll;

  /// Going over or lying down again by itself: the finger is no longer followed.
  bool ending = false;

  bool get fwd => dir > 0;

  /// How far the point of the outer edge the finger holds has been carried over, and how the fold leans.
  double px = 0, lean = 0;

  /// How far the whole scene has moved: to the page on the leaf's back, and back up to the stage's top.
  Offset track = Offset.zero;

  double get _c => math.min(leaf.width, px / 2);

  /// The fold: a point of it and the way across it toward the spine, both in the leaf's own place.
  Offset get mid => Offset(fwd ? _c : leaf.width - _c, y);
  Offset get across {
    final len = math.sqrt(1 + lean * lean);
    return Offset((fwd ? 1 : -1) / len, -lean / len);
  }

  /// The point of the outer edge the finger holds, (0, y), is carried to (px, y): the fold crosses that height at px/2,
  /// leaning by [t]. It never crosses the spine, where the leaf is bound.
  void fold(double px, double t) {
    final w = leaf.width, h = leaf.height, c = math.min(w, px / 2);
    this.px = px;
    lean = t.clamp(-(w - c) / y, (w - c) / (h - y));
    notifyListeners();
  }

  void moveTo(Offset to) {
    track = to;
    notifyListeners();
  }

  /// The finger at [dx], [dy] from where it came down: the leaf's edge comes to it in the first part of its way and stays
  /// under it. Held low or high on the page the leaf leans from that corner; in the middle it folds straight; and it
  /// leans with the finger as it goes up or down.
  void follow(double dx, double dy) {
    final w = leaf.width, d = math.max(0.0, dx * dir), q = math.min(1.0, d / 130);
    final p = math.min(1.9 * w, d + from * (1 - (1 - q) * (1 - q)));
    final l = (y / leaf.height - 0.5) * 0.95 * math.min(1.0, p / (0.4 * w)) - (dy / math.max(p, 90.0)) * 0.6 * q;
    fold(p, l.clamp(-0.8, 0.8));
  }

  /// A point of the leaf's back carried over the fold, in the leaf's own place.
  Offset over(Offset p) {
    final n = across, k = 2 * (n.dx * mid.dx + n.dy * mid.dy), d = p.dx * n.dx + p.dy * n.dy;
    return Offset(p.dx - 2 * d * n.dx + k * n.dx, p.dy - 2 * d * n.dy + k * n.dy);
  }

  /// Carries the page on the leaf's back from where it lies to the leaf folded over: the page is the leaf seen from
  /// behind (x to width less x), then carried over the fold.
  Matrix4 get backMatrix {
    final n = across, m = mid, k = 2 * (n.dx * m.dx + n.dy * m.dy), w = leaf.width;
    final a = 1 - 2 * n.dx * n.dx, b = -2 * n.dx * n.dy, d = 1 - 2 * n.dy * n.dy;
    // over · flip: x' = a(w − x) + b y + k nx ; y' = b(w − x) + d y + k ny
    final tx = leaf.left + a * w + k * n.dx - (-a * backAt.dx + b * backAt.dy), ty = leaf.top + b * w + k * n.dy - (-b * backAt.dx + d * backAt.dy);
    return Matrix4(-a, -b, 0, 0, b, d, 0, 0, 0, 0, 1, 0, tx, ty, 0, 1);
  }

  /// The leaf's outline in its own place (round at its outer corners), and folded over.
  Path get _outline {
    final r = Radius.circular(radius), w = leaf.width, h = leaf.height;
    return Path()..addRRect(fwd ? RRect.fromLTRBAndCorners(0, 0, w, h, topLeft: r, bottomLeft: r) : RRect.fromLTRBAndCorners(0, 0, w, h, topRight: r, bottomRight: r));
  }

  RRect get leafBox {
    final r = Radius.circular(radius);
    return fwd ? RRect.fromRectAndCorners(leaf, topLeft: r, bottomLeft: r) : RRect.fromRectAndCorners(leaf, topRight: r, bottomRight: r);
  }

  Path get overOutline {
    final n = across, m = mid, k = 2 * (n.dx * m.dx + n.dy * m.dy);
    final a = 1 - 2 * n.dx * n.dx, b = -2 * n.dx * n.dy, d = 1 - 2 * n.dy * n.dy;
    return _outline.transform(Matrix4(a, b, 0, 0, b, d, 0, 0, 0, 0, 1, 0, leaf.left + k * n.dx, leaf.top + k * n.dy, 0, 1).storage);
  }

  /// The frame that stands on the fold: its first axis across it toward the spine.
  Matrix4 get onFold {
    final n = across, m = mid;
    return Matrix4(n.dx, n.dy, 0, 0, -n.dy, n.dx, 0, 0, 0, 0, 1, 0, leaf.left + m.dx, leaf.top + m.dy, 0, 1);
  }
}

/// What lies on the spine's side of the fold: the part of the leaf not yet lifted, and the part of its back that has come
/// down over it. [live] cuts the pages shown, from outside their own move: the fold moves with the scene.
class FoldCut extends CustomClipper<Path> {
  FoldCut(this.turn, {this.live = false}) : super(reclip: turn);
  final Turn turn;
  final bool live;

  @override
  Path getClip(Size size) {
    final t = turn, n = t.across, m = t.leaf.topLeft + t.mid + (live ? t.track : Offset.zero), along = Offset(-n.dy, n.dx);
    final far = 4 * (size.width + size.height + t.leaf.width + t.leaf.height);
    final a = m + along * far, b = m - along * far;
    return Path()..addPolygon([a, b, b + n * far, a + n * far], true);
  }

  @override
  bool shouldReclip(FoldCut old) => old.turn != turn || old.live != live;
}

/// Cuts the page on the leaf's back to the leaf itself: the edges of the leaves under it stay on the table.
class LeafCut extends CustomClipper<RRect> {
  LeafCut(this.box);
  final RRect box;
  @override
  RRect getClip(Size size) => box;
  @override
  bool shouldReclip(LeafCut old) => old.box != box;
}

/// The shade the lifted leaf casts on the page under it, beside the fold.
class FoldCast extends CustomPainter {
  FoldCast(this.turn) : super(repaint: turn);
  final Turn turn;

  @override
  void paint(Canvas canvas, Size size) {
    final t = turn, w = t.leaf.width, on = math.min(t.px / 40, (2 * w - t.px) / (w * 0.5)).clamp(0.0, 1.0);
    if (on <= 0) return;
    final d = 2 * (w + t.leaf.height);
    canvas
      ..save()
      ..clipRRect(t.leafBox)
      ..transform(t.onFold.storage)
      ..drawRect(
        Rect.fromLTRB(-80, -d / 2, 0, d / 2),
        Paint()
          ..shader = ui.Gradient.linear(Offset.zero, const Offset(-80, 0), [Color.fromRGBO(0, 0, 0, .42 * on), Color.fromRGBO(0, 0, 0, .14 * on), const Color(0x00000000)], const [0, .4, 1]),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(FoldCast old) => old.turn != turn;
}

/// Under the leaf's back: its shade on the page it comes down over, and a hair of the leaves' edge round it.
class FoldGlow extends CustomPainter {
  FoldGlow(this.turn, this.edge) : super(repaint: turn);
  final Turn turn;
  final Color edge;

  @override
  void paint(Canvas canvas, Size size) {
    if (turn.px <= 0.5) return;
    final shape = turn.overOutline;
    canvas
      ..drawPath(
        shape,
        Paint()
          ..color = const Color.fromRGBO(0, 0, 0, .42)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      )
      ..drawPath(
        shape,
        Paint()
          ..color = edge
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
  }

  @override
  bool shouldRepaint(FoldGlow old) => old.turn != turn || old.edge != edge;
}

/// On the leaf's back: it rounds away from the fold, dark at the fold, lit a little further, then flat.
class FoldCurl extends CustomPainter {
  FoldCurl(this.turn) : super(repaint: turn);
  final Turn turn;

  @override
  void paint(Canvas canvas, Size size) {
    final t = turn, w = t.leaf.width, on = ((2 * w - t.px) / (w * 0.7)).clamp(0.0, 1.0);
    if (on <= 0 || t.px <= 0.5) return;
    final wide = math.min(w, t.px / 2).clamp(12.0, 150.0), d = 2 * (w + t.leaf.height);
    canvas
      ..save()
      ..clipPath(t.overOutline)
      ..transform(t.onFold.storage)
      ..drawRect(
        Rect.fromLTRB(0, -d / 2, wide, d / 2),
        Paint()
          ..shader = ui.Gradient.linear(
            Offset.zero,
            Offset(wide, 0),
            [Color.fromRGBO(0, 0, 0, .34 * on), Color.fromRGBO(0, 0, 0, .10 * on), Color.fromRGBO(255, 255, 255, .16 * on), Color.fromRGBO(0, 0, 0, .05 * on), const Color(0x00000000)],
            const [0, .16, .34, .62, 1],
          ),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(FoldCurl old) => old.turn != turn;
}

/// Between two pairs of pages in the ordinary look: the table, with the edges of the leaves on both its sides.
class BookGap extends StatelessWidget {
  const BookGap({super.key, required this.table, required this.paper, required this.edge, required this.under});
  final Color table, paper, edge, under;
  static const width = 64.0;

  @override
  Widget build(BuildContext context) {
    Widget stub(bool left) => Positioned(
      top: 0,
      bottom: 0,
      left: left ? 0 : null,
      right: left ? null : 0,
      width: 10,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: paper,
          borderRadius: left ? const BorderRadius.horizontal(right: Radius.circular(9)) : const BorderRadius.horizontal(left: Radius.circular(9)),
          boxShadow: [
            BoxShadow(color: const Color.fromRGBO(0, 0, 0, .28), offset: Offset(left ? 12 : -12, 0), blurRadius: 7),
            for (final x in const [9.0, 8.0, 6.0, 5.0, 3.0, 2.0]) BoxShadow(color: x % 3 == 0 ? edge : under, offset: Offset(left ? x : -x, 0)),
          ],
        ),
      ),
    );
    return ClipRect(
      child: ColoredBox(
        color: table,
        child: Stack(children: [stub(true), stub(false)]),
      ),
    );
  }
}

/// Between the two pages of one pair: the line where they meet.
class SpineLine extends StatelessWidget {
  const SpineLine({super.key});
  static const width = 20.0;

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        colors: [Color(0x00000000), Color.fromRGBO(0, 0, 0, .13), Color.fromRGBO(0, 0, 0, .45), Color.fromRGBO(0, 0, 0, .45), Color.fromRGBO(0, 0, 0, .13), Color(0x00000000)],
        stops: [0, .46, .48, .52, .54, 1],
      ),
    ),
  );
}
