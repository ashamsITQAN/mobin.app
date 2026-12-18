// Writing whose lines stand exactly as far apart as the web app's.
//
// Flutter sets every line of text on a whole number of points; a browser does not (a surah's name in the index is on a
// line of 27.55). Left alone, a long list drifts from the web app's by half a point a line. Here the writing is given
// its lines' true height, and drawn from the top of it.
import 'package:flutter/widgets.dart';

class ExactText extends StatelessWidget {
  const ExactText(this.text, {super.key, required this.style, required this.lineHeight, this.align, this.hug = false});
  final String text;
  final TextStyle style;

  /// The distance from one line to the next, in points (at the usual size of writing).
  final double lineHeight;
  final TextAlign? align;

  /// As wide as its writing only (a line that is not full leaves the rest of the room to what stands beside it).
  final bool hug;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context), size = style.fontSize ?? 14;
    final line = lineHeight * scaler.scale(size) / size;
    final whole = style.copyWith(height: lineHeight / size);
    return LayoutBuilder(builder: (context, box) {
      final measure = TextPainter(text: TextSpan(text: text, style: DefaultTextStyle.of(context).style.merge(whole)), textDirection: Directionality.of(context), textScaler: scaler)..layout(maxWidth: box.maxWidth);
      final lines = measure.computeLineMetrics().length, wide = measure.width;
      measure.dispose();
      return SizedBox(
        width: hug ? wide : null,
        height: lines * line,
        child: OverflowBox(alignment: AlignmentDirectional.topStart, minHeight: 0, maxHeight: double.infinity, child: align == null ? Text(text, style: whole) : SizedBox(width: box.maxWidth, child: Text(text, style: whole, textAlign: align))),
      );
    });
  }
}
