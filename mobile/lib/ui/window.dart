// What the app's windows share (the web app's .modal, .sh-top, .sh-close, .btn, input.sw and select): the frame, the
// head with its title and its way out, the plain button, the switch one slides, and the box that opens a list.
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import 'colors.dart';
import 'exact_text.dart';
import 'on_point.dart';

const windowFace = 'IBM Plex Sans Arabic';

/// The frame of a window standing over the page.
BoxDecoration windowFrame(MobinColors c) => BoxDecoration(
  color: c.panel,
  border: Border.all(color: c.line),
  borderRadius: BorderRadius.circular(14),
  boxShadow: const [BoxShadow(color: Color.fromRGBO(0, 0, 0, .28), offset: Offset(0, 12), blurRadius: 33.77)],
);

/// A square button of a window's head: its way out («×»), its help («؟»).
class CornerButton extends StatelessWidget {
  const CornerButton({super.key, required this.sign, required this.label, required this.colors, required this.onTap, this.size = 18, this.color, this.weight = FontWeight.w400});
  final String sign, label;
  final MobinColors colors;
  final VoidCallback onTap;
  final double size;
  final Color? color;
  final FontWeight weight;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        width: 34,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          border: Border.all(color: colors.line),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          sign,
          style: TextStyle(fontFamily: windowFace, fontSize: size, height: 1, color: color ?? colors.ink, fontWeight: weight),
        ),
      ),
    ),
  );
}

/// A window's head: its title (or [lead], a title drawn by the window itself), a line under it, and its buttons.
class WindowTop extends StatelessWidget {
  const WindowTop({super.key, this.title, this.lead, this.sub, required this.colors, required this.buttons});
  final String? title, sub;
  final Widget? lead;
  final MobinColors colors;
  final List<Widget> buttons;

  @override
  Widget build(BuildContext context) {
    final c = colors, ui = TextStyle(fontFamily: windowFace, color: c.ink, fontWeight: FontWeight.w400);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                lead ?? ExactText(title ?? '', style: ui.copyWith(fontSize: 18, fontWeight: FontWeight.w600), lineHeight: 27),
                if (sub != null) ExactText(sub!, style: ui.copyWith(fontSize: 13, color: c.muted), lineHeight: 19),
              ],
            ),
          ),
          for (final b in buttons) ...[const SizedBox(width: 10), b],
        ],
      ),
    );
  }
}

/// A plain button (the web app's .btn): the main one of its row filled in the accent; one that cannot be pressed
/// now is dimmed, and says [why] when it is touched all the same.
class PlainButton extends StatelessWidget {
  const PlainButton(
    this.name, {
    super.key,
    required this.colors,
    required this.onTap,
    this.main = false,
    this.off = false,
    this.why = '',
    this.side = 12,
    this.danger = false,
    this.accent = false,
    this.height = 33,
    this.line = 19,
  });
  final String name, why;

  /// Its height, and its words' line (19 as a .btn's own; a .btn in a box of a taller line takes that line).
  final double height, line;
  final MobinColors colors;
  final VoidCallback? onTap;
  final bool main, off, danger;

  /// Drawn in the accent, its line and its words, on the paper (the welcome round's «جرّبه»).
  final bool accent;
  final double side;

