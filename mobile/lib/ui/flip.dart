// Drawn from where it stood to where it now stands.
//
// When a bar comes or goes the page takes its new place and size at once, and is drawn from the old ones to them, as the
// web app does (render.flipFrom in public/index.html): moved down or up by the difference of the two tops and stretched,
// about the middle of its top edge, by the ratio of the two sizes, both easing to nothing. The old place is the one the
// page really had and the new one the one it really has: neither is reckoned from the screen.
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

class Flip extends SingleChildRenderObjectWidget {
  const Flip({super.key, required this.progress, super.child});

  /// 0 at the old place, 1 at the new.
  final Animation<double> progress;

  /// Remembers where the child stands now: call it just before the change, then run [progress] from 0.
  static void hold(GlobalKey key) => (key.currentContext?.findRenderObject() as RenderFlip?)?.hold();

  @override
  RenderFlip createRenderObject(BuildContext context) => RenderFlip(progress);

  @override
  void updateRenderObject(BuildContext context, RenderFlip renderObject) => renderObject.progress = progress;
}

class RenderFlip extends RenderProxyBox {
  RenderFlip(this._progress);

  Animation<double> _progress;
  set progress(Animation<double> v) {
    if (v == _progress) return;
    if (attached) _progress.removeListener(markNeedsPaint);
    _progress = v;
    if (attached) _progress.addListener(markNeedsPaint);
    markNeedsPaint();
  }

  Rect? _from;

  void hold() => _from = hasSize ? _place() : null;

  /// Where this box stands on the screen, by its layout (its own stretching apart).
  Rect _place() => MatrixUtils.transformRect(getTransformTo(null), Offset.zero & size);

  /// The stretching at this moment, or null at rest.
  Matrix4? _now() {
    final from = _from, t = _progress.value;
    if (from == null || t >= 1 || !hasSize || size.isEmpty) return null;
    final to = _place();
    if (to.isEmpty) return null;
    final k = 1 - t, dy = (from.top - to.top) * k, sx = 1 + (from.width / to.width - 1) * k, sy = 1 + (from.height / to.height - 1) * k;
    if (dy.abs() < .01 && (sx - 1).abs() < .0001 && (sy - 1).abs() < .0001) return null;
    final cx = size.width / 2;
    return Matrix4.identity()
      ..translateByDouble(cx, dy, 0, 1)
      ..scaleByDouble(sx, sy, 1, 1)
      ..translateByDouble(-cx, 0, 0, 1);
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _progress.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _progress.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final m = _now();
    if (m == null) {
      super.paint(context, offset);
    } else {
      layer = context.pushTransform(needsCompositing, offset, m, super.paint, oldLayer: layer as TransformLayer?);
      return;
    }
    layer = null;
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final m = _now();
    if (m != null) transform.multiply(m);
  }
}
