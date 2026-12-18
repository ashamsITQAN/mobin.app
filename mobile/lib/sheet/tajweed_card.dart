// «ألوان التجويد»: the hukums of tajweed found on an ayah or a word, each with its colour on the page and its name,
// and which of them are not coloured now (the web app's tajweedCard()). Two columns, so the window stays short.
import 'dart:ui' show PathMetric;

import 'package:material_ui/material_ui.dart';

import '../data/tajweed.dart';
import '../ui/colors.dart';
import '../ui/exact_text.dart';
import '../ui/on_point.dart';

const _ui = 'IBM Plex Sans Arabic';

class TajweedCard extends StatelessWidget {
  const TajweedCard({super.key, required this.lines, required this.word, required this.marking, required this.colors, required this.onRules, this.under = false});
  final List<TjLine> lines;

  /// Of a word (of an ayah otherwise), and whether the page is coloured by tajweed now.
  final bool word, marking;
  final MobinColors colors;

  /// It stands under the line of its source: the room under that line is the room over the heading too (a browser
  /// lets the larger of two such rooms stand for both).
  final bool under;

  /// «اختيار الأحكام الملوّنة»: to the settings, where the hukums coloured are chosen.
  final VoidCallback onRules;

  static const order = 'الحرف الذي يجتمع عليه أكثر من حكم يأخذ لون أولها في هذا الترتيب: المد، ثم القلقلة، ثم النون الساكنة والتنوين، ثم الميم الساكنة، ثم المشددتان.';
  static const off = 'تلوين التجويد في صفحة المصحف مطفأ الآن. شغّله من الإعدادات ← المظهر والتلوين ← «تمييز الكلمات» ← «التجويد».';
  static const choose = 'اختيار الأحكام الملوّنة';
  static const notNow = ' (غير ملوّن الآن)';
  static String none(bool word) => 'لا حكم مسجّل على هذه ${word ? 'الكلمة' : 'الآية'} في البيانات.';
  static String heading(bool word) => 'أحكام التجويد في ${word ? 'الكلمة' : 'الآية'}، بألوانها في صفحة المصحف';

  @override
  Widget build(BuildContext context) {
    final c = colors, ui = TextStyle(fontFamily: _ui, color: c.ink, fontWeight: FontWeight.w400), ratio = MediaQuery.devicePixelRatioOf(context);
    final name = ui.copyWith(fontSize: 15, fontWeight: FontWeight.w700), kinds = ui.copyWith(fontSize: 13, color: c.muted);
    Widget para(String t) => OnPoint(
      child: ExactText(t, style: ui.copyWith(fontSize: 13, color: c.muted), lineHeight: 19),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (lines.isEmpty)
          para(none(word))
        else ...[
          Padding(
            padding: EdgeInsets.only(top: under ? 0 : 4),
            child: Semantics(
              header: true,
              child: ExactText(heading(word), style: ui.copyWith(fontSize: 14.5, fontWeight: FontWeight.w700), lineHeight: 22, onPoint: true),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: LayoutBuilder(
              builder: (context, box) {
                // two columns 14 apart; in each, the sample of the colour, then the name over the kinds
                final column = (box.maxWidth - 14) / 2, room = column - 22, base = DefaultTextStyle.of(context).style, direction = Directionality.of(context);
                double high(String text, TextStyle style, double line) {
                  if (text.isEmpty) return 0;
                  final p = TextPainter(
                    text: TextSpan(
                      text: text,
                      style: base.merge(style.copyWith(height: line / style.fontSize!)),
                    ),
                    textDirection: direction,
                  )..layout(maxWidth: room);
                  final n = p.computeLineMetrics().length;
                  p.dispose();
                  return n * line;
                }

                final rows = <Widget>[];
                for (var i = 0; i < lines.length; i += 2) {
                  final pair = lines.sublist(i, i + 2 > lines.length ? lines.length : i + 2);
                  final names = [for (final l in pair) high(l.name + (l.on ? '' : notNow), name, 22)], under = [for (final l in pair) high(l.kinds, kinds, 19)];
                  final own = [for (var k = 0; k < pair.length; k++) names[k] + (under[k] > 0 ? 2 + under[k] : 0)];
                  final height = own.reduce((a, b) => a > b ? a : b);
                  rows.add(
                    Padding(
                      padding: EdgeInsets.only(top: i > 0 ? 10 : 0),
                      child: SizedBox(
                        height: height,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final (k, l) in pair.indexed) ...[
                              if (k > 0) const SizedBox(width: 14),
                              SizedBox(
                                width: column,
                                child: Semantics(
                                  container: true,
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.only(top: 4.5),
                                        child: OnPoint(
                                          child: CustomPaint(
                                            key: ValueKey('tj-sw-${l.cat}'),
                                            size: const Size(14, 14),
                                            painter: _Sample(tjColor(l.cat, dark: c.dark) ?? c.ink, l.on, ratio),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.stretch,
                                          children: [
                                            // (not by its sample alone: a category not coloured now says so in words)
                                            ExactText(l.name + (l.on ? '' : notNow), style: name, lineHeight: 22, onPoint: true),
                                            if (l.kinds.isNotEmpty) ...[
                                              // (a shorter one of the two shares out what the taller leaves it: half over its kinds)
                                              SizedBox(height: (height - own[k]) / 2 + 2),
                                              ExactText(l.kinds, style: kinds, lineHeight: 19, onPoint: true),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                }
                return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
              },
            ),
          ),
          para(marking ? order : off),
        ],
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: OnPoint(
              child: Semantics(
                button: true,
                label: choose,
                excludeSemantics: true,
                child: GestureDetector(
                  key: const ValueKey('tj-rules'),
                  behavior: HitTestBehavior.opaque,
                  onTap: onRules,
                  child: Container(
                    height: 33,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: c.paper,
                      border: Border.all(color: c.line),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Center(widthFactor: 1, child: ExactText(choose, style: ui.copyWith(fontSize: 13), lineHeight: 19, hug: true)),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// A category's colour: a full square while it is coloured on the page, a dashed outline while it is not.
class _Sample extends CustomPainter {
  const _Sample(this.color, this.on, this.ratio);
  final Color color;
  final bool on;

  /// The screen's dots to a point: a browser draws a line a whole number of dots thick.
  final double ratio;

  @override
  void paint(Canvas canvas, Size size) {
    final box = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(4));
    if (on) return canvas.drawRRect(box, Paint()..color = color);
    // a browser's dashed line 1.5 thick, less what does not make a whole dot of the screen: dashes of three
    // thicknesses, the gaps (two thicknesses) fitted to the way round
    final dots = (1.5 * ratio).floorToDouble(), thick = dots < 1 ? 1.5 : dots / ratio, dash = thick * 3, gap = thick * 2;
    final way = Path()..addRRect(box.deflate(thick / 2));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = thick;
    for (final PathMetric m in way.computeMetrics()) {
      final few = (m.length / (dash + gap)).floorToDouble(), many = few + 1;
      final wide = (m.length - few * dash) / few, narrow = (m.length - many * dash) / many;
      final between = narrow <= 0 || (wide - gap).abs() < (narrow - gap).abs() ? wide : narrow;
      for (var at = 0.0; at < m.length; at += dash + between) {
        canvas.drawPath(m.extractPath(at, at + dash > m.length ? m.length : at + dash), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_Sample old) => old.color != color || old.on != on || old.ratio != ratio;
}
