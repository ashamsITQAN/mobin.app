// The recitation's bar at the foot of the screen (the web app's #ts-bar): the red record button with the round sign
// of recording and a microphone, the square that ends the sitting, what the following says, «للمراجعة», «انتقل إليه»,
// «فاتح», the eye, «نشاطي» and «؟»; under them, the line of the model's first download.
import 'dart:math' as math;

import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../ui/colors.dart';
import '../ui/exact_text.dart';
import '../ui/on_point.dart';
import '../ui/window.dart';
import 'tasmee.dart';

Color _progEdge(MobinColors c) => c.dark ? const Color(0xFF858585) : const Color(0xFF767676);

class ReciteBar extends StatelessWidget {
  const ReciteBar({super.key, required this.tasmee, required this.colors, required this.onReview, required this.onHelp, this.onActivity, this.still = false});
  final Tasmee tasmee;
  final MobinColors colors;

  /// «للمراجعة: N» and «؟» were pressed.
  final VoidCallback onReview, onHelp;

  /// «نشاطي» (none: that part of the app is not built yet, and the button says so).
  final VoidCallback? onActivity;

  /// Nothing on the bar moves by itself (the tests' pictures).
  final bool still;

  static const _ui = 'IBM Plex Sans Arabic';
  static const red = Color(0xFFC62828);

  static String _hex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

  static Widget _sign(double size, Color color, String lines, [double stroke = 1.8]) => SvgPicture.string(
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="${_hex(color)}" stroke-width="$stroke" stroke-linecap="round" stroke-linejoin="round">$lines</svg>',
    width: size,
    height: size,
  );

  static const _mic = '<rect x="9" y="3" width="6" height="11" rx="3"/><path d="M5.5 11a6.5 6.5 0 0 0 13 0M12 17.5V21M8.500 21h7"/>';
  static const _eyeOpen = '<path d="M2 12s3.600-6.500 10-6.500S22 12 22 12s-3.600 6.500-10 6.500S2 12 2 12z"/><circle cx="12" cy="12" r="3"/>';
  static const _eyeShut = '<path d="M3 10c2 3.200 5.200 5 9 5s7-1.800 9-5M12 15v3.500M7.500 14.200 6 17.200M16.500 14.200l1.500 3M4.300 11.800 2.500 14M19.700 11.800l1.800 2.200"/>';
  static const _chart = '<path d="M4 20V11M10 20V4M16 20v-7M21 20H3"/>';

