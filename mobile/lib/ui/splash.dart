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

/// The logo's drawing, in the box "-60 40 784 636" (the web app's .sp-logo .art).
const _art =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="-60 40 784 636">'
    '<path d="M105.4 261.2 C120.2 261.2 132.8 248 141.2 232.2 L145.8 234.2 L160 219.6 L160 218.2 L148.6 213.4 C150.6 206.6 151.6 199.8 151.6 194.2 C151.6 184.6 148.2 171 136.4 171 C123.2 171 108.4 187.2 108.4 201.4 C108.4 214 120.8 222.2 134 228.8 C130 230.6 124.8 231.6 118 231.6 C105.6 231.6 91.2 226.6 85.8 211.8 C83.8 206.4 81.8 197.6 77 197.6 C69.2 197.6 63.4 210.6 63.4 225.4 L64.8 226.8 L83.8 223.2 C83.8 246.4 90 261.2 105.4 261.2 Z M113.2 191 C113.2 189.6 116.4 189.2 118.4 189.2 C129.8 189.2 142 198 144.6 211.6 C128 203.8 113.2 194.6 113.2 191 Z M113.8 546.8 C185 546.8 231.8 499.4 231.8 427.4 C231.8 408 230.2 383.8 226.4 354.8 L235.6 355.2 C255.2 355.2 278.6 349.6 293.8 328.8 C294.8 396.4 314.8 426.8 362.2 426.8 L372.4 421.8 L383.6 365 L375.2 356.8 C334 357.2 325.6 346.2 322.2 314.6 L313.2 230.6 L311 230.6 L309 235.2 C296.6 266.6 274.6 288.6 233.6 288.6 C227.8 288.6 221.2 287.8 214.2 286.6 L212.6 286.6 L188.8 359.6 C208.2 386.6 227.2 417.8 227.2 428.4 C227.2 446.4 187.4 477 122 477 C62.6 477 30.2 447.6 30.2 400.8 C30.2 382.6 34.2 362.8 42.6 337.8 L39.2 336 C21.8 369.8 12.2 407.4 12.2 441.2 C12.2 508.6 49.4 546.8 113.8 546.8 Z M375.2 356.8 L362.2 426.8 C386.4 426.6 407.6 414.2 419.2 392.6 C428.6 409.8 451.4 425 481 424.6 L491.2 419.6 L502.4 362.8 L494 354.6 C470 355.2 446.8 350.6 439.4 345.4 L445 281.4 L440.6 281.4 L425.4 335.6 C422 347.6 405 356.8 375.2 356.8 Z M579 207.2 C600.6 202.4 615.6 190 625.2 176.4 L631.8 179.6 L646 165 L646 163.6 L634.4 158.8 C636.6 152.4 637.6 146.6 637.6 141.6 C637.6 130 634 116.4 622.6 116.4 C609.4 116.4 594.4 132.4 594.4 147.2 C594.4 159 606.6 167.2 619 173.4 C617.2 173.6 614.6 173.8 611.8 173.8 C596.6 173.8 581.6 171.6 570.8 168 L569.4 169.4 Z M599.2 136.6 C599.2 135 602 134.6 604 134.6 C615.6 134.6 627.8 143.4 630.2 156.8 C613.8 149 599.2 139.6 599.2 136.6 Z M494 354.6 L481 424.6 C505.4 424.2 521.6 415.6 532.6 386.6 C564.2 405.4 595.2 416.6 611.8 416.6 C635.2 416.6 658.8 375.8 658.8 334.8 C658.8 283.4 634.2 242.2 606 242.2 C576.8 242.2 554.8 289.6 540.6 320.8 C528.8 346.2 521.4 354.2 494 354.6 Z M545.2 322 C554.4 310 567.2 304.4 583.6 304.4 C621.8 304.4 653 336.4 653 350.6 C653 355 649.6 356.4 644 356.4 C623.6 356.4 576.2 338.4 545.2 322 Z" fill="#0d6858"/><path d="M320.4 512.6 L321.2 512.6 L349.4 483.8 L349.4 483 L321.2 454.2 L320.4 454.2 L293.8 481.4 L267 454.2 L266.2 454.2 L238 483 L238 483.8 L266.2 512.6 L267 512.6 L293.8 485.4 Z M120.6 360.2 L121.4 360.2 L155 325.8 L155 325.2 L121.4 291 L120.6 291 L87 325.2 L87 325.8 Z M377.8 599.8 L452.2 571.2 L458.4 551.8 L457.6 550.6 L382.8 579.2 L377.2 598.8 Z M422 518.4 L422.8 518.4 L456.4 484 L456.4 483.4 L422.8 449 L422 449 L388.4 483.4 L388.4 484 Z" fill="#a17a22"/>'
    '</svg>';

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
    final lines = p.lines.where((l) => l['data-line'] == '7');
    if (lines.isEmpty) return;
    Rect? ink;
    final paths = <Path>[];
    for (final n in lines.first.all) {
      if (n.path == null) continue;
      paths.add(n.path!);
      final b = n.box ?? n.path!.getBounds();
      ink = ink == null ? b : ink.expandToInclude(b);
    }
    if (ink == null) return;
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
      // (the gradient's picture is 2.6 boxes wide; its left edge stands at -1.6 box times the position)
      final at = 1.3 - .016 * 100 * g, left = -1.6 * at * size.width, gw = 2.6 * size.width;
      const a = 100 * math.pi / 180;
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
