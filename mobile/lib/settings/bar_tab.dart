// «إعدادات الشريط العلوي» (the web app's #set-bar, paintBar and barDemo): a moving picture of full screen, the bar as it
// will be, its tools (dragged by the handle, or moved by the arrows) and those outside it, which open from here. Every
// change is seen in the bar at once.
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../data/store.dart';
import '../ui/bar_order.dart';
import '../ui/colors.dart';
import '../ui/icons.dart';
import '../ui/top_bar.dart';
import '../ui/window.dart';
import 'settings_sheet.dart' show Segments;

class BarTab extends StatefulWidget {
  const BarTab({super.key, required this.colors, required this.store, required this.onChanged, required this.onToast, required this.onOpen});
  final MobinColors colors;
  final Store store;

  /// The order was changed: the bar behind the window shows it.
  final VoidCallback onChanged;
  final ValueChanged<String> onToast;

  /// «افتح» on a tool outside the bar.
  final ValueChanged<String> onOpen;

  static const fullWords = 'الشريط ممتلئ بثمانية أزرار. أخفِ زرًّا منها أولًا.';
  static const resetWords = 'عاد الشريط إلى أصله.';

  @override
  State<BarTab> createState() => _BarTabState();
}

class _BarTabState extends State<BarTab> with SingleTickerProviderStateMixin {
  static const _row = 54.0;
  MobinColors get c => widget.colors;
  TextStyle get _ui => TextStyle(fontFamily: windowFace, color: c.ink);

  // the row held: its tool, where in it the finger took hold, and where the finger is on the screen
  String? _held;
  double _grab = 0, _at = 0;
  late final Ticker _roll = createTicker(_rolled);
  final _list = GlobalKey();

  @override
  void dispose() {
    _roll.dispose();
    super.dispose();
  }

  bool get _phone => !TopBar.findInBar(MediaQuery.sizeOf(context));

  /// «مكان الشريط» is asked of a phone held upright; elsewhere the bar is always at the top.
  bool get _placed {
    final s = MediaQuery.sizeOf(context);
    return _phone && s.height > s.width;
  }

  bool get _foot => _placed && widget.store.get('bar-at', 'top') == 'foot';
  BarOrder get _order => BarOrder.read(widget.store, phone: _phone);

  void _keep(BarOrder o) {
    o.keep(widget.store);
    setState(() {});
    widget.onChanged();
  }

  void _say(String words) => SemanticsService.sendAnnouncement(View.of(context), words, TextDirection.rtl);

  void _move(String id, int to) {
    final o = _order.moved(id, to);
    _keep(o);
    _say('${BarOrder.names[id]}: الموضع ${_ar(to + 1)} من ${_ar(o.on.length)}');
  }

  void _turn(String id, bool on) {
    final o = _order;
    if (on && o.isFull) return widget.onToast(BarTab.fullWords);
    _keep(on ? o.having(id) : o.without(id));
    _say('${BarOrder.names[id]}: ${on ? 'ظاهر في الشريط' : 'خارج الشريط'}');
  }

  // ---------- the handle: the row follows the finger, and the rows it passes step over it ----------

  void _take(String id, double y) {
    final box = _list.currentContext!.findRenderObject()! as RenderBox;
    setState(() {
      _held = id;
      _at = y;
      _grab = box.globalToLocal(Offset(0, y)).dy - 1 - _order.on.indexOf(id) * _row;
    });
    if (!_roll.isActive) _roll.start();
  }

  /// Where the held row stands in its list.
  double _heldTop(int count) {
    final box = _list.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return 0;
    return (box.globalToLocal(Offset(0, _at)).dy - 1 - _grab).clamp(-6.0, (count - 1) * _row + 6);
  }

  void _drag(double y) {
    final id = _held;
    if (id == null) return;
    _at = y;
    final on = _order.on, to = (_heldTop(on.length) / _row).round().clamp(0, on.length - 1);
    if (to != on.indexOf(id)) _move(id, to);
    setState(() {});
  }

  void _drop() {
    _roll.stop();
    if (_held != null) setState(() => _held = null);
  }

