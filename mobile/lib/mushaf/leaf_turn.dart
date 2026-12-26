// «شكل الكتاب» on a tablet: a turn is a leaf swinging over the spine (the web app's leafStart, leafSet and the
// .flip-layer). The leaf is the picture of the page lifted, turned about the spine in depth; under it the new pages
// already stand, and the other side keeps the old page until the leaf lands on it. Each face darkens toward the spine
// as it rises; with two pages the back of the leaf is the new page it lands on, with one it is plain paper and the leaf
// fades as it goes over.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

/// A page as it stood when the leaf was laid: where over the stage, and its picture.
class LeafPage {
  LeafPage(this.page, this.rect, this.image);
  final int page;
  final Rect rect;
  final ui.Image image;
}

class Leaf extends ChangeNotifier {
  Leaf(this.dir, this.others, this.front, {required this.two});

  /// 1: going on (the left leaf lands on the right); -1: going back.
  final int dir;
  bool get fwd => dir > 0;
  final bool two;

  /// The old pages that stay until the leaf lands on them, and the leaf's front.
  final List<LeafPage> others;
  final LeafPage front;

  /// The page it lands on (two pages), once drawn.
  LeafPage? back;

  /// How far the leaf has gone over: 0 to 180.
  double angle = 0;
  bool ending = false;

  void set(double a) {
    angle = a;
    notifyListeners();
  }

  /// The pictures are let go.
  void drop() {
    for (final o in others) {
      o.image.dispose();
    }
    front.image.dispose();
    back?.image.dispose();
    back = null;
    dispose();
  }
}

class LeafLayer extends StatelessWidget {
  const LeafLayer({super.key, required this.leaf, required this.paper});
  final Leaf leaf;
  final Color paper;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: leaf,
    builder: (context, _) {
      final l = leaf, a = l.angle, fwd = l.fwd, r = l.front.rect;
      // a face, darkened toward [fold] (the spine) as it rises
      Widget face(LeafPage? p, double shade, AlignmentGeometry fold) => Stack(
        fit: StackFit.expand,
        children: [
          if (p != null) RawImage(image: p.image, fit: BoxFit.fill) else ColoredBox(color: paper),
          Opacity(
            opacity: shade.clamp(0.0, 1.0),
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: fold == Alignment.centerRight ? Alignment.centerLeft : Alignment.centerRight,
                  end: fold as Alignment,
                  colors: const [Color(0x00000000), Color.fromRGBO(0, 0, 0, .35)],
                ),
              ),
            ),
          ),
        ],
      );
      final turned = a > 90;
      final card = Transform(
        alignment: fwd ? Alignment.centerRight : Alignment.centerLeft,
        // (seen from 2200 away, as the web app's perspective)
        transform: Matrix4.identity()
          ..setEntry(3, 2, -1 / 2200)
          ..rotateY((fwd ? a : -a) * math.pi / 180),
        child: turned
            // the back, seen once the leaf is past upright: drawn the right way round
            ? Transform.flip(flipX: true, child: face(l.two ? l.back : null, (180 - a) / 90, fwd ? Alignment.centerLeft : Alignment.centerRight))
            : face(l.front, a / 90, fwd ? Alignment.centerRight : Alignment.centerLeft),
      );
      return Stack(
        children: [
          for (final o in l.others)
            Positioned.fromRect(
              rect: o.rect,
              child: RawImage(image: o.image, fit: BoxFit.fill),
            ),
          Positioned.fromRect(
            rect: r,
            // (one page: the leaf goes out of sight as it goes over)
            child: l.two ? card : Opacity(opacity: ((170 - a) / 60).clamp(0.0, 1.0), child: card),
          ),
        ],
      );
    },
  );
}
