// A browser draws every line of writing from a whole point: it rounds the line's place within the window before it
// draws the letters ("to keep line heights the same"). Lines that follow something of a broken height (the ayah's
// printed copy, a note's lines of 26.6 points) would stand a fraction away from the web app's without the same
// rounding.
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Marks where the places are counted from: the content that scrolls, so nothing shifts within it while it scrolls.
/// The content itself is drawn from a whole dot of the screen, as a browser draws what scrolls: on the way, every line
/// keeps its distance from the next to the dot. And the content is made as high as a browser counts it: it can be
/// scrolled by a whole number of points ([viewport] is the height of the room it scrolls in).
class PointOrigin extends SingleChildRenderObjectWidget {
  const PointOrigin({super.key, required this.pixelRatio, required this.viewport, super.child});
  final double pixelRatio, viewport;

  @override
  RenderObject createRenderObject(BuildContext context) => RenderPointOrigin(pixelRatio, viewport);

  @override
  void updateRenderObject(BuildContext context, RenderPointOrigin renderObject) => renderObject
    ..pixelRatio = pixelRatio
    ..viewport = viewport;
}

class RenderPointOrigin extends RenderProxyBox {
  RenderPointOrigin(this._pixelRatio, this._viewport);

  double _pixelRatio, _viewport;
  set pixelRatio(double v) {
    if (v == _pixelRatio) return;
    _pixelRatio = v;
    markNeedsPaint();
  }

  set viewport(double v) {
    if (v == _viewport) return;
    _viewport = v;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final c = child;
    if (c == null) return super.performLayout();
    c.layout(constraints, parentUsesSize: true);
    var h = c.size.height;
    // (the padding around the content is the same above and below the count: only the fraction matters)
    if (_viewport.isFinite && h > _viewport) h = (h + .5).floorToDouble() - (_viewport + .5).floorToDouble() + _viewport;
    size = constraints.constrain(Size(c.size.width, h));
  }

  /// How far down the content is drawn to stand on a whole dot of the screen.
  double get shift {
    final y = localToGlobal(Offset.zero).dy * _pixelRatio;
    return ((y + .5).floorToDouble() - y) / _pixelRatio;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child != null) context.paintChild(child!, offset + Offset(0, shift));
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) => transform.translateByDouble(0, shift, 0, 1);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) => result.addWithPaintOffset(
    offset: Offset(0, shift),
    position: position,
    hitTest: (result, at) => child?.hitTest(result, position: at) ?? false,
  );
}

/// Draws its child from the nearest whole point of its place under the [PointOrigin] above it.
class OnPoint extends SingleChildRenderObjectWidget {
  const OnPoint({super.key, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => RenderOnPoint();
}

class RenderOnPoint extends RenderProxyBox {
  /// How far down the child is drawn from where it was laid.
  double get shift {
    RenderObject? origin = parent;
    while (origin != null && origin is! RenderPointOrigin) {
      origin = origin.parent;
    }
    if (origin == null) return 0;
    // (its place in the origin's measure, and how many of its own points make one of the origin's: writing set out
    // larger and shown smaller is moved by as much more)
    // (the origin's own move to a whole dot of the screen is not part of the place: it moves all its content alike)
    final to = getTransformTo(origin), top = to.getTranslation().y - (origin as RenderPointOrigin).shift, scale = to.entry(1, 1);
    return scale == 0 ? 0 : ((top + .5).floorToDouble() - top) / scale;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child != null) context.paintChild(child!, offset + Offset(0, shift));
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) => transform.translateByDouble(0, shift, 0, 1);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final by = Offset(0, shift);
    return result.addWithPaintOffset(
      offset: by,
      position: position,
      hitTest: (result, at) => child?.hitTest(result, position: at) ?? false,
    );
  }
}
