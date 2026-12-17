// One page of the mushaf on a phone held upright: the surah and juz at its head, the printed page between two gold
// lines, and its number at the foot. The sizes are the web app's (body.fit .head, .art, .foot).
import 'package:material_ui/material_ui.dart';

import '../data/meta.dart';
import '../ui/colors.dart';
import '../ui/icons.dart';
import 'page_data.dart';
import 'page_layout.dart';
import 'page_painter.dart';
import 'page_source.dart';

const headHeight = 34.0, footHeight = 30.0;

class PageShell extends StatelessWidget {
  const PageShell({super.key, required this.number, required this.meta, required this.source, required this.colors, required this.width, required this.room, this.marked = false, this.onMark, this.onButtonDown});
  final int number;
  final Meta meta;
  final PageSource source;
  final MobinColors colors;

  /// The page's width and the greatest height of its drawing's frame.
  final double width, room;
  final bool marked;
  final VoidCallback? onMark;

  /// A finger came down on one of the page's own buttons (its tap is the button's, not the page's).
  final VoidCallback? onButtonDown;

  @override
  Widget build(BuildContext context) {
    final pm = meta.page(number), right = number.isOdd; // odd pages sit on the right of the open mushaf
    Widget own(Widget child) => Listener(onPointerDown: (_) => onButtonDown?.call(), child: child);
    final head = TextStyle(fontFamily: 'Amiri', fontSize: 18, color: colors.headInk);
    // (the browser sets this writing one point lower in its line than Flutter does: the 2 points above even it out)
    final surah = own(Padding(padding: const EdgeInsets.only(left: 8, right: 8, top: 2), child: Text(meta.surahName(pm.surahs.first), style: head)));
    final juz = Padding(padding: const EdgeInsets.only(top: 2), child: Text('الجزء ${ar(pm.juz)}', style: head));
    // The page's bookmark sits by the spine: beside the juz on a right-hand page, beside the surah's name on a left-hand one
    final mark = own(Semantics(
      button: true,
      toggled: marked,
      label: 'علامة على الصفحة',
      excludeSemantics: true,
      child: InkResponse(
        onTap: onMark,
        radius: 18,
        child: SizedBox(
          width: 28,
          height: 28,
          child: Center(child: MobinIcon.bookmark.draw(21, marked ? const Color(0xFFC0392B) : colors.headInk, stroke: 1.7, fill: marked ? const Color(0xFFC0392B) : null)),
        ),
      ),
    ));
    return SizedBox(
      width: width,
      child: FutureBuilder<MushafPage>(
        future: source.page(number),
        initialData: source.peek(number), // read ahead by the reader: no moment of «جارٍ تحميل» on a turn
        builder: (context, snap) {
          final page = snap.data;
          final layout = page == null ? null : PageLayout.fit(page, width - 6, room);
          final artHeight = layout?.height ?? room;
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: headHeight,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: right
                        ? [surah, Row(mainAxisSize: MainAxisSize.min, children: [juz, const SizedBox(width: 4), mark])]
                        : [Row(mainAxisSize: MainAxisSize.min, children: [mark, const SizedBox(width: 4), surah]), juz],
                  ),
                ),
              ),
              Container(
                height: artHeight,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                padding: const EdgeInsets.only(bottom: 6),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(color: layout != null && layout.opensWithBanner ? const Color(0x00000000) : colors.mark),
                    bottom: BorderSide(color: colors.mark),
                  ),
                ),
                child: page == null
                    ? Center(
                        child: Text(snap.hasError ? 'تعذّر تحميل الصفحة. أعد المحاولة.' : 'جارٍ تحميل الصفحة…', style: TextStyle(color: colors.muted, fontSize: 15)),
                      )
                    : Semantics(
                        container: true,
                        image: true,
                        label: 'صفحة المصحف $number',
                        child: RepaintBoundary(child: CustomPaint(painter: PagePainter(page, layout!, colors), size: Size.infinite)),
                      ),
              ),
              SizedBox(height: footHeight, child: Center(child: own(_PageNumber(number: number, right: right, colors: colors)))),
            ],
          );
        },
      ),
    );
  }
}

/// The number sits in the middle of the foot, and a small arrow beside its box points to the page's own side of the
/// spread, with the box's shadow falling the same way.
class _PageNumber extends StatelessWidget {
  const _PageNumber({required this.number, required this.right, required this.colors});
  final int number;
  final bool right;
  final MobinColors colors;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'الصفحة $number',
      excludeSemantics: true,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            constraints: const BoxConstraints(minWidth: 44, maxHeight: 24, minHeight: 24),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: colors.paper,
              border: Border.all(color: colors.line),
              borderRadius: BorderRadius.circular(6),
              boxShadow: [BoxShadow(color: const Color.fromRGBO(0, 0, 0, .10), offset: Offset(right ? 2 : -2, 2), blurRadius: 5)],
            ),
            child: Center(widthFactor: 1, child: Text(ar(number), style: TextStyle(fontFamily: 'Amiri', fontSize: 14, height: 1, color: colors.ink))),
          ),
          Positioned(
            top: 7,
            left: right ? null : -7,
            right: right ? -7 : null,
            child: CustomPaint(size: const Size(5, 10), painter: _Arrow(colors.mark, right)),
          ),
        ],
      ),
    );
  }
}

class _Arrow extends CustomPainter {
  _Arrow(this.color, this.right);
  final Color color;
  final bool right;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Path();
    if (right) {
      p
        ..moveTo(0, 0)
        ..lineTo(size.width, size.height / 2)
        ..lineTo(0, size.height);
    } else {
      p
        ..moveTo(size.width, 0)
        ..lineTo(0, size.height / 2)
        ..lineTo(size.width, size.height);
    }
    canvas.drawPath(p..close(), Paint()..color = color);
  }

  @override
  bool shouldRepaint(_Arrow old) => old.color != color || old.right != right;
}
