// «●» as the web app's page shows it. The app's own typeface has no such sign, so a browser takes it from another
// face of the device; here it is drawn, the same on every phone: a full circle of three quarters of the writing's
// size, a little above the line (measured in the browser the app is held against).
import 'package:flutter/widgets.dart';

import 'exact_text.dart';
import 'on_point.dart';

/// The room the sign takes in a line of writing of [size].
const dotAdvance = .914;

InlineSpan dot(double size, Color color) => WidgetSpan(
  alignment: PlaceholderAlignment.baseline,
  baseline: TextBaseline.alphabetic,
  child: SizedBox(
    width: dotAdvance * size,
    height: .743 * size,
    child: CustomPaint(painter: _Dot(color, size)),
  ),
);

/// The sign in a line [line] high of writing of [size], standing where a browser sets that line's writing.
class Dot extends StatelessWidget {
  const Dot({super.key, required this.size, required this.line, required this.color});
  final double size, line;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final rise = ExactText.rise(size, line);
    return SizedBox(
      width: dotAdvance * size,
      height: line,
      child: OnPoint(
        at: rise,
        child: CustomPaint(painter: _Dot(color, size, rise + ExactText.over(size))),
      ),
    );
  }
}

class _Dot extends CustomPainter {
  _Dot(this.color, this.em, [this.line]);
  final Color color;
  final double em;

  /// How far under the top the line of writing is (the bottom, when not said).
  final double? line;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawCircle(Offset(.4575 * em, (line ?? size.height) - .369 * em), .374 * em, Paint()..color = color);

  @override
  bool shouldRepaint(_Dot old) => old.color != color || old.em != em || old.line != line;
}
