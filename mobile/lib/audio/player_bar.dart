// The player's bar at the foot of the screen while a recitation goes (the web app's #player): what is heard and by
// whom, the word of the moment, what is left, and the controls in their usual order everywhere (back, again, play,
// forward, stop), over a line that fills as the passage goes and empties as the learner's pause does.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../ui/colors.dart';
import '../ui/dot.dart';
import '../ui/exact_text.dart';
import '../ui/on_point.dart';
import '../ui/window.dart';
import 'player.dart';

class PlayerBar extends StatelessWidget {
  const PlayerBar({super.key, required this.recital, required this.colors, required this.onReciter, this.still = false});
  final Recital recital;
  final MobinColors colors;

  /// Nothing moves by itself (the tests' pictures, and a reader who asked the phone for less motion).
  final bool still;

  /// The reciter's name was pressed: the list of reciters opens.
  final VoidCallback onReciter;

  static const _ui = 'IBM Plex Sans Arabic';

  /// A line's height as a browser keeps it, in 64ths of a point cut down: three lines of 18.225, 18.6 and 16.2 make
  /// the bar's 57 points on the web, not 57.025 (which moved the page above it by a fraction).
  static double _line(double h) => (h * 64).floorToDouble() / 64;

  static String _hex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

  /// One of the controls' signs (the web app's own drawings, 24 units square): [filled] shapes and [lines].
  static Widget _sign(double size, Color color, {String filled = '', String lines = ''}) => SvgPicture.string(
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">'
    '${filled.isEmpty ? '' : '<g fill="${_hex(color)}" stroke="none">$filled</g>'}'
    '${lines.isEmpty ? '' : '<g fill="none" stroke="${_hex(color)}" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">$lines</g>'}'
    '</svg>',
    width: size,
    height: size,
  );