  /// The finger near an edge of what scrolls: it scrolls under it.
  void _rolled(Duration _) {
    final view = Scrollable.maybeOf(context), box = view?.context.findRenderObject();
    if (view == null || box is! RenderBox) return;
    final y = box.globalToLocal(Offset(0, _at)).dy, by = y < 40 ? -6.0 : (y > box.size.height - 40 ? 6.0 : 0.0);
    final p = view.position, to = (p.pixels + by).clamp(p.minScrollExtent, p.maxScrollExtent);
    if (by == 0 || to == p.pixels) return;
    p.jumpTo(to);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _drag(_at);
    });
  }

  // ---------- the pieces ----------

  static String _ar(int n) => '$n'.replaceAllMapped(RegExp(r'\d'), (m) => String.fromCharCode(0x660 + int.parse(m[0]!)));
  Widget _pic(String id) => TopBar.iconOf(id, dark: c.dark).draw(24, c.ink);

  Widget _card(Widget child) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: c.panel,
      border: Border.all(color: c.line),
      borderRadius: BorderRadius.circular(12),
    ),
    child: child,
  );

  Widget _title(String words) => Text(words, style: _ui.copyWith(fontSize: 14, height: 1.5, fontWeight: FontWeight.w600));

  Widget _head(String words, String more) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Expanded(
          child: Text(words, style: _ui.copyWith(fontSize: 13, height: 1.5, fontWeight: FontWeight.w600)),
        ),
        Text(more, style: _ui.copyWith(fontSize: 12, height: 1.5, color: c.muted)),
      ],
    ),
  );

  /// The bar as it will be.
  Widget _view(BarOrder o) {
    Widget square(String id) {
      final words = !o.phone && id == BarOrder.search;
      return Container(
        key: ValueKey('view-$id'),
        width: words ? null : 36,
        height: 34,
        padding: words ? const EdgeInsets.symmetric(horizontal: 8) : null,
        alignment: words ? null : Alignment.center,
        decoration: BoxDecoration(
          border: Border.all(color: _held == id ? c.accent : c.line, width: _held == id ? 2 : 1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: words
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _pic(id),
                  const SizedBox(width: 4),
                  Text(BarOrder.names[id]!, style: _ui.copyWith(fontSize: 12, color: c.muted)),
                ],
              )
            : FittedBox(fit: BoxFit.scaleDown, child: _pic(id)),
      );
    }

    return ExcludeSemantics(
      child: CustomPaint(
        foregroundPainter: _Dashed(c.muted),
        child: Container(
          height: 50,
          padding: const EdgeInsets.symmetric(horizontal: 9),
          decoration: BoxDecoration(color: c.paper, borderRadius: BorderRadius.circular(10)),
          child: o.phone
              ? Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (final id in o.on)
                      Flexible(
                        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 1.5), child: square(id)),
                      ),
                  ],
                )
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Row(
                    children: [
                      for (final (n, id) in o.on.indexed) ...[if (n > 0) const SizedBox(width: 8), square(id)],
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  Widget _name(String id, String state, {bool tick = false}) => Expanded(
    child: ExcludeSemantics(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            BarOrder.names[id]!,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: _ui.copyWith(fontSize: MediaQuery.sizeOf(context).width <= 366 ? 13 : 14, height: 1.35, fontWeight: FontWeight.w600),
          ),
          Row(
            children: [
              Flexible(
                child: Text(
                  state,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: _ui.copyWith(fontSize: 12, height: 1.35, color: c.muted),
                ),
              ),
              if (tick) ...[
                const SizedBox(width: 4),
                CustomPaint(size: const Size(8.5, 16), painter: _Lines(c.muted, const [Offset(.7, 9), Offset(3.2, 11.5), Offset(8, 6.2)], 1.3)),
              ],
            ],
          ),
        ],
      ),
    ),
  );

  Widget _switch(String id, bool on) => Semantics(
    key: ValueKey('bar-sw-$id'),
    toggled: on,
    label: 'إظهار ${BarOrder.names[id]} في الشريط',
    excludeSemantics: true,
    onTap: () => _turn(id, !on),
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: () => _turn(id, !on),
      child: SizedBox(
        height: 44,
        child: Center(
          widthFactor: 1,
          child: SlideSwitch(on: on, colors: c),
        ),
      ),
    ),
  );

  Widget _arrow(String id, int k, int by, int count) {
    final can = k + by >= 0 && k + by < count;
    void go() => _move(id, k + by);
    return Semantics(
      key: ValueKey('bar-${by < 0 ? 'up' : 'down'}-$id'),
      button: true,
      enabled: can,
      label: '${by < 0 ? 'تقديم' : 'تأخير'} ${BarOrder.names[id]}',
      excludeSemantics: true,
      onTap: can ? go : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: can ? go : null,
        child: Opacity(
          opacity: can ? 1 : .35,
          child: Container(
            width: MediaQuery.sizeOf(context).width <= 366 ? 30 : 34,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: c.paper,
              border: Border.all(color: c.line),
              borderRadius: BorderRadius.circular(8),
            ),
            child: CustomPaint(
              size: const Size(16, 16),
              painter: _Lines(c.ink, by < 0 ? const [Offset(4, 10), Offset(8, 6), Offset(12, 10)] : const [Offset(4, 6), Offset(8, 10), Offset(12, 6)], 1.6),
            ),
          ),
        ),
      ),
    );
  }

  Widget _grip(String id) => ExcludeSemantics(
    // (the finger is the handle's from the first touch, before the list can take it to scroll)
    child: RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      gestures: {EagerGestureRecognizer: GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(EagerGestureRecognizer.new, (_) {})},
      child: Listener(
        key: ValueKey('bar-grip-$id'),
        behavior: HitTestBehavior.opaque,
        onPointerDown: (e) => _held == null ? _take(id, e.position.dy) : null,
        onPointerMove: (e) => _held == id ? _drag(e.position.dy) : null,
        onPointerUp: (_) => _held == id ? _drop() : null,
        onPointerCancel: (_) => _held == id ? _drop() : null,
        child: SizedBox(width: 28, height: 44, child: CustomPaint(painter: _Grip(c.muted))),
      ),
    ),
  );

  Widget _shownRow(BarOrder o, int k) {
    final id = o.on[k], held = _held == id, gap = SizedBox(width: MediaQuery.sizeOf(context).width <= 366 ? 4 : 8);
    return Positioned(
      key: ValueKey('bar-row-$id'),
      top: held ? _heldTop(o.on.length) : k * _row,
      left: 0,
      right: 0,
      height: _row,
      child: Container(
        padding: const EdgeInsetsDirectional.only(start: 4, end: 8),
        decoration: held
            ? BoxDecoration(
                color: c.panel,
                border: Border.all(color: c.accent, width: 2),
                borderRadius: BorderRadius.circular(12),
                boxShadow: const [BoxShadow(color: Color.fromRGBO(0, 0, 0, .22), offset: Offset(0, 8), blurRadius: 16)],
              )
            : BoxDecoration(
                border: Border(top: BorderSide(color: k == 0 ? const Color(0x00000000) : c.line)),
              ),
        child: Row(
          children: [
            _grip(id),
            gap,
            _pic(id),
            gap,
            _name(id, id == BarOrder.settings ? 'ثابت لا يُخفى' : 'ظاهر', tick: id != BarOrder.settings),
            gap,
            _arrow(id, k, -1, o.on.length),
            gap,
            _arrow(id, k, 1, o.on.length),
            gap,
            if (id == BarOrder.settings) SizedBox(width: 44, child: Center(child: _lock.draw(20, c.muted))) else _switch(id, true),
          ],
        ),
      ),
    );
  }

  static const _lock = MobinIcon('0 0 24 24', '<rect x="5" y="11" width="14" height="9" rx="2"/><path d="M8 11V8a4 4 0 0 1 8 0v3"/>');

  Widget _box({Key? key, required Widget child}) => Container(
    key: key,
    decoration: BoxDecoration(
      color: c.panel,
      border: Border.all(color: c.line),
      borderRadius: BorderRadius.circular(12),
    ),
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    final o = _order, heldLast = [for (var k = 0; k < o.on.length; k++) k]..sort((a, b) => (o.on[a] == _held ? 1 : 0) - (o.on[b] == _held ? 1 : 0));
    bool floats(String id) => o.phone && id == BarOrder.search;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _card(FullScreenDemo(colors: c, phone: o.phone, foot: _foot)),
        const SizedBox(height: 8),
        if (_placed) ...[
          KeyedSubtree(
            key: const ValueKey('bar-place'),
            child: _card(
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _title('مكان الشريط'),
                  const SizedBox(height: 6),
                  Segments(
                    colors: c,
                    names: const ['أعلى الشاشة', 'أسفل الشاشة'],
                    pressed: _foot ? 1 : 0,
                    onPress: (n) {
                      widget.store.set('bar-at', n == 1 ? 'foot' : 'top');
                      setState(() {});
                      widget.onChanged();
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
        KeyedSubtree(
          key: const ValueKey('bar-view'),
          child: _card(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [_title('هكذا يظهر الشريط'), const SizedBox(height: 8), _view(o)])),
        ),
        const SizedBox(height: 8),
        _head('الأزرار الظاهرة', o.phone ? '${_ar(o.on.length)} من ${_ar(BarOrder.most)}' : ''),
        const SizedBox(height: 8),
        _box(
          key: const ValueKey('bar-on'),
          child: SizedBox(
            key: _list,
            height: o.on.length * _row,
            child: Stack(clipBehavior: Clip.none, children: [for (final k in heldLast) _shownRow(o, k)]),
          ),
        ),
        const SizedBox(height: 8),
        _head(o.phone ? 'خارج الشريط' : 'الأزرار المخفية', o.off.any((id) => !floats(id)) ? 'تفتحها من هنا متى احتجتها' : ''),
        const SizedBox(height: 8),
        _box(
          key: const ValueKey('bar-off'),
          child: o.off.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  child: Text('لا شيء مخفي. أوقف مفتاح أي زر فينتقل إلى هنا.', style: _ui.copyWith(fontSize: 12.5, height: 1.7, color: c.muted)),
                )
              : Column(
                  children: [
                    for (final (n, id) in o.off.indexed)
                      Container(
                        key: ValueKey('bar-row-$id'),
                        height: _row,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        decoration: BoxDecoration(
                          border: Border(top: BorderSide(color: n == 0 ? const Color(0x00000000) : c.line)),
                        ),
                        child: Row(
                          children: [
                            _pic(id),
                            const SizedBox(width: 8),
                            _name(id, floats(id) ? 'عائم فوق الصفحة' : 'مخفي'),
                            if (!floats(id)) PlainButton('افتح', key: ValueKey('bar-go-$id'), colors: c, onTap: () => widget.onOpen(id)),
                            const SizedBox(width: 8),
                            _switch(id, false),
                          ],
                        ),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: 8),
        PlainButton(
          'إعادة الشريط إلى أصله',
          key: const ValueKey('bar-reset'),
          colors: c,
          height: 36,
          onTap: () {
            BarOrder.reset(widget.store, phone: _phone);
            widget.store.set('bar-at', 'top');
            setState(() {});
            widget.onChanged();
            widget.onToast(BarTab.resetWords);
          },
        ),
        const SizedBox(height: 8),
        Text(
          '${o.phone ? '«بحث وتنقّل» إن لم يكن في الشريط بقي عائمًا فوق الصفحة. ويتسع الشريط لثمانية أزرار. ' : ''}لكل من الجوال والشاشة العريضة ترتيبه.',
          style: _ui.copyWith(fontSize: 12.5, height: 1.7, color: c.muted),
        ),
      ],
    );
  }
}

/// How full screen is entered and left, shown by a small screen that moves (a round of six seconds): on a phone a finger
/// draws the page up and then down, on a wide screen it presses the bar's button, and then draws the page down.
/// Still where the device asks for less motion: the words say it all.
class FullScreenDemo extends StatefulWidget {
  const FullScreenDemo({super.key, required this.colors, required this.phone, this.foot = false});
  final MobinColors colors;
  final bool phone;

  /// The bar stands at the foot: all of it turned about.
  final bool foot;

  @override
  State<FullScreenDemo> createState() => _FullScreenDemoState();
}

class _FullScreenDemoState extends State<FullScreenDemo> with SingleTickerProviderStateMixin {
  late final _t = AnimationController(vsync: this, duration: const Duration(seconds: 6));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _t.stop();
      _t.value = 0;
    } else if (!_t.isAnimating) {
      _t.repeat();
    }
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.colors, phone = widget.phone, moving = !MediaQuery.disableAnimationsOf(context);
    final ui = TextStyle(fontFamily: windowFace, color: c.ink, fontSize: 13, height: 1.5);
    Widget step(String head, String words, bool Function(double t) now) => AnimatedBuilder(
      animation: _t,
      builder: (context, child) {
        final on = moving && now(_t.value);
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
            color: on ? c.paper : null,
            border: Border.all(color: on ? c.accent : const Color(0x00000000)),
            borderRadius: BorderRadius.circular(8),
          ),
          child: child,
        );
      },
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$head ',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            TextSpan(text: words),
          ],
        ),
        style: ui,
      ),
    );
    return Row(
      children: [
        ExcludeSemantics(
          child: RepaintBoundary(
            child: CustomPaint(size: phone ? const Size(92, 158) : const Size(210, 128), painter: _DemoPainter(_t, c, phone, widget.foot)),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('ملء الشاشة', style: ui.copyWith(fontSize: 14, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              step('للدخول:', phone ? 'اسحب الصفحة إلى ${widget.foot ? 'أسفل' : 'أعلى'}' : 'اضغط زر ملء الشاشة', (t) => t < .5),
              step('للخروج:', 'اسحب الصفحة إلى ${widget.foot ? 'أعلى' : 'أسفل'}', (t) => t >= .5),
              const SizedBox(height: 6),
              Text('وفي ملء الشاشة: لمسة سريعة على الصفحة تُظهر زر «بحث وتنقّل» وحده.', style: ui.copyWith(fontSize: 12.5, height: 1.7, color: c.muted)),
            ],
          ),
        ),
      ],
    );
  }
}

