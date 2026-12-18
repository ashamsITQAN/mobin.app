// A box with round corners whose border is thicker (and may be of another colour) on the side where its writing
// starts: the web app's border-inline-start on the ayah's printed copy and on «الربط». The thick side turns the
// corners with the box, as a browser draws it.
import 'package:flutter/widgets.dart';

class StartBox extends StatelessWidget {
  const StartBox({super.key, required this.fill, required this.line, required this.start, required this.startWidth, required this.radius, required this.padding, required this.child});
  final Color fill, line, start;
  final double startWidth, radius;

  /// Inside the border.
  final EdgeInsets padding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return CustomPaint(
      painter: _StartBoxPainter(fill, line, start, startWidth, radius, rtl),
      child: Padding(
        padding: padding + EdgeInsets.fromLTRB(rtl ? 1 : startWidth, 1, rtl ? startWidth : 1, 1),
        child: child,
      ),
    );
  }
}

class _StartBoxPainter extends CustomPainter {
  _StartBoxPainter(this.fill, this.line, this.start, this.w, this.r, this.rtl);
  final Color fill, line, start;
  final double w, r;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    final outer = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(r));
    final l = rtl ? 1.0 : w, rr = rtl ? w : 1.0;
    Radius in_(double x, double y) => Radius.elliptical((r - x).clamp(0, r), (r - y).clamp(0, r));
    final inner = RRect.fromLTRBAndCorners(l, 1, size.width - rr, size.height - 1, topLeft: in_(l, 1), bottomLeft: in_(l, 1), topRight: in_(rr, 1), bottomRight: in_(rr, 1));
    canvas.drawRRect(outer, Paint()..color = fill);
    final ring = Path.combine(PathOperation.difference, Path()..addRRect(outer), Path()..addRRect(inner));
    if (line != start) canvas.drawPath(ring, Paint()..color = line);
    // the thick side's part of the ring: up to the line from each outer corner through the inner one
    final h = size.height, reach = w * h / 2, x0 = rtl ? size.width : 0.0, dx = rtl ? -reach : reach;
    canvas.save();
    if (line != start) {
      canvas.clipPath(
        Path()
          ..moveTo(x0, 0)
          ..lineTo(x0 + dx, h / 2)
          ..lineTo(x0, h)
          ..close(),
      );
    }
    canvas.drawPath(ring, Paint()..color = start);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StartBoxPainter old) => old.fill != fill || old.line != line || old.start != start || old.w != w || old.r != r || old.rtl != rtl;
}