  @override
  Widget build(BuildContext context) {
    final c = colors;
    return Semantics(
      button: true,
      enabled: !off,
      label: name,
      hint: off && why.isNotEmpty ? why : null,
      excludeSemantics: true,
      child: Opacity(
        opacity: off ? .45 : 1,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: off ? null : onTap,
          child: GroundOnPoint(
            color: main ? c.accent : c.paper,
            line: main || accent ? c.accent : (danger ? c.gharib : c.line),
            radius: 8,
            height: height,
            padding: EdgeInsets.symmetric(horizontal: side),
            child: SizedBox(
              child: Center(
                widthFactor: 1,
                child: ExactText(
                  name,
                  style: TextStyle(
                    fontFamily: windowFace,
                    fontSize: 13,
                    color: main ? c.panel : (danger ? c.gharib : (accent ? c.accent : c.ink)),
                    fontWeight: main ? FontWeight.w600 : FontWeight.w400,
                  ),
                  lineHeight: line,
                  hug: true,
                  onPoint: true,
                  oneLine: true,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A switch one slides: 44 by 26 (or [small], 40 by 24). Its knob stands 3 under the top and 3 from the start when
/// off, 21 from the start when on (in the small one it then passes the end by one point, as on the web).
class SlideSwitch extends StatelessWidget {
  const SlideSwitch({super.key, required this.on, required this.colors, this.small = false});
  final bool on, small;
  final MobinColors colors;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 150),
    width: small ? 40 : 44,
    height: small ? 24 : 26,
    decoration: BoxDecoration(color: on ? colors.accent : colors.line, borderRadius: BorderRadius.circular(999)),
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        AnimatedPositionedDirectional(
          duration: const Duration(milliseconds: 150),
          top: 3,
          start: on ? 21 : 3,
          width: 20,
          height: 20,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colors.paper,
              boxShadow: const [BoxShadow(color: Color.fromRGBO(0, 0, 0, .3), offset: Offset(0, 1), blurRadius: 1.73)],
            ),
          ),
        ),
      ],
    ),
  );
}

/// «مفعّل ✓» or «موقوف» beside a switch (the web app's .tile-st): its state in a word, not by the switch's colour and side
/// alone. The tick is drawn, so it is the same sign on every device. [minWidth] is the web's 3.6em; 0 where the web sets none.
class SwitchWord extends StatelessWidget {
  const SwitchWord({super.key, required this.on, required this.colors, this.minWidth = 43.2, this.wordKey});
  final bool on;
  final Key? wordKey;
  final MobinColors colors;
  final double minWidth;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(minWidth: minWidth),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          on ? 'مفعّل' : 'موقوف',
          key: wordKey,
          style: TextStyle(fontFamily: windowFace, fontSize: 12, height: 1.5, color: on ? colors.ink : colors.muted, fontWeight: on ? FontWeight.w600 : FontWeight.w400),
        ),
        if (on) ...[const SizedBox(width: 4), CustomPaint(size: const Size(8.5, 18), painter: _TickSign(colors.ink))],
      ],
    ),
  );
}

/// The tick after «مفعّل».
class _TickSign extends CustomPainter {
  const _TickSign(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    Path()
      ..moveTo(.7, 9.4)
      ..lineTo(3.2, 11.9)
      ..lineTo(8, 6.6),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = color,
  );

  @override
  bool shouldRepaint(_TickSign old) => old.color != color;
}

/// The small arrow of a box that opens a list.
class Chevron extends CustomPainter {
  Chevron(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      Path()
        ..moveTo(.9, .9)
        ..lineTo(size.width / 2, size.height - .9)
        ..lineTo(size.width - .9, .9),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.miter,
    );
  }

  @override
  bool shouldRepaint(Chevron old) => old.color != color;
}

/// A box that shows the choice made and opens the list of choices (a browser's select): the choice's words 11 from
/// the box's start (10 inside its line), the arrow 3.5 from its end.
class ChoiceBox extends StatelessWidget {
  const ChoiceBox({
    super.key,
    required this.shown,
    required this.label,
    required this.colors,
    required this.onTap,
    this.height = 38,
    this.size = 15,
    this.line = 22,
    this.off = false,
    this.start = 10,
    this.fill,
  });
  final String shown, label;
  final MobinColors colors;
  final VoidCallback onTap;
  final double height, size, line, start;
  final bool off;
  final Color? fill;