class _DemoPainter extends CustomPainter {
  _DemoPainter(this.t, this.c, this.phone, this.foot) : super(repaint: t);
  final Animation<double> t;
  final MobinColors c;
  final bool phone, foot;

  /// The value at this moment of a way given by its stops (in hundredths of the round), eased between them as CSS does.
  double _on(List<(double, double)> stops) {
    final p = t.value * 100;
    for (var i = 1; i < stops.length; i++) {
      if (p <= stops[i].$1) {
        final (a, x) = stops[i - 1];
        final (b, y) = stops[i];
        return b == a ? y : x + (y - x) * Curves.ease.transform(((p - a) / (b - a)).clamp(0, 1));
      }
    }
    return stops.last.$2;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final radius = Radius.circular(phone ? 14 : 8), edge = RRect.fromRectAndRadius(Offset.zero & size, radius);
    // (the bar at the foot is the same picture upside down: nothing in it has an up of its own)
    if (foot) {
      canvas.translate(0, size.height);
      canvas.scale(1, -1);
    }
    canvas.save();
    canvas.clipRRect(edge);
    canvas.drawRRect(edge, Paint()..color = c.paper);
    final bar = _on(const [(0, 1), (21, 1), (30, 0), (71, 0), (80, 1), (100, 1)]); // 1: in its place, 0: out of sight
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..color = c.muted;
    void page(double left, double right) {
      final box = Rect.fromLTRB(left, 10 + 20 * bar, right, size.height - 10);
      canvas.drawRRect(
        RRect.fromRectAndRadius(box, const Radius.circular(3)),
        Paint()
          ..style = PaintingStyle.stroke
          ..color = c.mark,
      );
      for (var y = box.top + 11; y < box.bottom - 5; y += 11) {
        canvas.drawLine(Offset(box.left + 7, y), Offset(box.right - 7, y), line..strokeWidth = 1.5);
      }
    }

    if (phone) {
      page(10, size.width - 10);
    } else {
      page(size.width * .14, size.width / 2 - 1);
      page(size.width / 2 + 1, size.width * .86);
    }
    // the bar and its tools
    final top = 2 - 24 * (1 - bar);
    canvas.drawRect(Rect.fromLTWH(0, top, size.width, 21), Paint()..color = c.panel);
    canvas.drawLine(
      Offset(0, top + 21),
      Offset(size.width, top + 21),
      Paint()
        ..color = c.line
        ..strokeWidth = 1,
    );
    void tool(double x, double side, Color color, double width) => canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x, top + 10.5), width: side, height: side), const Radius.circular(2)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..color = color,
    );
    for (var i = 0; i < 5; i++) {
      tool(phone ? 14 + i * 16 : 13 + i * 12, 7, c.muted, 1);
    }
    if (!phone) tool(74, 9, c.accent, 2);
    canvas.restore();
    canvas.drawRRect(
      edge.deflate(1),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = c.ink,
    );
    void finger(Offset at, double seen, [double scale = 1]) {
      if (seen <= 0) return;
      canvas.drawCircle(at, 11 * scale, Paint()..color = c.accent.withValues(alpha: .35 * seen));
      canvas.drawCircle(
        at,
        11 * scale,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = c.accent.withValues(alpha: seen),
      );
    }

    if (phone) {
      final y = _on(const [(0, 119), (10, 119), (23, 50), (60, 50), (73, 119), (100, 119)]);
      finger(Offset(44, y), _on(const [(0, 0), (3, 0), (5, 1), (31, 1), (34, 0), (52, 0), (55, 1), (81, 1), (84, 0), (100, 0)]));
      final seen = _on(const [(0, 0), (4, 0), (6, 1), (35, 1), (38, 0), (53, 0), (56, 1), (85, 1), (88, 0), (100, 0)]);
      if (seen > 0) {
        final up = t.value < .385 ? 1.0 : -1.0;
        Offset at(double x, double y) => Offset(70 + x, 85 + y * up);
        final path = Path()
          ..moveTo(at(0, 20).dx, at(0, 20).dy)
          ..lineTo(at(0, -19).dx, at(0, -19).dy)
          ..moveTo(at(-7, -12).dx, at(-7, -12).dy)
          ..lineTo(at(0, -20).dx, at(0, -20).dy)
          ..lineTo(at(7, -12).dx, at(7, -12).dy);
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..color = c.accent.withValues(alpha: seen),
        );
      }
    } else {
      // to the button, then onto the page, and draws it down (the bar comes back)
      const x = [(0.0, 119.0), (14.0, 74.0), (28.0, 74.0), (42.0, 119.0), (100.0, 119.0)];
      const y = [(0.0, 85.0), (14.0, 14.0), (28.0, 14.0), (42.0, 40.0), (60.0, 40.0), (73.0, 85.0), (100.0, 85.0)];
      const press = [(0.0, 1.0), (17.0, 1.0), (19.0, .75), (21.0, 1.0), (100.0, 1.0)];
      finger(Offset(_on(x), _on(y)), 1, _on(press));
    }
  }

  @override
  bool shouldRepaint(_DemoPainter old) => old.c != c || old.phone != phone || old.foot != foot;
}

/// A line through a few points, its ends round.
class _Lines extends CustomPainter {
  const _Lines(this.color, this.points, this.width);
  final Color color;
  final List<Offset> points;
  final double width;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    Path()..addPolygon(points, false),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color,
  );

  @override
  bool shouldRepaint(_Lines old) => old.color != color || old.points != points;
}

/// The handle's six dots.
class _Grip extends CustomPainter {
  const _Grip(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    for (final x in const [-3.0, 3.0]) {
      for (final y in const [-6.0, 0.0, 6.0]) {
        canvas.drawCircle(size.center(Offset(x, y)), 1.7, Paint()..color = color);
      }
    }
  }

  @override
  bool shouldRepaint(_Grip old) => old.color != color;
}

/// A dashed line round the picture of the bar.
class _Dashed extends CustomPainter {
  const _Dashed(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final way = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(10)).deflate(.5));
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..color = color;
    for (final m in way.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 6) {
        canvas.drawPath(m.extractPath(d, math.min(d + 3, m.length)), pen);
      }
    }
  }

  @override
  bool shouldRepaint(_Dashed old) => old.color != color;
}
