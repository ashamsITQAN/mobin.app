// The app's one screen: the slim bar, and the printed page filling the rest. Later pages lie to the left.
//
// The page answers the finger as it does in the web app (public/index.html, "Turning by touch" and what follows it):
//  - the finger takes hold of the page and moves it; let go past a quarter of the way (or with a quick flick) and the
//    page leaves and the next one comes in from the other side, otherwise it settles back;
//  - a quick swipe up enters full screen and a swipe down leaves it;
//  - a short tap brings the floating search (and, in full screen, the bar) and puts them away; they step aside again
//    on their own after nine seconds;
//  - two fingers enlarge the page, as the browser's own pinch does for the web app.
import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/meta.dart';
import '../data/store.dart';
import '../ui/colors.dart';
import '../ui/icons.dart';
import '../ui/top_bar.dart';
import 'page_shell.dart';
import 'page_source.dart';

class ReaderScreen extends StatefulWidget {
  const ReaderScreen({super.key, required this.meta, required this.source, required this.store, required this.colors, required this.onTheme});
  final Meta meta;
  final PageSource source;
  final Store store;
  final MobinColors colors;
  final VoidCallback onTheme;

  @override
  State<ReaderScreen> createState() => ReaderScreenState();
}

class _Down {
  _Down(this.at, this.time);
  final Offset at;
  final Duration time; // the touch's own clock
  bool drag = false;
}

class ReaderScreenState extends State<ReaderScreen> with TickerProviderStateMixin {
  late int _page = (int.tryParse(widget.store.get('page', '1')) ?? 1).clamp(widget.meta.first, widget.meta.last);

  /// The page now shown, and whether only the mushaf is shown.
  int get page => _page;
  bool get full => _full;
  bool get dockOn => _dock;
  double get zoom => _zoom.value.getMaxScaleOnAxis();

  // turning
  final _dx = ValueNotifier<double>(0);
  late final _slide = AnimationController(vsync: this);
  VoidCallback? _slideTick;
  _Down? _down;
  bool _busy = false, _onButton = false;
  int _pointers = 0;
  double _stageWidth = 0, _stageHeight = 0;

  // full screen and the floating tools
  bool _full = false, _dock = false;
  Timer? _dockTimer;
  final _barKey = GlobalKey();
  late final _refit = AnimationController(vsync: this, duration: const Duration(milliseconds: 240), value: 1);
  double _refitDy = 0, _refitScale = 1;

  // two fingers
  final _zoom = TransformationController();
  bool _zoomed = false;

  @override
  void initState() {
    super.initState();
    _warm();
    // the tools show themselves once at the start, so a reader knows where they are
    WidgetsBinding.instance.addPostFrameCallback((_) => setDock(true));
  }

  @override
  void dispose() {
    _dockTimer?.cancel();
    _slide.dispose();
    _refit.dispose();
    _zoom.dispose();
    _dx.dispose();
    super.dispose();
  }

  bool _canGo(int dir) => _page + dir >= widget.meta.first && _page + dir <= widget.meta.last;

  /// The pages beside this one are read ahead, so a turn never waits.
  void _warm() {
    for (final n in [_page - 1, _page + 1, _page + 2]) {
      if (n >= widget.meta.first && n <= widget.meta.last) widget.source.page(n).ignore();
    }
  }

  /// Moves the page to [x] from where it stands, at once or over [ms] (ease-out), fading as it goes.
  Future<void> _slideTo(double x, int ms) async {
    _slide.stop();
    if (_slideTick != null) _slide.removeListener(_slideTick!);
    _slideTick = null;
    if (ms == 0 || MediaQuery.disableAnimationsOf(context)) {
      _dx.value = x;
      return;
    }
    final from = _dx.value;
    void tick() => _dx.value = from + (x - from) * Curves.easeOut.transform(_slide.value);
    _slide
      ..duration = Duration(milliseconds: ms)
      ..value = 0
      ..addListener(_slideTick = tick);
    try {
      await _slide.forward().orCancel;
    } on TickerCanceled {
      // another move took over
    }
  }

  /// Turns to the next page (1) or the one before (-1), as the buttons and the keys do: the new page comes in from its side.
  Future<void> go(int dir) async {
    if (_busy || !_canGo(dir)) return;
    _busy = true;
    try {
      await _turn(dir);
    } finally {
      _busy = false;
    }
  }

