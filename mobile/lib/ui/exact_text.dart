// Writing whose lines stand exactly as far apart as the web app's.
//
// Flutter sets every line of text on a whole number of points; a browser does not (a surah's name in the index is on a
// line of 27.55). Left alone, a long list drifts from the web app's by half a point a line. Here the writing is given
// its lines' true height, and drawn from the top of it.
import 'package:flutter/widgets.dart';

import 'on_point.dart';

class ExactText extends StatelessWidget {
  const ExactText(this.text, {super.key, required this.style, required this.lineHeight, this.align, this.hug = false, this.onPoint = false, this.oneLine = false}) : pieces = null;

  /// Writing with heavier words in it: its pieces in order, each heavy or not. Drawn line by line as [onPoint] says.
  const ExactText.pieces(List<(bool heavy, String words)> this.pieces, {super.key, required this.style, required this.lineHeight, this.align})
    : text = '',
      hug = false,
      onPoint = true,
      oneLine = false;
  final String text;
  final List<(bool heavy, String words)>? pieces;
  final TextStyle style;

  /// The distance from one line to the next, in points (at the usual size of writing).
  final double lineHeight;
  final TextAlign? align;

  /// As wide as its writing only (a line that is not full leaves the rest of the room to what stands beside it).
  final bool hug;

  /// Each line is drawn by itself from a whole point of its place in what scrolls (under a [PointOrigin]), as a browser
  /// draws it: the top of the letters' room is rounded, line by line, so lines 21.25 apart stand 21 or 22 apart. For
  /// the app's own face of writing (IBM Plex Sans Arabic) only: its reach over and under the line is counted here.
  final bool onPoint;

  /// One line only, cut short with «…» when it is longer than its room (with [onPoint]).
  final bool oneLine;

  /// How far over the line the app's own face reaches, as a browser counts it: a whole number of points.
  static double over(double size) => (1.085 * size).roundToDouble();

  /// How far under a line's top the letters' room begins in a browser (see [onPoint]): over it when the line is lower
  /// than the room.
  static double rise(double size, double lineHeight) => (((lineHeight * 64).floorToDouble() / 64 - over(size) - (.415 * size).roundToDouble()) / 2).floorToDouble();

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context), size = style.fontSize ?? 14;
    final k = scaler.scale(size) / size, line = lineHeight * k;
    final whole = style.copyWith(height: lineHeight / size);
    final pieces = this.pieces, text = pieces == null ? this.text : pieces.map((p) => p.$2).join();
    // the pieces of the writing that fall between two places of it, the heavy ones heavy
    InlineSpan? cut(int from, int to) {
      if (pieces == null) return null;
      final out = <InlineSpan>[];
      var at = 0;
      for (final (heavy, words) in pieces) {
        final a = from > at ? from - at : 0, b = to - at < words.length ? to - at : words.length;
        if (a < b) {
          out.add(
            TextSpan(
              text: words.substring(a, b),
              style: heavy ? const TextStyle(fontWeight: FontWeight.w700) : null,
            ),
          );
        }
        at += words.length;
      }
      return TextSpan(children: out);
    }

    return LayoutBuilder(
      builder: (context, box) {
        final measure = TextPainter(
          text: TextSpan(text: pieces == null ? text : null, children: pieces == null ? null : [cut(0, text.length)!], style: DefaultTextStyle.of(context).style.merge(whole)),
          textDirection: Directionality.of(context),
          textScaler: scaler,
        )..layout(maxWidth: box.maxWidth);
        final metrics = measure.computeLineMetrics(), lines = metrics.length, wide = oneLine ? measure.maxIntrinsicWidth.clamp(0.0, box.maxWidth) : measure.width;
        final parts = <String>[];
        final rich = <InlineSpan?>[];
        if (onPoint && oneLine) {
          parts.add(text);
          rich.add(null);
        } else if (onPoint) {
          for (var at = 0; at < text.length;) {
            final range = measure.getLineBoundary(TextPosition(offset: at));
            if (range.end <= at) break;
            final line = text.substring(range.start, range.end), from = range.start + line.length - line.trimLeft().length, to = range.end - (line.length - line.trimRight().length);
            parts.add(line.trim());
            rich.add(from < to ? cut(from, to) : null);
            at = range.end;
          }
        }
        measure.dispose();
        if (parts.isEmpty) {
          return SizedBox(
            width: hug ? wide : null,
            height: lines * line,
            child: OverflowBox(
              alignment: AlignmentDirectional.topStart,
              minHeight: 0,
              maxHeight: double.infinity,
              child: align == null
                  ? Text(text, style: whole)
                  : SizedBox(
                      width: box.maxWidth,
                      child: Text(text, style: whole, textAlign: align),
                    ),
            ),
          );
        }
        // the letters' room in a line (the face reaches 1.085 of its size over the line and .415 under it, each a whole
        // number of points as a browser counts them), and how far under the line's top it begins: half of what the
        // line has over that room, cut down to a whole point (a browser keeps a line's height in 64ths of a point, cut
        // off: 16.9 is 16.890625; so writing of 13 in a line of 16.9 begins 2 above its line, of 12 in 21.6, 1 under)
        final over = (1.085 * size).roundToDouble() * k, room = over + (.415 * size).roundToDouble() * k, rise = (((line * 64).floorToDouble() / 64 - room) / 2).floorToDouble();
        // (the engine draws a line's letters from the whole point nearest its own count of where they stand, which is
        // the line's reach over them: the "baseline" it tells of also carries what it added to make the line's height
        // a whole number, half a point for a line of 19.5, and the letters do not move by that)
        final drawn = (metrics.first.ascent + .5).floorToDouble();
        return SizedBox(
          width: hug ? wide : null,
          child: _Said(
            parts.length > 1 ? text : null,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, part) in parts.indexed)
                SizedBox(
                  height: line,
                  child: OnPoint(
                    at: rise,
                    child: OverflowBox(
                      alignment: AlignmentDirectional.topStart,
                      minHeight: 0,
                      maxHeight: double.infinity,
                      child: Transform.translate(
                        offset: Offset(0, rise + over - drawn),
                        child: rich[i] != null
                            ? Text.rich(rich[i]!, style: whole, textAlign: align ?? TextAlign.start, softWrap: false, maxLines: 1)
                            : Text(part, style: whole, textAlign: align ?? TextAlign.start, softWrap: false, maxLines: 1, overflow: oneLine ? TextOverflow.ellipsis : null),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Lines drawn one by one are said as the one piece of writing they are.
class _Said extends StatelessWidget {
  const _Said(this.whole, {required this.crossAxisAlignment, required this.children});
  final String? whole;
  final CrossAxisAlignment crossAxisAlignment;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final lines = Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: crossAxisAlignment, children: children);
    return whole == null ? lines : Semantics(label: whole, excludeSemantics: true, child: lines);
  }
}