  @override
  Widget build(BuildContext context) {
    final c = colors, narrow = MediaQuery.sizeOf(context).width <= 380;
    final small = narrow ? 32.0 : 36.0, big = narrow ? 40.0 : 44.0;
    final ui = TextStyle(fontFamily: _ui, color: c.muted, fontSize: 12, fontWeight: FontWeight.w400);
    return ListenableBuilder(
      listenable: recital,
      builder: (context, _) {
        final v = recital.view;
        if (v == null) return const SizedBox.shrink();
        Widget control(String key, String label, VoidCallback? onTap, Widget sign, {bool off = false}) => Semantics(
          button: true,
          enabled: !off,
          label: label,
          excludeSemantics: true,
          child: Opacity(
            opacity: off ? .45 : 1,
            child: GestureDetector(
              key: ValueKey(key),
              behavior: HitTestBehavior.opaque,
              onTap: off ? null : onTap,
              // (the box's edges and its sign are each set on the nearest whole point of their own places)
              child: GroundOnPoint(
                color: c.paper,
                line: c.line,
                radius: 8,
                width: small,
                height: small,
                alignment: Alignment.center,
                child: OnPoint(across: true, child: sign),
              ),
            ),
          ),
        );
        final controls = SizedBox(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                control(
                  'pl-prev',
                  'الخطوة السابقة',
                  () => recital.jump(-1),
                  _sign(19, c.ink, filled: '<path d="M17 6v12l-8.5-6z"/>', lines: '<path d="M7 6v12"/>'),
                  off: v.first,
                ),
                const SizedBox(width: 4),
                control('pl-again', 'إعادة الخطوة', () => recital.jump(0), _sign(19, c.ink, lines: '<path d="M4 12a8 8 0 1 0 2.34-5.66"/><path d="M4 4v4.5h4.5"/>')),
                const SizedBox(width: 4),
                Semantics(
                  button: true,
                  label: v.button,
                  excludeSemantics: true,
                  child: GestureDetector(
                    key: const ValueKey('pl-toggle'),
                    behavior: HitTestBehavior.opaque,
                    onTap: recital.toggle,
                    child: GroundOnPoint(
                      color: c.accent,
                      radius: big / 2,
                      width: big,
                      height: big,
                      alignment: Alignment.center,
                      child: OnPoint(
                        across: true,
                        child: switch (v.sign) {
                          'play' => _sign(22, c.panel, filled: '<path d="M8 5v14l11-7z"/>'),
                          'go' => _sign(22, c.panel, lines: '<path d="M5 12h13M13 6l6 6-6 6"/>'),
                          _ => _sign(22, c.panel, filled: '<path d="M7 5h3.5v14H7zM13.5 5H17v14h-3.5z"/>'),
                        },
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                control(
                  'pl-next',
                  'الخطوة التالية',
                  () => recital.jump(1),
                  _sign(19, c.ink, filled: '<path d="M7 6v12l8.5-6z"/>', lines: '<path d="M17 6v12"/>'),
                  off: v.last,
                ),
                const SizedBox(width: 4),
                control('pl-stop', 'إنهاء', recital.stop, _sign(19, c.ink, filled: '<rect x="6.5" y="6.5" width="11" height="11" rx="1.5"/>')),
              ],
            ),
          ),
        );
        Widget word(String words, {Color? color, FontWeight? weight, Key? key}) => ExactText(
          words,
          key: key,
          style: ui.copyWith(color: color, fontWeight: weight),
          lineHeight: _line(16.2),
          hug: true,
          onPoint: true,
        );
        final info = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            ExactText(
              v.step,
              key: const ValueKey('pl-step'),
              style: ui.copyWith(fontSize: 13.5, color: c.ink, fontWeight: FontWeight.w700),
              lineHeight: _line(18.225),
              onPoint: true,
              oneLine: true,
            ),
            Wrap(
              spacing: 8,
              children: [
                // the reciter: his name shows, and the list of reciters opens from it
                if (v.reciter.isNotEmpty)
                  Semantics(
                    button: true,
                    enabled: !v.busy,
                    label: 'القارئ: ${v.reciter}. اضغط لتغييره',
                    excludeSemantics: true,
                    child: Opacity(
                      opacity: v.busy ? .6 : 1,
                      child: GestureDetector(
                        key: const ValueKey('pl-rec'),
                        behavior: HitTestBehavior.opaque,
                        onTap: v.busy ? null : onReciter,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 1),
                          child: GroundOnPoint(
                            color: c.paper,
                            line: c.line,
                            radius: 999,
                            across: true,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: ExactText(
                                    v.reciter,
                                    style: ui.copyWith(color: c.ink),
                                    lineHeight: _line(18.6),
                                    hug: true,
                                    onPoint: true,
                                    oneLine: true,
                                  ),
                                ),
                                const SizedBox(width: 3),
                                DownMark(size: 12, line: _line(18.6), color: c.muted), // a mark that it opens a list, besides the frame
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                word(v.phase, color: v.say ? c.gharib : c.accent, weight: FontWeight.w600, key: const ValueKey('pl-phase')),
                if (v.rep.isNotEmpty) word(v.rep, key: const ValueKey('pl-rep')),
                if (v.left.isNotEmpty) word(v.left, key: const ValueKey('pl-left')),
              ],
            ),
          ],
        );
        // taking turns: while the app listens to the learner, a microphone that beats, the sound it hears as bars, and
        // the word «أستمع»; its place is kept between turns, so nothing moves
        final live = v.mic == 'live', micInk = live ? c.gharib : c.muted;
        final mic = Visibility(
          visible: v.mic.isNotEmpty,
          maintainSize: true,
          maintainAnimation: true,
          maintainState: true,
          child: Semantics(
            key: const ValueKey('pl-mic'),
            label: live ? 'أستمع إليك' : 'يُجهَّز الاستماع إليك',
            excludeSemantics: true,
            child: OnPoint(
              child: SizedBox(
                width: 30,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _Beat(
                      on: live && !still,
                      color: c.gharib,
                      child: Opacity(
                        opacity: live ? 1 : .6,
                        child: Container(
                          width: 30,
                          height: 30,
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(color: c.gharib.withValues(alpha: .16), shape: BoxShape.circle),
                          child: SvgPicture.string(
                            '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><g fill="none" stroke="${_hex(micInk)}" stroke-width="1.8" stroke-linecap="round">'
                            '<rect x="9" y="3" width="6" height="11" rx="3" fill="${_hex(micInk)}"/><path d="M5.5 11a6.5 6.5 0 0 0 13 0M12 17.5V21M8.5 21h7"/></g></svg>',
                            width: 20,
                            height: 20,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    SizedBox(
                      height: 10,
                      child: ValueListenableBuilder<List<double>>(
                        valueListenable: recital.levels,
                        builder: (context, bars, _) => Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            for (final (i, h) in bars.indexed) ...[
                              if (i > 0) const SizedBox(width: 2),
                              AnimatedContainer(
                                duration: still ? Duration.zero : const Duration(milliseconds: 100),
                                width: 3,
                                height: h,
                                decoration: BoxDecoration(color: micInk, borderRadius: BorderRadius.circular(2)),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    ExactText(
                      live ? 'أستمع' : 'يُجهَّز',
                      style: ui.copyWith(fontSize: 11, color: micInk, fontWeight: FontWeight.w700),
                      lineHeight: 11,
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
        final edge = v.turns ? 2.0 : 1.0; // (the same width all the session, so the player keeps its size)
        return Semantics(
          container: true,
          label: 'مشغّل التلاوة',
          explicitChildNodes: true,
          // The bar's height is not a whole number of points (its lines of writing are 18.22 and 16.19 high), so its
          // top is not on a whole point of the screen. The browser then sets each thing by itself on the nearest whole
          // point: the bar's own edges, each box in it (the controls, the microphone, the reciter's name), each line.
          child: PointOrigin(
            pixelRatio: MediaQuery.devicePixelRatioOf(context),
            viewport: double.infinity,
            screen: true,
            child: EdgesOnPoint(
              ground: (canvas, box) {
                final out = RRect.fromRectAndRadius(box, const Radius.circular(12));
                canvas.drawRRect(out.shift(const Offset(0, 2)), const BoxShadow(color: Color.fromRGBO(0, 0, 0, .15), blurRadius: 7.79).toPaint());
                canvas.drawRRect(out, Paint()..color = c.panel);
                // (the learner's turn: the line round the bar in the learner's colour, and the microphone says «أستمع»)
                canvas.drawDRRect(out, out.deflate(edge), Paint()..color = live ? c.gharib : c.accent);
              },
              child: Container(
                width: math.min(560, MediaQuery.sizeOf(context).width - 16),
                padding: EdgeInsets.all(edge),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12 - edge),
                  child: Stack(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(8, 5, 8, 8),
                        child: Row(
                          children: [
                            if (v.turns) ...[mic, const SizedBox(width: 8)],
                            Expanded(child: info),
                            const SizedBox(width: 8),
                            controls,
                          ],
                        ),
                      ),
                      // the line: how far the passage has gone, in the accent; the learner's pause, in the learner's colour
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        height: 3,
                        child: ExcludeSemantics(
                          child: ColoredBox(
                            color: c.line,
                            child: ValueListenableBuilder<double>(
                              valueListenable: recital.fill,
                              builder: (context, at, _) => Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: FractionallySizedBox(
                                  widthFactor: at.clamp(0, 1),
                                  heightFactor: 1,
                                  child: ColoredBox(key: const ValueKey('pl-fill'), color: v.reciting ? c.gharib : c.accent),
                                ),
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
          ),
        );
      },
    );
  }
}

/// The microphone's sign beats while the app listens: a ring that grows from it and fades (1.3 s, over and over).
class _Beat extends StatefulWidget {
  const _Beat({required this.on, required this.color, required this.child});
  final bool on;
  final Color color;
  final Widget child;

  @override
  State<_Beat> createState() => _BeatState();
}

class _BeatState extends State<_Beat> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300));

  @override
  void initState() {
    super.initState();
    if (widget.on) _c.repeat();
  }

  @override
  void didUpdateWidget(_Beat old) {
    super.didUpdateWidget(old);
    if (widget.on == old.on) return;
    if (widget.on) {
      _c.repeat();
    } else {
      _c
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (context, child) => CustomPaint(painter: widget.on ? _Ring(_c.value, widget.color) : null, child: child),
    child: widget.child,
  );
}

class _Ring extends CustomPainter {
  const _Ring(this.t, this.color);
  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // out to 8 points and clear by six tenths of the beat, then back (the web's ease-in-out between the two)
    final k = Curves.easeInOut.transform(t < .6 ? t / .6 : 1 - (t - .6) / .4), spread = 8 * k;
    if (spread <= 0) return;
    final r = size.shortestSide / 2;
    canvas.drawCircle(
      size.center(Offset.zero),
      r + spread / 2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = spread
        ..color = color.withValues(alpha: .45 * (1 - k)),
    );
  }

  @override
  bool shouldRepaint(_Ring old) => old.t != t || old.color != color;
}

/// A passing word above the bar: it comes, stays under a second and fades.
class PlayerTip extends StatefulWidget {
  const PlayerTip({super.key, required this.recital, required this.colors});
  final Recital recital;
  final MobinColors colors;

  @override
  State<PlayerTip> createState() => _PlayerTipState();
}

class _PlayerTipState extends State<PlayerTip> {
  Timer? _gone;
  bool _on = false;
  String _words = '';

  @override
  void initState() {
    super.initState();
    widget.recital.tip.addListener(_said);
  }

  void _said() {
    final words = widget.recital.tip.value.$1;
    if (words.isEmpty) return;
    _gone?.cancel();
    _gone = Timer(const Duration(milliseconds: 900), () {
      if (mounted) setState(() => _on = false);
    });
    setState(() {
      _words = words;
      _on = true;
    });
  }

  @override
  void dispose() {
    widget.recital.tip.removeListener(_said);
    _gone?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedOpacity(
      opacity: _on ? 1 : 0,
      duration: const Duration(milliseconds: 250),
      child: Semantics(
        liveRegion: true,
        child: Container(
          key: const ValueKey('pl-tip'),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: widget.colors.gharib,
            borderRadius: BorderRadius.circular(999),
            boxShadow: const [BoxShadow(color: Color.fromRGBO(0, 0, 0, .2), offset: Offset(0, 2), blurRadius: 7.79)],
          ),
          child: Text(
            _words,
            maxLines: 1,
            softWrap: false,
            style: const TextStyle(fontFamily: PlayerBar._ui, fontSize: 14, height: 21 / 14, fontWeight: FontWeight.w600, color: Color(0xFFFFFFFF)),
          ),
        ),
      ),
    ),
  );
}