  Future<void> _turn(int dir) async {
    final w = _stageWidth;
    await _slideTo(dir * w, 100);
    try {
      await widget.source.page(_page + dir);
    } catch (_) {
      // the page says so itself
    }
    if (!mounted) return;
    setState(() => _page += dir);
    widget.store.set('page', '$_page'); // the app opens next time where the reading was
    _warm();
    await _slideTo(-dir * w * 0.45, 0);
    await _slideTo(0, 150);
  }

  void setDock(bool on) {
    _dockTimer?.cancel();
    if (!mounted) return;
    if (on != _dock) setState(() => _dock = on);
    if (on) _dockTimer = Timer(const Duration(seconds: 9), () => setDock(false));
  }

  void setFull(bool on) {
    if (on == _full) return;
    // the page is drawn from where it stood to its new size, as when a bar comes or goes
    final bar = (_barKey.currentContext?.findRenderObject() as RenderBox?)?.size.height ?? 0;
    final before = _stageHeight - 2, after = before + (on ? bar : -bar);
    _refitDy = on ? bar : -bar;
    _refitScale = after > 0 ? before / after : 1;
    setState(() {
      _full = on;
      if (on) {
        _dock = false; // entering full screen puts the bar and the floating tools away; a tap brings them
        _dockTimer?.cancel();
      }
    });
    if (!MediaQuery.disableAnimationsOf(context)) _refit.forward(from: 0);
  }

  void _pointerDown(PointerDownEvent e) {
    _pointers++;
    if (_pointers == 1 && !_busy) {
      _down = _Down(e.position, e.timeStamp);
    } else {
      _giveUp(); // a second finger: the two enlarge the page, they do not turn it
    }
  }

  void _pointerMove(PointerMoveEvent e) {
    final d = _down;
    if (d == null || _busy || _zoomed || _pointers != 1) return;
    final dx = e.position.dx - d.at.dx, dy = e.position.dy - d.at.dy;
    if (!d.drag) {
      if (dx.abs() < 10 || dx.abs() < dy.abs() * 1.2) return;
      d.drag = true;
    }
    _slideTo(_canGo(dx > 0 ? 1 : -1) ? dx : dx * 0.25, 0); // no page on that side: the page barely gives
  }

  Future<void> _pointerUp(PointerUpEvent e) async {
    _pointers = math.max(0, _pointers - 1);
    final d = _down, onButton = _onButton;
    _down = null;
    _onButton = false;
    if (d == null || _busy) return;
    final dx = e.position.dx - d.at.dx, dy = e.position.dy - d.at.dy, ms = (e.timeStamp - d.time).inMilliseconds;
    if (!d.drag) {
      if (_zoomed) return;
      // a finger's quick tap, on nothing that answers a tap of its own
      if (!onButton && dx.abs() < 10 && dy.abs() < 10 && ms < 400) setDock(!_dock);
      // a quick swipe up or down, not from the screen's edges (the system's own gestures)
      final h = MediaQuery.sizeOf(context).height;
      if (ms <= 700 && dy.abs() >= 70 && dy.abs() >= dx.abs() * 1.5 && d.at.dy >= 40 && d.at.dy <= h - 40) {
        if (dy < 0 && !_full) setFull(true);
        if (dy > 0 && _full) setFull(false);
      }
      return;
    }
    final dir = dx > 0 ? 1 : -1, quick = ms < 300 && dx.abs() > 40; // a flick turns the page
    if ((dx.abs() > math.min(110, _stageWidth * 0.25) || quick) && _canGo(dir)) {
      _busy = true;
      try {
        await _turn(dir);
      } finally {
        _busy = false;
      }
    } else {
      await _slideTo(0, 160);
    }
  }

  void _pointerCancel(PointerCancelEvent e) {
    _pointers = math.max(0, _pointers - 1);
    _giveUp();
  }

  void _giveUp() {
    final d = _down;
    _down = null;
    if (d != null && d.drag && !_busy) _slideTo(0, 120);
  }

