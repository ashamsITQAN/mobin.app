// Rounds of tips (the web app's tour()): each step rings one thing on the screen and says in a few words what it is
// for. A step names what it rings by the key of its widget (a ValueKey of that name); a step whose widget is not on
// the screen is left out.
//
// The device keeps the last update it saw of each round: by itself a round shows only steps added after that, marked
// «جديد:»; a new reader's first meeting with a round only takes it as seen (Ahmad, 14 Dec 2026: tips come when the
// reader asks for them, by a «؟»). [Tours.start] with again shows the whole round whatever was seen.
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../data/store.dart';
import 'colors.dart';
import 'exact_text.dart';
import 'window.dart';

class TourStep {
  const TourStep(this.spot, this.text, [this.since = 1]);

  /// The ValueKey of the widget it rings.
  final String spot;
  final String text;

  /// The update that brought it.
  final int since;
}

/// The widget keyed [spot], if it is shown (the first such widget that is); [spot] may name others after «|», tried
/// in turn.
Element? spotOf(String spot) {
  if (spot.contains('|')) {
    for (final s in spot.split('|')) {
      final e = spotOf(s);
      if (e != null) return e;
    }
    return null;
  }
  final want = ValueKey(spot);
  Element? found;
  void visit(Element e) {
    if (found != null) return;
    if (e.widget.key == want && spotRect(e) != null) {
      found = e;
      return;
    }
    e.visitChildren(visit);
  }

  final root = WidgetsBinding.instance.rootElement;
  if (root != null) visit(root);
  return found;
}

/// The widget's box on the screen, or null when it is not drawn there.
Rect? spotRect(Element e) {
  final box = e.renderObject;
  if (box is! RenderBox || !box.attached || !box.hasSize || box.size.isEmpty) return null;
  // (not drawn: under an Offstage, or wholly transparent)
  for (RenderObject? a = box; a != null; a = a.parent) {
    if (a is RenderOffstage && a.offstage || a is RenderOpacity && a.opacity == 0 || a is RenderAnimatedOpacity && a.opacity.value == 0) return null;
  }
  final r = MatrixUtils.transformRect(box.getTransformTo(null), Offset.zero & box.size);
  final view = WidgetsBinding.instance.platformDispatcher.implicitView;
  final screen = view == null ? r : Offset.zero & (view.physicalSize / view.devicePixelRatio);
  return r.overlaps(screen) ? r : null;
}

class Tours extends ChangeNotifier {
  Tours(this.store);
  final Store store;

  /// The round on the screen, and its step.
  List<TourStep>? steps;
  int at = 0;

  /// The reader asked for a round that opens a little later (the app's round, the recitation bar's): it is shown
  /// whole, as if by a «؟».
  bool asked = false;

  bool get on => steps != null;

  /// web tour(key, steps, again)
  void start(String key, List<TourStep> round, {bool again = false}) {
    final seen = int.tryParse(store.get(key, '0')) ?? 0, top = round.map((s) => s.since).fold(1, math.max);
    if (!again && !asked && seen == 0) {
      store.set(key, '$top'); // (taken as seen: only what is added later comes by itself, as «جديد»)
      return;
    }
    if (on) return;
    if (!again && !asked && seen >= top) return;
    var shown = round;
    if (seen > 0 && !again && !asked) shown = [for (final s in round.where((s) => s.since > seen)) TourStep(s.spot, 'جديد: ${s.text}', s.since)];
    shown = shown.where((s) => spotOf(s.spot) != null).toList();
    if (shown.isEmpty) return;
    store.set(key, '$top');
    asked = false;
    steps = shown;
    at = 0;
    notifyListeners();
  }

  void next() {
    if (steps == null) return;
    if (++at >= steps!.length) return end();
    notifyListeners();
  }

  void end() {
    steps = null;
    notifyListeners();
  }
}

/// The round on the screen (#tour): the screen darkened but for a ring round the step's widget, and a card with the
/// words, «١ من ٣», «تخطٍّ» and «التالي» (or «تم» on the last). Nothing under it answers a touch meanwhile.
class TourLayer extends StatefulWidget {
  const TourLayer({super.key, required this.tours, required this.colors});
  final Tours tours;
  final MobinColors colors;

  @override
  State<TourLayer> createState() => _TourLayerState();
}

class _TourLayerState extends State<TourLayer> with WidgetsBindingObserver {
  Rect? _ring;
  int _asked = -1;
  List<TourStep>? _of;