  @override
  Widget build(BuildContext context) {
    final c = colors;
    return Semantics(
      button: true,
      enabled: !off,
      label: label,
      value: shown,
      excludeSemantics: true,
      child: Opacity(
        opacity: off ? .45 : 1,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: off
              ? null
              : () {
                  FocusManager.instance.primaryFocus?.unfocus();
                  onTap();
                },
          child: GroundOnPoint(
            color: fill ?? c.paper,
            line: c.line,
            radius: 8,
            height: height,
            padding: EdgeInsetsDirectional.only(start: start, end: 2.5),
            child: SizedBox(
              child: Row(
                children: [
                  Expanded(
                    child: ClipRect(
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: ExactText(
                          shown,
                          style: TextStyle(fontFamily: windowFace, fontSize: size, color: c.ink, fontWeight: FontWeight.w400),
                          lineHeight: line,
                          hug: true,
                          onPoint: true,
                          oneLine: true,
                        ),
                      ),
                    ),
                  ),
                  // (the arrow goes with the box's own edge: a browser sets it half a point under the middle)
                  OnPoint(
                    at: -(height - 5.5) / 2,
                    child: Transform.translate(
                      offset: const Offset(0, .25),
                      child: CustomPaint(size: const Size(9, 5.5), painter: Chevron(c.ink)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The list a [ChoiceBox] opens, in the middle of the screen as a phone shows a browser's list: every choice on a
/// row of its own, the one chosen on the accent's tint with a tick, in sight when the list opens.
class ChoiceList extends StatefulWidget {
  const ChoiceList({super.key, required this.title, required this.choices, required this.chosen, required this.colors, required this.onPick, required this.onClose, this.off = const {}});
  final String title;

  /// Each choice: what is kept, and what is shown.
  final List<(String, String)> choices;
  final String chosen;

  /// The choices that cannot be made now.
  final Set<String> off;
  final MobinColors colors;
  final ValueChanged<String> onPick;
  final VoidCallback onClose;

  static const row = 44.0;

  @override
  State<ChoiceList> createState() => _ChoiceListState();
}

class _ChoiceListState extends State<ChoiceList> {
  ScrollController? _scroll;

  @override
  void dispose() {
    _scroll?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.colors, ui = TextStyle(fontFamily: windowFace, color: c.ink, fontWeight: FontWeight.w400);
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      label: widget.title,
      explicitChildNodes: true,
      child: Container(
        decoration: windowFrame(c),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            WindowTop(
              title: widget.title,
              colors: c,
              buttons: [CornerButton(key: const ValueKey('choice-close'), sign: '×', label: 'إغلاق', colors: c, onTap: widget.onClose)],
            ),
            Flexible(
              child: LayoutBuilder(
                builder: (context, box) {
                  // (the one chosen stands in the middle of the list as it opens)
                  final at = widget.choices.indexWhere((x) => x.$1 == widget.chosen), all = widget.choices.length * ChoiceList.row + 10;
                  _scroll ??= ScrollController(
                    initialScrollOffset: at < 0 || !box.maxHeight.isFinite
                        ? 0
                        : (at * ChoiceList.row - (box.maxHeight - ChoiceList.row) / 2).clamp(0, (all - box.maxHeight).clamp(0, double.infinity)).toDouble(),
                  );
                  return ListView.builder(
                    controller: _scroll,
                    shrinkWrap: true,
                    padding: const EdgeInsets.only(bottom: 10),
                    itemExtent: ChoiceList.row,
                    itemCount: widget.choices.length,
                    itemBuilder: (context, i) {
                      final (value, shown) = widget.choices[i];
                      final on = value == widget.chosen, off = widget.off.contains(value);
                      return Semantics(
                        button: true,
                        selected: on,
                        enabled: !off,
                        label: shown,
                        excludeSemantics: true,
                        child: GestureDetector(
                          key: ValueKey('choice-$value'),
                          behavior: HitTestBehavior.opaque,
                          onTap: off ? null : () => widget.onPick(value),
                          child: Container(
                            color: on ? c.tint : null,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Opacity(
                              opacity: off ? .45 : 1,
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      shown,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: ui.copyWith(fontSize: 15, height: 20 / 15, fontWeight: on ? FontWeight.w600 : FontWeight.w400),
                                    ),
                                  ),
                                  // (the one chosen says so by a sign, not by its ground alone)
                                  if (on)
                                    Text(
                                      '✓',
                                      style: ui.copyWith(fontSize: 15, height: 20 / 15, color: c.accent, fontWeight: FontWeight.w700),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tells how tall its child is, whenever that changes (after the frame it changed in).
class HeightOf extends SingleChildRenderObjectWidget {
  const HeightOf({super.key, required this.onHeight, super.child});
  final ValueChanged<double> onHeight;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderHeightOf(onHeight);

  @override
  void updateRenderObject(BuildContext context, covariant RenderObject renderObject) => (renderObject as _RenderHeightOf).onHeight = onHeight;
}

class _RenderHeightOf extends RenderProxyBox {
  _RenderHeightOf(this.onHeight);
  ValueChanged<double> onHeight;
  double? _told;

  @override
  void performLayout() {
    super.performLayout();
    final h = size.height;
    if (h == _told) return;
    _told = h;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (attached) onHeight(h);
    });
  }
}

/// A box (its colour, the line round it, its corners) whose ground is drawn with its upper and lower edges on whole
/// points of their places under a [PointOrigin], as a browser sets a box's edges; what is in it is not moved. Its
/// [padding] is counted inside the line, as a web page counts it.
class GroundOnPoint extends StatelessWidget {
  const GroundOnPoint({
    super.key,
    this.color,
    this.line,
    this.thick = 1,
    required this.radius,
    this.padding = EdgeInsets.zero,
    this.width,
    this.height,
    this.alignment,
    this.across = false,
    this.child,
  });
  final Color? color, line;

  /// The left and right edges are set on whole points too (a box whose width is broken).
  final bool across;
  final double thick, radius;
  final EdgeInsetsGeometry padding;
  final double? width, height;
  final AlignmentGeometry? alignment;
  final Widget? child;

  @override
  Widget build(BuildContext context) => EdgesOnPoint(
    across: across,
    ground: (canvas, box) {
      final edge = RRect.fromRectAndRadius(box, Radius.circular(radius));
      if (color != null) canvas.drawRRect(edge, Paint()..color = color!);
      if (line != null) canvas.drawDRRect(edge, edge.deflate(thick), Paint()..color = line!);
    },
    child: Container(width: width, height: height, alignment: alignment, padding: padding.add(EdgeInsets.all(line == null ? 0 : thick)), child: child),
  );
}

/// A box that is ticked or not, as the browser the app is held against draws one 18 points square: empty with a grey
/// line round it, or filled in the accent with a tick.
class CheckSign extends CustomPainter {
  const CheckSign(this.on, this.colors);
  final bool on;
  final MobinColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final box = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(2));
    final ground = colors.dark ? const Color(0xFF3B3B3B) : const Color(0xFFFFFFFF);
    if (!on) {
      canvas.drawRRect(box, Paint()..color = colors.dark ? const Color(0xFF858585) : const Color(0xFF767676));
      canvas.drawRRect(box.deflate(1), Paint()..color = ground);
      return;
    }
    canvas.drawRRect(box, Paint()..color = colors.accent);
    final w = size.width, h = size.height;
    canvas.drawPath(
      Path()
        ..moveTo(w * .2, h / 2)
        ..relativeLineTo(w * .2, h * .2)
        ..lineTo(w * .8, h * .2),
      Paint()
        ..color = ground
        ..style = PaintingStyle.stroke
        ..strokeWidth = h * .16,
    );
  }

  @override
  bool shouldRepaint(CheckSign old) => old.on != on || old.colors != colors;
}

/// The browser's confirm(), in the app's own look: true when the reader said yes. The yes is red when it takes
/// something away ([danger]), in the accent otherwise.
Future<bool> askYesNo(BuildContext context, MobinColors c, String question, String yes, {bool danger = true}) async {
  final ui = TextStyle(fontFamily: windowFace, color: c.ink, fontWeight: FontWeight.w400);
  final ground = danger ? const Color(0xFFC62828) : c.accent;
  final said = await showDialog<bool>(
    context: context,
    barrierColor: const Color(0x66000000),
    builder: (context) => Directionality(
      textDirection: TextDirection.rtl,
      child: Center(
        child: Container(
          key: const ValueKey('confirm'),
          width: 300,
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
          decoration: BoxDecoration(
            color: c.panel,
            border: Border.all(color: c.line),
            borderRadius: BorderRadius.circular(14),
            boxShadow: const [BoxShadow(color: Color.fromRGBO(0, 0, 0, .28), offset: Offset(0, 12), blurRadius: 33.77)],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ExactText(question, style: ui.copyWith(fontSize: 15), lineHeight: 24),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  PlainButton('إلغاء', key: const ValueKey('confirm-no'), colors: c, onTap: () => Navigator.of(context).pop(false)),
                  const SizedBox(width: 8),
                  GestureDetector(
                    key: const ValueKey('confirm-yes'),
                    onTap: () => Navigator.of(context).pop(true),
                    child: GroundOnPoint(
                      color: ground,
                      line: ground,
                      radius: 8,
                      height: 33,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Center(
                        widthFactor: 1,
                        child: ExactText(
                          yes,
                          style: ui.copyWith(fontSize: 13, color: const Color(0xFFFFFFFF), fontWeight: FontWeight.w600),
                          lineHeight: 19,
                          hug: true,
                          onPoint: true,
                          oneLine: true,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
  return said ?? false;
}
