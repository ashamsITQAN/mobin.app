import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../ui/colors.dart';
import 'page_data.dart';
import 'page_layout.dart';

/// Draws the printed page inside its frame the way the browser draws the SVG: the shown part of the page is fitted
/// whole into the frame and centred (preserveAspectRatio xMidYMid meet).
class PagePainter extends CustomPainter {
  PagePainter(this.page, this.layout, this.colors);
  final MushafPage page;
  final PageLayout layout;
  final MobinColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final vb = layout.viewBox, k = math.min(size.width / vb.width, size.height / vb.height);
    canvas.save();
    canvas.translate((size.width - vb.width * k) / 2, (size.height - vb.height * k) / 2);
    canvas.scale(k);
    canvas.translate(-vb.left, -vb.top);
    final ink = Paint()..color = colors.ink, gold = Paint()..color = colors.mark;
    final content = page.content?.box;
    void draw(MNode n) {
      final dy = layout.moves[n];
      if (dy != null) {
        canvas.save();
        canvas.translate(0, dy);
      }
      if (n.path != null) {
        canvas.drawPath(n.path!, n['data-kind'] == 'ayah_mark_ornament' ? gold : ink);
      } else {
        // the surah's banner lies under its name, as wide as the page's writing
        if (n.cls == 'surah-name' && n.box != null && content != null) {
          final u = double.tryParse(n['data-scale'] ?? '') ?? 1;
          final r = RRect.fromRectAndRadius(Rect.fromLTRB(content.left, n.box!.top - 3.2 * u, content.right, n.box!.bottom + 3.2 * u), Radius.circular(2.5 * u));
          canvas.drawRRect(r, Paint()..color = colors.banner);
          canvas.drawRRect(
              r,
              Paint()
                ..color = colors.mark
                ..style = PaintingStyle.stroke
                ..strokeWidth = 0.5 * u);
        }
        for (final c in n.children) {
          draw(c);
        }
      }
      if (dy != null) canvas.restore();
    }

    draw(page.root);
    canvas.restore();
  }

  @override
  bool shouldRepaint(PagePainter old) => old.page != page || old.layout != layout || old.colors != colors;
}