  void _zoomEnd() {
    // let go at (or near) its own size, the page stands exactly as it was
    if (_zoom.value.getMaxScaleOnAxis() < 1.02) _zoom.value = Matrix4.identity();
    final z = _zoom.value.getMaxScaleOnAxis() > 1.001;
    if (z != _zoomed) setState(() => _zoomed = z);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.colors, meta = widget.meta;
    final bar = TopBar(key: _barKey, colors: c, onTheme: widget.onTheme, full: _full, onFull: () => setFull(false));
    return Scaffold(
      backgroundColor: c.paper,
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                if (!_full) bar,
                Expanded(
                  child: LayoutBuilder(builder: (context, box) {
                    // the page reaches the edges of the screen: 4 points on each side, and 2 spare under its head and foot
                    _stageWidth = box.maxWidth;
                    _stageHeight = box.maxHeight;
                    final width = box.maxWidth - 8, room = box.maxHeight - headHeight - footHeight - 2;
                    return Listener(
                      behavior: HitTestBehavior.opaque,
                      onPointerDown: _pointerDown,
                      onPointerMove: _pointerMove,
                      onPointerUp: _pointerUp,
                      onPointerCancel: _pointerCancel,
                      child: InteractiveViewer(
                        transformationController: _zoom,
                        minScale: 1,
                        maxScale: 5,
                        panEnabled: _zoomed,
                        onInteractionUpdate: (_) {
                          if (!_zoomed && _zoom.value.getMaxScaleOnAxis() > 1.001) setState(() => _zoomed = true);
                        },
                        onInteractionEnd: (_) => _zoomEnd(),
                        child: Center(
                          child: AnimatedBuilder(
                            animation: Listenable.merge([_dx, _refit]),
                            builder: (context, child) {
                              // (the same widgets always, whatever the numbers: were one added or taken away as the
                              // page starts to move, the page under it would be made anew, and show itself loading)
                              final x = _dx.value, t = const Cubic(.2, .7, .3, 1).transform(_refit.value);
                              return Transform.translate(
                                offset: Offset(x, 0),
                                child: Opacity(
                                  opacity: x == 0 ? 1 : math.max(0.35, 1 - x.abs() / (_stageWidth * 1.4)),
                                  child: Transform(
                                    alignment: Alignment.topCenter,
                                    transform: Matrix4.identity()
                                      ..translateByDouble(0, _refitDy * (1 - t), 0, 1)
                                      ..scaleByDouble(1, _refitScale + (1 - _refitScale) * t, 1, 1),
                                    child: child,
                                  ),
                                ),
                              );
                            },
                            child: PageShell(
                              key: ValueKey(_page),
                              number: _page,
                              meta: meta,
                              source: widget.source,
                              colors: c,
                              width: width,
                              room: room,
                              onButtonDown: () => _onButton = true,
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ],
            ),
            // In full screen a tap brings the bar back over the page for a while, with the floating search.
            if (_full && _dock)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOut,
                  builder: (context, t, child) => Opacity(opacity: t, child: Transform.translate(offset: Offset(0, -12 * (1 - t)), child: child)),
                  child: DecoratedBox(
                    decoration: const BoxDecoration(boxShadow: [BoxShadow(color: Color.fromRGBO(0, 0, 0, .18), offset: Offset(0, 6), blurRadius: 18)]),
                    child: bar,
                  ),
                ),
              ),
            // above the lower gold line and the page number
            Positioned(
              right: 10,
              bottom: 46,
              child: IgnorePointer(
                ignoring: !_dock,
                child: AnimatedOpacity(opacity: _dock ? 1 : 0, duration: const Duration(milliseconds: 160), child: _SearchButton(colors: c)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchButton extends StatelessWidget {
  const _SearchButton({required this.colors});
  final MobinColors colors;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'البحث والتنقل',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: colors.accent,
          border: Border.all(color: colors.accent),
          borderRadius: BorderRadius.circular(999),
          boxShadow: const [BoxShadow(color: Color.fromRGBO(0, 0, 0, .18), offset: Offset(0, 3), blurRadius: 12)],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            MobinIcon.search.draw(21, colors.paper),
            const SizedBox(width: 7),
            Text('بحث وتنقّل', style: TextStyle(fontSize: 14, height: 1, color: colors.paper)),
          ],
        ),
      ),
    );
  }
}
