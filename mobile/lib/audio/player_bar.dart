// The player's bar at the foot of the screen while a recitation goes (the web app's #player): what is heard and by
// whom, the word of the moment, what is left, and the controls in their usual order everywhere (back, again, play,
// forward, stop), over a line that fills as the passage goes and empties as the learner's pause does.
import 'dart:math' as math;

import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../ui/colors.dart';
import '../ui/dot.dart';
import '../ui/exact_text.dart';
import '../ui/on_point.dart';
import 'player.dart';

class PlayerBar extends StatelessWidget {
  const PlayerBar({super.key, required this.recital, required this.colors, required this.onReciter});
  final Recital recital;
  final MobinColors colors;

  /// The reciter's name was pressed: the list of reciters opens.
  final VoidCallback onReciter;

  static const _ui = 'IBM Plex Sans Arabic';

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
              child: Container(
                width: small,
                height: small,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: c.paper,
                  border: Border.all(color: c.line),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: sign,
              ),
            ),
          ),
        );
        final controls = Directionality(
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
                  child: Container(
                    width: big,
                    height: big,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: c.accent, shape: BoxShape.circle),
                    child: switch (v.sign) {
                      'play' => _sign(22, c.panel, filled: '<path d="M8 5v14l11-7z"/>'),
                      'go' => _sign(22, c.panel, lines: '<path d="M5 12h13M13 6l6 6-6 6"/>'),
                      _ => _sign(22, c.panel, filled: '<path d="M7 5h3.5v14H7zM13.5 5H17v14h-3.5z"/>'),
                    },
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
        );
        Widget word(String words, {Color? color, FontWeight? weight, Key? key}) => ExactText(
          words,
          key: key,
          style: ui.copyWith(color: color, fontWeight: weight),
          lineHeight: 16.2,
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
              lineHeight: 18.225,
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
                        child: Container(
                          margin: const EdgeInsets.symmetric(vertical: 1),
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          decoration: BoxDecoration(
                            color: c.paper,
                            border: Border.all(color: c.line),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: ExactText(v.reciter, style: ui.copyWith(color: c.ink), lineHeight: 18.6, hug: true, onPoint: true, oneLine: true),
                              ),
                              const SizedBox(width: 3),
                              DownMark(size: 12, line: 18.6, color: c.muted), // a mark that it opens a list, besides the frame
                            ],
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
        return Semantics(
          container: true,
          label: 'مشغّل التلاوة',
          explicitChildNodes: true,
          child: Container(
            width: math.min(560, MediaQuery.sizeOf(context).width - 16),
            decoration: BoxDecoration(
              color: c.panel,
              border: Border.all(color: c.accent),
              borderRadius: BorderRadius.circular(12),
              boxShadow: const [BoxShadow(color: Color.fromRGBO(0, 0, 0, .15), offset: Offset(0, 2), blurRadius: 7.79)],
            ),
            clipBehavior: Clip.antiAlias,
            child: PointOrigin(
              pixelRatio: MediaQuery.devicePixelRatioOf(context),
              viewport: double.infinity,
              child: Stack(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 5, 8, 8),
                    child: Row(
                      children: [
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
        );
      },
    );
  }
}
