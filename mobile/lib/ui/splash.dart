// The opening screen, as the web app's #splash (public/index.html): the app's logo «مبين» (Ahmad's lettering) still, in a
// soft light that breathes, and under it line 7 of page 110 (5:15 «قد جاءكم من الله نور وكتاب مبين») with a gleam of light
// running over its letters, then the site's name. Each time the app opens; a tap, or about 4.5 s, ends it (Ahmad, 25 Dec
// 2026: «صفحة في شعار مبين وتحته جملة قد جاءكم من الله نور وكتاب مبين… ابن في الاثنين»). The line is the app's own page 110,
// drawn as the mushaf draws it: nothing of it is changed but the colour of its ink.
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../mushaf/page_data.dart';
import 'mobin_mark.dart';

/// The logo's drawing, in the box "-60 40 784 636" (the web app's .sp-logo .art).
const _art =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="-60 40 784 636">'
    '<path d="$mobinLetters" fill="#0d6858"/><path d="$mobinDots" fill="#a17a22"/>'
    '</svg>';

/// Line 7 of page 110 (5:15), its paths and the box of their ink.
(List<Path>, Rect)? splashLine(MushafPage p) {
  final lines = p.lines.where((l) => l['data-line'] == '7');
  if (lines.isEmpty) return null;
  Rect? ink;
  final paths = <Path>[];
  for (final n in lines.first.all) {
    if (n.path == null) continue;
    paths.add(n.path!);
    final b = n.box ?? n.path!.getBounds();
    ink = ink == null ? b : ink.expandToInclude(b);
  }
  return ink == null ? null : (paths, ink);
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, required this.page, required this.onDone});

  /// Page 110 of the app's own mushaf (its seventh line is the one shown); without it the logo stands alone.
  final Future<MushafPage> Function() page;
  final VoidCallback onDone;

  @override
  State<SplashScreen> createState() => SplashScreenState();
}

class SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  // (the screen's own time, in thousandths of a second since it opened; it stops with the screen)
  late final _time = AnimationController(vsync: this, duration: const Duration(hours: 1));
  List<Path>? _line;
  Rect? _ink;
  double? _lineAt, _outAt;
  Timer? _end;
  bool _still = false, _started = false;

  double get _ms => (_time.lastElapsedDuration ?? Duration.zero).inMicroseconds / 1000;

  /// Whether the line is drawn (the tests wait for it).
  bool get hasLine => _line != null;

  @override
  void initState() {
    super.initState();
    widget.page().then(_read, onError: (Object _) {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _still = MediaQuery.disableAnimationsOf(context); // (the web app's prefers-reduced-motion: no motion, a shorter stay)
    _time.forward();
    _end = Timer(Duration(milliseconds: _still ? 1600 : 4500), end);
  }

  void _read(MushafPage p) {
    if (!mounted) return;
    final line = splashLine(p);
    if (line == null) return;
    final (paths, ink) = line;
    setState(() {
      _line = paths;
      _ink = ink;
      _lineAt = _ms;
    });
  }

  /// A tap, or the time: the screen fades away, then is gone.
  void end() {
    if (_outAt != null || !mounted) return;
    _end?.cancel();
    setState(() => _outAt = _ms);
    _end = Timer(const Duration(milliseconds: 700), widget.onDone);
  }

  @override
  void dispose() {
    _end?.cancel();
    _time.dispose();
    super.dispose();
  }

  // (a CSS animation's share at time t: [delay] then [span], eased)
  double _run(double t, double delay, double span, Curve curve) => _still ? 1 : curve.transform(((t - delay) / span).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    return Semantics(
      image: true,
      label: 'مبين – القرآن الكريم: قد جاءكم من الله نور وكتاب مبين',
      excludeSemantics: true,
      child: GestureDetector(
        key: const ValueKey('splash'),
        behavior: HitTestBehavior.opaque,
        onTap: end,
        child: LayoutBuilder(
          builder: (context, box) {
            final w = box.maxWidth, h = box.maxHeight;
            final logoW = math.min(math.min(.78 * w, .40 * h), 380.0), lineW = math.min(math.min(.92 * w, .76 * h), 560.0);
            final gap = (.012 * h).clamp(4.0, 12.0), name = (.017 * h).clamp(12.0, 15.0);
            return AnimatedBuilder(
              animation: _time,
              builder: (context, _) {
                final t = _ms;
                final out = _outAt == null ? 1.0 : 1 - Curves.ease.transform(((t - _outAt!) / 600).clamp(0.0, 1.0));
                // the light: it comes in, then breathes between whole and seven tenths, there and back
                var glow = _run(t, 400, 1400, Curves.easeOut);
                if (!_still && t > 1800) {
                  final turn = (t - 1800) / 3000, part = turn - turn.floorToDouble(), back = turn.floor().isOdd;
                  final e = Curves.easeInOut.transform(back ? 1 - part : part);
                  glow = math.min(glow, 1 - .3 * e);
                }
                // the gleam: 1.5 s after the line is drawn and a fifth more, a round every 1.6 s, moving in its first seven tenths
                double? gleam;
                if (!_still && _lineAt != null && t >= _lineAt! + 1700) {
                  final turn = (t - _lineAt! - 1700) / 1600, part = turn - turn.floorToDouble();
                  gleam = Curves.easeInOut.transform((part / .7).clamp(0.0, 1.0));
                }
                return Opacity(
                  opacity: out,
                  child: CustomPaint(
                    painter: const _Ground(),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: logoW,
                          height: logoW * 636 / 784,
                          child: CustomPaint(
                            painter: _Glow(glow),
                            child: Opacity(
                              opacity: _run(t, 0, 600, Curves.easeOut),
                              child: SvgPicture.string(_art, width: logoW, height: logoW * 636 / 784),
                            ),
                          ),
                        ),
                        SizedBox(height: gap),
                        SizedBox(
                          width: lineW,
                          height: lineW / 7,
                          child: _line == null ? null : CustomPaint(painter: _Line(_line!, _ink!, _run(t, 1000, 900, Curves.easeOut), gleam)),
                        ),
                        SizedBox(height: gap),
                        Opacity(
                          opacity: _run(t, 1400, 800, Curves.ease),
                          child: Padding(
                            padding: EdgeInsets.only(left: .34 * name),
                            child: Text(
                              'mobin.app',
                              textDirection: TextDirection.ltr,
                              style: TextStyle(
                                fontFamily: 'IBM Plex Sans Arabic',
                                fontSize: name,
                                height: 1,
                                fontWeight: FontWeight.w600,
                                letterSpacing: .34 * name,
                                color: const Color(0xFF9A5A12),
                                decoration: TextDecoration.none,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

/// The screen's ground: radial-gradient(120% 85% at 50% 38%, #fff6e6 0%, #f6e3c4 55%, #e9cfa6 100%).
class _Ground extends CustomPainter {
  const _Ground();

  @override
  void paint(Canvas canvas, Size size) {
    final m = Matrix4.identity()
      ..translateByDouble(.5 * size.width, .38 * size.height, 0, 1)
      ..scaleByDouble(1.2 * size.width, .85 * size.height, 1, 1);
    canvas.drawRect(
      Offset.zero & size,
      Paint()..shader = ui.Gradient.radial(Offset.zero, 1, const [Color(0xFFFFF6E6), Color(0xFFF6E3C4), Color(0xFFE9CFA6)], const [0, .55, 1], TileMode.clamp, m.storage),
    );
  }

  @override
  bool shouldRepaint(_Ground old) => false;
}

/// The light behind the logo: an ellipse (centre 336 358, radii 390 and 300 in the logo's box) that fades from its
/// middle to nothing at its edge.
class _Glow extends CustomPainter {
  const _Glow(this.opacity);
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    if (opacity <= 0) return;
    final k = size.width / 784, cx = (336 + 60) * k, cy = (358 - 40) * k, rx = 390 * k, ry = 300 * k;
    final m = Matrix4.identity()
      ..translateByDouble(cx, cy, 0, 1)
      ..scaleByDouble(rx, ry, 1, 1);
    Color c(int rgb, double a) => Color(rgb).withValues(alpha: a * opacity);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, cy), width: 2 * rx, height: 2 * ry),
      Paint()..shader = ui.Gradient.radial(Offset.zero, 1, [c(0xFFFFFEF6, 1), c(0xFFFFF0C2, .85), c(0xFFFFE09A, .3), c(0xFFFFD98A, 0)], const [0, .35, .7, 1], TileMode.clamp, m.storage),
    );
  }

  @override
  bool shouldRepaint(_Glow old) => old.opacity != opacity;
}

/// The line of the mushaf in its box (its ink and 8% of its height around it, whole and in the middle), and the gleam
/// that runs through its letters: linear-gradient(100deg, … 38%, #fff3c4 47%, #ffd36b 50%, #fff3c4 53%, … 62%), 2.6 boxes
/// wide, moved from 130% to -30%.
class _Line extends CustomPainter {
  _Line(this.paths, this.ink, this.opacity, this.gleam);
  final List<Path> paths;
  final Rect ink;
  final double opacity;
  final double? gleam;

  @override
  void paint(Canvas canvas, Size size) {
    if (opacity <= 0) return;
    final m = .08 * ink.height, view = ink.inflate(m);
    final k = math.min(size.width / view.width, size.height / view.height);
    final dx = (size.width - view.width * k) / 2 - view.left * k, dy = (size.height - view.height * k) / 2 - view.top * k;
    canvas.save();
    canvas.translate(dx, dy);
    canvas.scale(k);
    final p = Paint()..color = const Color(0xFF014A39).withValues(alpha: opacity);
    for (final path in paths) {
      canvas.drawPath(path, p);
    }
    final g = gleam;
    if (g != null) {
      // (the gradient's picture is 2.6 boxes wide; its left edge stands at -1.6 box times the position;
      // the light goes from right to left, as the line is read: Ahmad, 29 Dec 2026)
      final at = -.3 + 1.6 * g, left = -1.6 * at * size.width, gw = 2.6 * size.width;
      const a = 80 * math.pi / 180;
      final dir = Offset(math.sin(a), -math.cos(a)), half = (gw * math.sin(a).abs() + size.height * math.cos(a).abs()) / 2;
      final mid = Offset(left + gw / 2, size.height / 2);
      Offset inLine(Offset o) => Offset((o.dx - dx) / k, (o.dy - dy) / k);
      final shine = Paint()
        ..shader = ui.Gradient.linear(
          inLine(mid - dir * half),
          inLine(mid + dir * half),
          const [Color(0x00FFF0BE), Color(0x00FFF0BE), Color(0xFFFFF3C4), Color(0xFFFFD36B), Color(0xFFFFF3C4), Color(0x00FFF0BE), Color(0x00FFF0BE)],
          const [0, .38, .47, .5, .53, .62, 1],
        );
      for (final path in paths) {
        canvas.drawPath(path, shine);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Line old) => old.opacity != opacity || old.gleam != gleam || old.paths != paths;
}
