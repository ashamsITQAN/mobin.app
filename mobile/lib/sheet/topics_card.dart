// «موضوعات الصفحة»: the subjects of the thematic division that fall on a page (the web app's topicsCard()), each in a
// row with its colour on the page, its title, its surah and its ayat. A touch on one closes the window and shades its
// ayat on the page.
import 'package:flutter/widgets.dart';

import '../ui/colors.dart';
import '../ui/exact_text.dart';
import '../ui/on_point.dart';
import 'rich_text.dart';

const _ui = 'IBM Plex Sans Arabic';

/// One subject on the page: its title, where it is («سورة البقرة · الآيات ٦–٧», and whether it begins before the
/// page or runs on after it), which of the two colours it wears, and its ayat that are on this page.
class TopicLine {
  const TopicLine({required this.title, required this.where, required this.odd, required this.ayat});
  final String title, where;
  final bool odd;
  final Set<String> ayat;
}

class TopicsCard extends StatelessWidget {
  const TopicsCard({super.key, required this.rows, required this.proposed, required this.colors, required this.onShow});
  final List<TopicLine> rows;

  /// Some title here was proposed and awaits the scholars' review.
  final bool proposed;
  final MobinColors colors;
  final ValueChanged<Set<String>> onShow;

  static const failed = 'تعذّر تحميل التفصيل الموضوعي.', none = 'لا يوجد تفصيل موضوعي لآيات هذه الصفحة.', untitled = 'مقطع موضوعي';
  static const awaiting = 'العناوين مقترحة آليًّا وتنتظر المراجعة العلمية.';

  @override
  Widget build(BuildContext context) {
    final c = colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, r) in rows.indexed) ...[if (i > 0) const SizedBox(height: 2), _Row(key: ValueKey('topic-$i'), row: r, colors: c, onTap: () => onShow(r.ayat))],
        const SizedBox(height: 8),
        if (proposed)
          OnPoint(
            child: ExactText(
              awaiting,
              style: TextStyle(fontFamily: _ui, fontSize: 13, color: c.muted, fontWeight: FontWeight.w400),
              lineHeight: 19,
            ),
          ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({super.key, required this.row, required this.colors, required this.onTap});
  final TopicLine row;
  final MobinColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = colors;
    const k = 10.0, size = 17.0, height = 1.8;
    // (the colour's own share, the rest clear: .tsw.a is 70 in the hundred of the first colour, .tsw.b 60 of the second)
    final shade = row.odd ? c.topicB.withValues(alpha: .6) : c.topicA.withValues(alpha: .7);
    return Semantics(
      button: true,
      label: '${row.title}. ${row.where}',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: EdgesOnPoint(
          // a line under the row that turns up with the row's round corners, as a browser draws the one side of a
          // border on a box with round corners
          ground: (canvas, box) {
            final outer = RRect.fromRectAndRadius(box, const Radius.circular(6));
            final inner = RRect.fromLTRBAndCorners(
              box.left,
              box.top,
              box.right,
              box.bottom - 1,
              topLeft: const Radius.circular(6),
              topRight: const Radius.circular(6),
              bottomLeft: const Radius.elliptical(6, 5),
              bottomRight: const Radius.elliptical(6, 5),
            );
            canvas.drawDRRect(outer, inner, Paint()..color = c.line);
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 10, 6, 11),
            // (the colour stands as high as the title and the place together)
            child: Stack(
              children: [
                PositionedDirectional(
                  start: 0,
                  top: 0,
                  bottom: 0,
                  width: 8,
                  // the subject's colour on the page, in a frame of the bar's colour
                  child: EdgesOnPoint(
                    ground: (canvas, box) {
                      final outer = RRect.fromRectAndRadius(box, const Radius.circular(4));
                      canvas.drawRRect(outer, Paint()..color = shade);
                      canvas.drawDRRect(outer, outer.deflate(1), Paint()..color = c.topicBar);
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Scaled(
                        k: k,
                        child: Para(
                          spans: [TextSpan(text: row.title)],
                          style: textStyle(c, size: size, height: height, k: k),
                          strut: strutOf(size: size, height: height, k: k),
                          direction: TextDirection.rtl,
                          sink: drawnSink(size, height, k) * k,
                          k: k,
                          spread: false,
                        ),
                      ),
                      ExactText(
                        row.where,
                        style: TextStyle(fontFamily: _ui, fontSize: 12, color: c.muted, fontWeight: FontWeight.w400),
                        lineHeight: 21.6,
                        onPoint: true,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
