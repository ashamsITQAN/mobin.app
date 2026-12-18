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

/// Where [box]'s top stands under the [PointOrigin] above it, in the origin's measure, and how many of the origin's
/// points one of the box's own makes (writing set out larger and shown smaller counts as much more); nothing when no
/// origin is above it. The origin's own move to a whole dot of the screen is not part of the place: it moves all its
/// content alike.
(double top, double scale)? placeUnderOrigin(RenderBox box) {
  RenderObject? origin = box.parent;
  while (origin != null && origin is! RenderPointOrigin) {
    origin = origin.parent;
  }
  if (origin == null) return null;
  final to = box.getTransformTo(origin), scale = to.entry(1, 1);
  return scale == 0 ? null : (to.getTranslation().y - (origin as RenderPointOrigin).shift, scale);
}

class RenderOnPoint extends RenderProxyBox {
  /// How far down the child is drawn from where it was laid.
  double get shift {
    final at = placeUnderOrigin(this);
    if (at == null) return 0;
    return ((at.$1 + .5).floorToDouble() - at.$1) / at.$2;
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

/// Paints a ground behind its child whose upper and lower edges stand on whole points of their places under the
/// [PointOrigin], each by itself, as a browser sets the edges of a box (so a line one point thick under a row is one
/// sharp line wherever the row falls). [ground] is given the box with its edges moved so.
class EdgesOnPoint extends SingleChildRenderObjectWidget {
  const EdgesOnPoint({super.key, required this.ground, super.child});
  final void Function(Canvas canvas, Rect box) ground;

  @override
  RenderEdgesOnPoint createRenderObject(BuildContext context) => RenderEdgesOnPoint(ground);

  @override
  void updateRenderObject(BuildContext context, RenderEdgesOnPoint renderObject) => renderObject.ground = ground;
}

class RenderEdgesOnPoint extends RenderProxyBox {
  RenderEdgesOnPoint(this._ground);
  void Function(Canvas canvas, Rect box) _ground;
  set ground(void Function(Canvas canvas, Rect box) v) {
    _ground = v;
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final at = placeUnderOrigin(this);
    double edge(double y) => at == null ? y : ((at.$1 + y * at.$2 + .5).floorToDouble() - at.$1) / at.$2;
    context.canvas.save();
    context.canvas.translate(offset.dx, offset.dy);
    _ground(context.canvas, Rect.fromLTRB(0, edge(0), size.width, edge(size.height)));
    context.canvas.restore();
    super.paint(context, offset);
  }
}
