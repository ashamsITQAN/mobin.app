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
///
/// With [screen], the places are counted from the screen's own top instead, and the content is not moved: for what
/// stands still on the screen at a place that is not whole (a bar at the foot whose height is broken: the browser
/// rounds the place on the page of each box and each line in it by itself).
class PointOrigin extends SingleChildRenderObjectWidget {
  const PointOrigin({super.key, required this.pixelRatio, required this.viewport, this.screen = false, super.child});
  final double pixelRatio, viewport;
  final bool screen;

  @override
  RenderObject createRenderObject(BuildContext context) => RenderPointOrigin(pixelRatio, viewport, screen);

  @override
  void updateRenderObject(BuildContext context, RenderPointOrigin renderObject) => renderObject
    ..pixelRatio = pixelRatio
    ..viewport = viewport
    ..screen = screen;
}

class RenderPointOrigin extends RenderProxyBox {
  RenderPointOrigin(this._pixelRatio, this._viewport, [this._screen = false]);

  double _pixelRatio, _viewport;
  bool _screen;
  set screen(bool v) {
    if (v == _screen) return;
    _screen = v;
    markNeedsPaint();
  }

  /// Where the places under this origin are counted from: its own place, or the screen's top.
  Offset get from => _screen ? localToGlobal(Offset.zero) : Offset.zero;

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
    if (_screen) return 0;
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

/// Draws its child from the nearest whole point of its place under the [PointOrigin] above it: down the window, and
/// with [across] from side to side too (a browser sets a drawing, such as a strip of the printed page, on a whole
/// point both ways; a line of writing only down).
///
/// [at] is how far under the child's top the place that is set on a whole point lies: a browser rounds the top of a
/// line's letters (the room between the face's highest and lowest reach), which stands under or over the line's own
/// top when the line is higher or lower than that room.
class OnPoint extends SingleChildRenderObjectWidget {
  const OnPoint({super.key, this.across = false, this.at = 0, super.child});
  final bool across;
  final double at;

  @override
  RenderObject createRenderObject(BuildContext context) => RenderOnPoint(across, at);

  @override
  void updateRenderObject(BuildContext context, RenderOnPoint renderObject) => renderObject
    ..across = across
    ..at = at;
}

/// Where [box]'s top stands under the [PointOrigin] above it, in the origin's measure, and how many of the origin's
/// points one of the box's own makes (writing set out larger and shown smaller counts as much more); nothing when no
/// origin is above it. The origin's own move to a whole dot of the screen is not part of the place: it moves all its
/// content alike.
(double top, double scale)? placeUnderOrigin(RenderBox box) {
  final at = _under(box);
  return at == null ? null : (at.$1.dy, at.$2);
}

(Offset place, double scale)? _under(RenderBox box) {
  RenderObject? origin = box.parent;
  while (origin != null && origin is! RenderPointOrigin) {
    origin = origin.parent;
  }
  if (origin == null) return null;
  final to = box.getTransformTo(origin), scale = to.entry(1, 1), t = to.getTranslation();
  final o = origin as RenderPointOrigin, from = o.from;
  return scale == 0 ? null : (Offset(t.x + from.dx, t.y - o.shift + from.dy), scale);
}

class RenderOnPoint extends RenderProxyBox {
  RenderOnPoint(this._across, [this._at = 0]);

  bool _across;
  set across(bool v) {
    if (v == _across) return;
    _across = v;
    markNeedsPaint();
  }

  double _at;
  set at(double v) {
    if (v == _at) return;
    _at = v;
    markNeedsPaint();
  }

  /// How far the child is drawn from where it was laid.
  Offset get shift {
    final at = _under(this);
    if (at == null) return Offset.zero;
    final (place, scale) = at;
    final y = place.dy + _at * scale;
    return Offset(_across ? ((place.dx + .5).floorToDouble() - place.dx) / scale : 0, ((y + .5).floorToDouble() - y) / scale);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child != null) context.paintChild(child!, offset + shift);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final by = shift;
    transform.translateByDouble(by.dx, by.dy, 0, 1);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final by = shift;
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
///
/// With [across], its left and right edges too (a box whose width is broken: a name's frame as wide as the name).
class EdgesOnPoint extends SingleChildRenderObjectWidget {
  const EdgesOnPoint({super.key, required this.ground, this.across = false, super.child});
  final void Function(Canvas canvas, Rect box) ground;
  final bool across;

  @override
  RenderEdgesOnPoint createRenderObject(BuildContext context) => RenderEdgesOnPoint(ground, across);

  @override
  void updateRenderObject(BuildContext context, RenderEdgesOnPoint renderObject) => renderObject
    ..ground = ground
    ..across = across;
}

class RenderEdgesOnPoint extends RenderProxyBox {
  RenderEdgesOnPoint(this._ground, [this._across = false]);
  void Function(Canvas canvas, Rect box) _ground;
  set ground(void Function(Canvas canvas, Rect box) v) {
    _ground = v;
    markNeedsPaint();
  }

  bool _across;
  set across(bool v) {
    if (v == _across) return;
    _across = v;
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final at = placeUnderOrigin(this), from = _across ? _under(this) : null;
    double edge(double y) => at == null ? y : ((at.$1 + y * at.$2 + .5).floorToDouble() - at.$1) / at.$2;
    double side(double x) => from == null ? x : ((from.$1.dx + x * from.$2 + .5).floorToDouble() - from.$1.dx) / from.$2;
    context.canvas.save();
    context.canvas.translate(offset.dx, offset.dy);
    _ground(context.canvas, Rect.fromLTRB(side(0), edge(0), side(size.width), edge(size.height)));
    context.canvas.restore();
    super.paint(context, offset);
  }
}