  @override
  void initState() {
    super.initState();
    widget.tours.addListener(_moved);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    widget.tours.removeListener(_moved);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeMetrics() => _moved(); // (the screen turned: the ring goes where the widget is now)

  void _moved() {
    final t = widget.tours;
    if (!t.on) {
      setState(() => _ring = null);
      return;
    }
    final step = t.steps![t.at], first = spotOf(step.spot);
    if (first == null) return setState(() {});
    // (brought into sight within what scrolls round it, by as little as it takes: scrollIntoView({block: "nearest"}))
    final scroll = Scrollable.maybeOf(first);
    if (scroll != null) {
      final view = scroll.context.findRenderObject(), r = spotRect(first);
      if (view is RenderBox && r != null) {
        final v = MatrixUtils.transformRect(view.getTransformTo(null), Offset.zero & view.size);
        if (r.top < v.top) Scrollable.ensureVisible(first, alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart);
        if (r.bottom > v.bottom) Scrollable.ensureVisible(first, alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd);
      }
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !t.on) return;
      final e = spotOf(t.steps![t.at].spot), r = e == null ? null : spotRect(e), me = context.findRenderObject();
      setState(() {
        // (measured on the screen; the layer may stand lower than the screen's top, under the phone's status bar)
        _ring = r == null || me is! RenderBox || !me.hasSize ? r : Rect.fromPoints(me.globalToLocal(r.topLeft), me.globalToLocal(r.bottomRight));
        _asked = t.at;
        _of = t.steps;
      });
    });
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.tours, c = widget.colors;
    if (!t.on || _ring == null || _asked != t.at || !identical(_of, t.steps)) {
      // (until the step's widget is measured, the screen is held all the same)
      return Positioned.fill(child: t.on ? const AbsorbPointer() : const IgnorePointer());
    }
    final me = context.findRenderObject(), screen = me is RenderBox && me.hasSize ? me.size : MediaQuery.sizeOf(context);
    final r = _ring!, top = math.max(2.0, r.top - 4), left = math.max(2.0, r.left - 4);
    final ring = Rect.fromLTWH(left, top, math.min(screen.width - 4 - left, r.width + 8), math.min(screen.height - 4 - top, r.height + 8));
    final step = t.steps![t.at], last = t.at == t.steps!.length - 1;
    final ui = TextStyle(fontFamily: windowFace, color: c.ink, fontWeight: FontWeight.w400);
    final card = Container(
      key: const ValueKey('tour-box'),
      width: math.min(300, screen.width - 24),
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
      decoration: BoxDecoration(
        color: c.panel,
        border: Border.all(color: c.line),
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [BoxShadow(color: Color.fromRGBO(0, 0, 0, .35), offset: Offset(0, 8), blurRadius: 23.38)],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ExactText(step.text, key: const ValueKey('tour-text'), style: ui.copyWith(fontSize: 15), lineHeight: 25.5),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ExactText(
                  '${ar(t.at + 1)} من ${ar(t.steps!.length)}',
                  key: const ValueKey('tour-n'),
                  style: ui.copyWith(fontSize: 13, color: c.muted),
                  lineHeight: 22.1,
                ),
              ),
              const SizedBox(width: 8),
              // (a .btn in the card's line of 1.7: 22.1 for its words, 36.1 in all)
              PlainButton('تخطٍّ', key: const ValueKey('tour-skip'), colors: c, onTap: t.end, height: 36.1, line: 22.1),
              const SizedBox(width: 8),
              PlainButton(last ? 'تم' : 'التالي', key: const ValueKey('tour-next'), colors: c, main: true, onTap: t.next, height: 36.1, line: 22.1),
            ],
          ),
        ],
      ),
    );
    return Positioned.fill(
      key: const ValueKey('tour'),
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Stack(
          children: [
            const Positioned.fill(child: AbsorbPointer()),
            Positioned.fill(
              child: TweenAnimationBuilder<Rect?>(
                tween: RectTween(end: ring),
                duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 180),
                builder: (context, r, _) => CustomPaint(key: const ValueKey('tour-ring'), painter: _Ring(r ?? ring, c.accent)),
              ),
            ),
            CustomSingleChildLayout(delegate: _CardPlace(ring), child: card),
          ],
        ),
      ),
    );
  }
}

/// The card under the ring where it fits, else over it, else in the middle of the screen's height; across, under
/// the ring's middle, kept 12 from the screen's sides.
class _CardPlace extends SingleChildLayoutDelegate {
  _CardPlace(this.ring);
  final Rect ring;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) => constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size card) {
    final below = ring.bottom + 10 + card.height < size.height, above = ring.top - 10 - card.height > 0;
    final y = below ? ring.bottom + 10 : (above ? ring.top - 10 - card.height : math.max(8.0, (size.height - card.height) / 2));
    final x = math.max(12.0, math.min(size.width - card.width - 12, ring.center.dx - card.width / 2));
    return Offset(x, y);
  }

  @override
  bool shouldRelayout(_CardPlace old) => old.ring != ring;
}

/// The ring: 3 of the accent round a box rounded 12, and the screen darkened (black at half) outside it.
class _Ring extends CustomPainter {
  _Ring(this.ring, this.accent);
  final Rect ring;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final hole = RRect.fromRectAndRadius(ring, const Radius.circular(12)), out = hole.inflate(3);
    canvas.drawPath(Path.combine(PathOperation.difference, Path()..addRect(Offset.zero & size), Path()..addRRect(out)), Paint()..color = const Color.fromRGBO(0, 0, 0, .5));
    canvas.drawDRRect(out, hole, Paint()..color = accent);
  }

  @override
  bool shouldRepaint(_Ring old) => old.ring != ring || old.accent != accent;
}