  @override
  Widget build(BuildContext context) {
    final c = colors, wide = MediaQuery.sizeOf(context).width > 520;
    return ListenableBuilder(
      listenable: tasmee,
      builder: (context, _) {
        final t = tasmee, flags = t.flags.length;
        // a square tool of the bar
        Widget tool(String key, String label, VoidCallback? onTap, Widget sign, {bool round = false, bool off = false, String why = ''}) => Semantics(
          button: true,
          enabled: !off,
          label: label,
          hint: off && why.isNotEmpty ? why : null,
          excludeSemantics: true,
          child: Opacity(
            opacity: off ? .45 : 1,
            child: GestureDetector(
              key: ValueKey(key),
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: GroundOnPoint(color: c.paper, line: c.line, radius: round ? 18 : 8, width: 36, height: 36, alignment: Alignment.center, child: sign),
            ),
          ),
        );
        // a button of the bar with a word on it
        Widget word(String key, String name, VoidCallback onTap, {bool pressed = false, String? label}) => Semantics(
          button: true,
          toggled: key == 'ts-imam' ? pressed : null,
          label: label ?? name,
          excludeSemantics: true,
          child: GestureDetector(
            key: ValueKey(key),
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: GroundOnPoint(
              color: c.paper,
              line: pressed ? c.accent : c.line,
              thick: pressed ? 2 : 1,
              radius: 8,
              height: pressed ? 33 : 31,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Center(
                widthFactor: 1,
                // on: a mark and a bolder word, not the colour alone (the mark is drawn: the web's is a sign of the
                // device's own, which differs from a phone to another)
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (pressed) CustomPaint(size: const Size(13.98, 19), painter: _Tick(c.ink)),
                    ExactText(
                      name,
                      style: TextStyle(fontFamily: _ui, fontSize: 12.5, color: c.ink, fontWeight: pressed ? FontWeight.w700 : FontWeight.w400),
                      lineHeight: 19,
                      hug: true,
                      onPoint: true,
                      oneLine: true,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        final waiting = t.begin == 'wait', ink = waiting ? c.muted : Colors.white;
        final begin = Semantics(
          button: true,
          enabled: !waiting,
          label: waiting ? 'انتظر التجهيز…' : 'ابدأ التلاوة',
          excludeSemantics: true,
          child: Opacity(
            opacity: waiting ? .45 : 1,
            child: GestureDetector(
              key: const ValueKey('ts-begin'),
              behavior: HitTestBehavior.opaque,
              onTap: waiting ? null : t.pressBegin,
              child: GroundOnPoint(
                color: waiting ? c.paper : red,
                line: waiting ? c.line : red,
                radius: 8,
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // the round sign of recording: a dot in a ring
                    Padding(
                      padding: const EdgeInsetsDirectional.only(start: 3, end: 4),
                      child: Opacity(
                        opacity: waiting ? .5 : 1,
                        child: CustomPaint(
                          size: const Size(11, 11),
                          painter: _RecordSign(ink, ring: !waiting),
                        ),
                      ),
                    ),
                    const SizedBox(width: 5),
                    _sign(17, ink, _mic, 1.9),
                    if (wide) ...[
                      const SizedBox(width: 5),
                      ExactText(
                        waiting ? 'انتظر التجهيز…' : 'ابدأ التلاوة',
                        style: TextStyle(fontFamily: _ui, fontSize: 13, color: ink, fontWeight: FontWeight.w600),
                        lineHeight: 19,
                        hug: true,
                        onPoint: true,
                        oneLine: true,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
        final status = Semantics(
          liveRegion: true,
          label: t.status,
          excludeSemantics: true,
          child: Text.rich(
            TextSpan(
              children: [
                // (the microphone is open: a red dot that breathes, beside the words that say so)
                if (t.live)
                  WidgetSpan(
                    alignment: PlaceholderAlignment.middle,
                    child: Padding(padding: const EdgeInsetsDirectional.only(end: 5.85), child: _Pulse(still)),
                  ),
                TextSpan(text: t.status),
              ],
            ),
            key: const ValueKey('ts-status'),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontFamily: _ui, fontSize: 13, height: 1.35, color: c.ink),
          ),
        );
        final away = t.astray;
        return Semantics(
          container: true,
          label: 'شريط التسميع',
          explicitChildNodes: true,
          child: Container(
            width: math.min(560, MediaQuery.sizeOf(context).width - 16),
            decoration: BoxDecoration(
              color: c.panel,
              // (off the place: a thicker line in the alert's colour, and the words of the alert beside it)
              border: Border.all(color: away ? c.gharib : c.accent, width: away ? 2 : 1),
              borderRadius: BorderRadius.circular(12),
              boxShadow: const [BoxShadow(color: Color.fromRGBO(0, 0, 0, .15), offset: Offset(0, 2), blurRadius: 7.79)],
            ),
            // (what is in the bar is cut to the inside of its line, as the web's overflow:hidden does)
            child: ClipRRect(
              borderRadius: BorderRadius.circular(away ? 10 : 11),
              child: PointOrigin(
                pixelRatio: MediaQuery.devicePixelRatioOf(context),
                viewport: double.infinity,
                child: Stack(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                      child: _Rows(
                        wide: wide,
                        // (two lines of 17.55 kept: the engine's lines of whole points would make the bar 0.9 taller)
                        status: SizedBox(
                          height: 35.1,
                          child: OverflowBox(alignment: AlignmentDirectional.topStart, maxHeight: 40, child: status),
                        ),
                        // (on a phone the words have a row of their own over the buttons, two lines kept for them
                        // always: beside the buttons an alert had no room at all, as on the web before 19 Dec 2026)
                        child: Row(
                          children: [
                            if (t.begin.isNotEmpty) ...[begin, const SizedBox(width: 6)],
                            tool('ts-end', 'إيقاف التسميع', t.stop, CustomPaint(size: const Size(12, 12), painter: _Square(c.ink))),
                            if (wide) ...[const SizedBox(width: 6), Expanded(child: status)],
                            if (flags > 0 && !t.imam) ...[const SizedBox(width: 6), word('ts-fb', 'للمراجعة: ${ar(flags)}', onReview)],
                            if (t.canJump) ...[const SizedBox(width: 6), word('ts-jump', 'انتقل إليه', t.jump)],
                            const SizedBox(width: 6),
                            word('ts-imam', 'فاتح', () => t.setImam(!t.imam), pressed: t.imam, label: 'فاتح، مرشد الإمام في التراويح وقيام الليل والنوافل'),
                            // (the imam: the words are in sight when Fateh begins, and the eye hides them if he wishes, for
                            // the sitting only: Ahmad, 19 Dec 2026)
                            const SizedBox(width: 6),
                            // the eye shows the state: open while the ayat are shown, shut while hidden
                            tool('ts-eye', t.hide ? 'أظهر الآيات' : 'أخفِ الآيات', () => t.setHide(!t.hide), _sign(19, c.ink, t.hide ? _eyeShut : _eyeOpen)),
                            const SizedBox(width: 6),
                            tool('ts-act', 'نشاطي', onActivity, _sign(19, c.ink, _chart), off: onActivity == null, why: 'يأتي في مرحلة قادمة من التطبيق'),
                            const SizedBox(width: 6),
                            tool(
                              'ts-help',
                              'كيف أستعمل التسميع؟ والخصوصية',
                              onHelp,
                              round: true,
                              ExactText(
                                '؟',
                                style: TextStyle(fontFamily: _ui, fontSize: 13, color: c.ink, fontWeight: FontWeight.w700),
                                lineHeight: 19,
                                hug: true,
                                onPoint: true,
                                oneLine: true,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (t.progress != null)
                      Positioned(
                        left: 0,
                        right: 0,
                        // (the browser's own line of progress in a box 4 high: 2 of it drawn, in the middle, each colour
                        // half-way to the line's own grey edge)
                        bottom: 1,
                        height: 2,
                        child: Semantics(
                          label: 'تنزيل نموذج التسميع',
                          value: '${ar((t.progress! * 100).round())}٪',
                          child: ColoredBox(
                            key: const ValueKey('ts-prog'),
                            color: Color.lerp(c.dark ? const Color(0xFF3B3B3B) : const Color(0xFFEFEFEF), _progEdge(c), .5)!,
                            child: Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: FractionallySizedBox(
                                widthFactor: t.progress!.clamp(0, 1),
                                heightFactor: 1,
                                child: ColoredBox(color: Color.lerp(c.accent, _progEdge(c), .5)!),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The round sign of recording: a dot, and a ring round it (the web app's two shadows: 2 points of the button's
/// colour, then a line 1.5 thick).
class _RecordSign extends CustomPainter {
  const _RecordSign(this.color, {required this.ring});
  final Color color;
  final bool ring;

  @override
  void paint(Canvas canvas, Size size) {
    final at = size.center(Offset.zero);
    canvas.drawCircle(at, size.width / 2, Paint()..color = color);
    if (ring) {
      canvas.drawCircle(
        at,
        size.width / 2 + 2.75,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }
  }

  @override
  bool shouldRepaint(_RecordSign old) => old.color != color || old.ring != ring;
}

class _Square extends CustomPainter {
  const _Square(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(2)), Paint()..color = color);

  @override
  bool shouldRepaint(_Square old) => old.color != color;
}

/// The red dot beside the status while the microphone is open: it fades to a quarter and back every 1.2 seconds
/// (still for a reader who asked for no motion).
class _Pulse extends StatefulWidget {
  const _Pulse(this.still);
  final bool still;
  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final _at = AnimationController(vsync: this, duration: const Duration(milliseconds: 600));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.still || MediaQuery.disableAnimationsOf(context)) {
      _at.stop();
      _at.value = 0;
    } else if (!_at.isAnimating) {
      _at.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _at.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _at,
    builder: (context, _) => Opacity(
      opacity: 1 - .75 * Curves.easeInOut.transform(_at.value),
      child: const SizedBox(
        width: 9.1,
        height: 9.1,
        child: DecoratedBox(
          decoration: BoxDecoration(color: ReciteBar.red, shape: BoxShape.circle),
        ),
      ),
    ),
  );
}

/// The mark before the word of a button that is on: a tick with a heavy line, as the web shows it.
class _Tick extends CustomPainter {
  const _Tick(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    Path()
      ..moveTo(4.72, 9.95)
      ..lineTo(7.6, 12.72)
      ..lineTo(12.72, 7.5),
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5,
  );

  @override
  bool shouldRepaint(_Tick old) => old.color != color;
}

/// The bar's inside: the words and the buttons on one row (past 520 points), or on a phone the words on a row of
/// their own over the buttons, 4 apart.
class _Rows extends StatelessWidget {
  const _Rows({required this.wide, required this.status, required this.child});
  final bool wide;
  final Widget status, child;

  @override
  Widget build(BuildContext context) {
    final row = ConstrainedBox(constraints: const BoxConstraints(minHeight: 36), child: child);
    if (wide) return row;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [status, const SizedBox(height: 4), row]);
  }
}
