// One page of the mushaf on a phone held upright (and [BoxedPage] on a wider screen): the surah and juz at its head, the printed page between two gold
// lines, and its number at the foot. The sizes are the web app's (body.fit .head, .art, .foot).
import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/meta.dart';
import '../ui/colors.dart';
import '../ui/icons.dart';
import '../ui/ornament.dart';
import '../ui/themes.dart';
import 'page_data.dart';
import 'page_flow.dart';
import 'margin_tabs.dart';
import 'page_hits.dart';
import 'page_layout.dart';
import 'page_painter.dart';
import 'page_source.dart';

const headHeight = 34.0, footHeight = 30.0;

/// The page as it is on the screen at this moment: which page, how it is set out, and the box it is drawn in.
class PageFace {
  final key = GlobalKey();
  MushafPage? page;
  PageLayout? layout;

  void show(MushafPage? page, PageLayout? layout) {
    this.page = page;
    this.layout = layout;
  }

  PageHits? get hits => page == null || layout == null ? null : PageHits.of(page!, layout!);

  /// Where a point of the drawing is on the screen.
  Offset? onScreen(Offset drawing) {
    final box = key.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize || layout == null) return null;
    final origin = PagePainter.toDrawing(Offset.zero, box.size, layout!), one = PagePainter.toDrawing(const Offset(1, 1), box.size, layout!);
    return box.localToGlobal(Offset((drawing.dx - origin.dx) / (one.dx - origin.dx), (drawing.dy - origin.dy) / (one.dy - origin.dy)));
  }

  /// What of the page lies under a point of the screen: a [Hit] (a word, an ayah's number), a [SurahBanner], or nothing.
  Object? at(Offset global) {
    final box = key.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize || page == null || layout == null) return null;
    final local = box.globalToLocal(global);
    if (!(Offset.zero & box.size).contains(local)) return null;
    return PageHits.of(page!, layout!).at(PagePainter.toDrawing(local, box.size, layout!));
  }
}

class PageShell extends StatelessWidget {
  const PageShell({
    super.key,
    required this.number,
    required this.meta,
    required this.source,
    required this.colors,
    required this.side,
    required this.top,
    required this.bottom,
    required this.room,
    this.leaf = false,
    this.headShift = 0,
    this.lit = PageLit.none,
    this.face,
    this.marked = false,
    this.onMark,
    this.onSurah,
    this.onNumber,
    this.onButtonDown,
    this.nextWord = false,
    this.clock,
    this.framed = false,
    this.moving = false,
  });
  final int number;
  final Meta meta;
  final PageSource source;

  /// The page stands in its theme's border; and the room it has is opening or closing at this moment.
  final bool framed, moving;

  /// The hour in the head, while the phone's own clock is put away.
  final HeadClock? clock;

  /// «مفتاح الصفحة التالية»: the first word of the page after this one, at the foot's left corner.
  final bool nextWord;
  final MobinColors colors;

  /// «شكل الكتاب»: the page is a leaf of a book lying on a table (Ahmad, 26 Dec 2026: «هل يمكن أن يكون تشغيل شكل الكتاب
  /// هكذا»، «وضع حد للصفحات سيجعل الأمر أكثر جمالا»). The leaf reaches the screen's edge at the spine and stops [leafOuter]
  /// short of the other, where the edges of the leaves under it show; its outer corners are round; it darkens toward the
  /// spine over its own height; the
  /// table is the reader's to draw: [side] is not used, and [top] and [bottom] say where the leaf begins and ends.
  final bool leaf;

  /// What of the table shows past a leaf's outer edge (the web app's 13px of the stage's padding).
  static const leafOuter = 13.0;

  /// The page lies in the whole of the space given to it, this far in from its sides, its top and its bottom; [room] is
  /// the height that leaves for its drawing's frame.
  ///
  /// The head and the drawing are placed from the top, the lower gold line and the foot from the bottom. So when [top]
  /// changes step by step (the bar's room opening or closing), what is at the foot is set by nothing that changes, and
  /// is drawn the same to the last dot: placed from the top like the rest, the foot's edges came out a shade different
  /// in some frames, their place being a sum that is not always the same in its last digit.
  final double side, top, bottom, room;

  /// How far the head's words are moved to stand on a whole point, as the browser sets them: nothing while the page's
  /// top is a whole number of points; when it is not (a bar at the foot whose height is not whole), the browser's words
  /// go to the nearest whole point, a whole point away from where they stood.
  final double headShift;
  final bool marked;
  final VoidCallback? onMark;

  /// What is shaded on the page.
  final PageLit lit;

  /// Told what the page shows, so a touch on the screen can be read as a place on the page.
  final PageFace? face;

  /// The surah's name at the head and the page's number at the foot are buttons: a plain tap opens them.
  final VoidCallback? onSurah, onNumber;

  /// A finger came down on one of the page's own buttons (its tap is the button's, not the page's).
  final VoidCallback? onButtonDown;

  /// The head: the surah's side, the juz's, and between them the hour while there is one. [from]: how far in from the
  /// screen's left edge the head begins.
  /// [stacked]: the hour in two lines, for the drawn names leave it little room on a phone («الساعة فوق بعضها»).
  Widget _headRow(Widget surah, Widget juz, {required TextStyle style, required double from, required bool stacked}) {
    final hour = clock;
    if (hour == null) return Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [surah, juz]);
    final h = hour.hole;
    return CustomMultiChildLayout(
      delegate: _HeadPlaces(h == null ? null : (h.left - from, h.right - from)),
      children: [
        LayoutId(id: 'surah', child: surah),
        LayoutId(id: 'juz', child: juz),
        LayoutId(
          id: 'clock',
          child: Padding(
            padding: EdgeInsets.only(top: stacked ? 0 : 2),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: _ClockText(now: hour.now, style: style, stacked: stacked),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final pm = meta.page(number), right = number.isOdd; // odd pages sit on the right of the open mushaf
    Widget own(Widget child) => Listener(onPointerDown: (_) => onButtonDown?.call(), child: child);
    final head = TextStyle(fontFamily: 'Amiri', fontSize: 18, color: colors.headInk);
    // (the browser sets this writing one point lower in its line than Flutter does: the 2 points above even it out)
    // (open in the window, the name stands on the accent's tint, in the accent colour: .head button.sel)
    Widget surahAt(double nameHeight) => own(
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onSurah,
        child: DecoratedBox(
          decoration: BoxDecoration(color: lit.head ? colors.tintStrong : null, borderRadius: BorderRadius.circular(6)),
          // (drawn, the name is as large as the name drawn inside the page, and the head as high as it needs)
          child: HeadName(
            source: source,
            surah: pm.surahs.first,
            written: meta.surahName(pm.surahs.first),
            style: lit.head ? head.copyWith(color: colors.accent) : head,
            height: nameHeight,
            drawnPadding: const EdgeInsets.symmetric(horizontal: 6),
            writtenPadding: const EdgeInsets.only(left: 8, right: 8, top: 2),
            writtenShift: headShift,
          ),
        ),
      ),
    );
    // ([writ] is the size of this writing: 18, or more beside a large drawn name, see [headWrit])
    Widget juzAt(double writ, double nameHeight) => HeadName(
      key: const ValueKey('head-juz'),
      source: source,
      surah: pm.juz,
      juz: true,
      written: 'الجزء ${ar(pm.juz)}',
      style: writ == 18 ? head : head.copyWith(fontSize: writ),
      height: nameHeight,
      drawnPadding: const EdgeInsets.symmetric(horizontal: 4),
      writtenPadding: const EdgeInsets.only(top: 2),
      writtenShift: headShift,
    );
    // The page's bookmark sits by the spine: beside the juz on a right-hand page, beside the surah's name on a left-hand one
    Widget mark(GlobalKey key, double writ) => own(
      Semantics(
        button: true,
        toggled: marked,
        label: 'علامة على الصفحة',
        excludeSemantics: true,
        child: GestureDetector(
          key: const ValueKey('pmark'),
          behavior: HitTestBehavior.opaque,
          onTap: onMark,
          child: SizedBox(
            key: key,
            width: 28 * writ / 18,
            height: 28 * writ / 18,
            child: Center(
              child: MobinIcon.bookmark.draw(21 * writ / 18, marked ? ribbonRed : colors.headInk, stroke: 1.7 * writ / 18, fill: marked ? ribbonRed : null),
            ),
          ),
        ),
      ),
    );
    return RibbonHost(
      marked: marked,
      bottom: bottom,
      builder: (markKey) => FutureBuilder<MushafPage>(
        future: source.page(number),
        initialData: source.peek(number), // read ahead by the reader: no moment of «جارٍ تحميل» on a turn
        builder: (context, snap) => LayoutBuilder(
          builder: (context, box) {
            final page = snap.data;
            // (the head grows only for a drawn name: a written one stands in the 34 points as it always did)
            // (a leaf: nothing at the spine and [leafOuter] at its other edge, and its drawing 3 further in on that side)
            final left = leaf ? (right ? 0.0 : leafOuter) : side, rightSide = leaf ? (right ? leafOuter : 0.0) : side;
            final artLeft = left + (leaf && !right ? 6 : 3), artRight = rightSide + (leaf && right ? 6 : 3);
            // (the head goes by the page's width less 6, as the web app's does; the drawing by its own)
            final headWidth = box.maxWidth - left - rightSide - 6, artWidth = box.maxWidth - artLeft - artRight;
            final headH = source.drawsNames ? fitHead(headWidth) : headHeight;
            // (the theme's border goes round the page's writing, from the head to the foot and from side to side)
            final around = Size((box.maxWidth - left - rightSide).roundToDouble(), box.maxHeight - top - headH - bottom - footHeight); // (not rounded at each step: its foot would tremble)
            final stand = framed ? wearing?.border?.stand(around.width, around.height) : null, border = stand?.room(around.width);
            // (the drawing's own room: inside the gold line above and the 7 points clear below)
            final artRoom = border == null
                ? Size(artWidth, box.maxHeight - top - headH - bottom - footHeight - 8)
                : Size(box.maxWidth - left - rightSide - 2 * border.dx, box.maxHeight - top - headH - bottom - footHeight - 2 * border.dy);
            final layout = page == null ? null : PageLayout.fit(page, artRoom.width, border == null ? room : artRoom.height);
            final nameH = layout == null || artRoom.height <= 0 ? math.min(headH, nameHigh(headWidth, fit: true)) : nameFit(layout.viewBox, artRoom, headH);
            final surah = surahAt(nameH), writ = source.drawsNames ? headWrit(nameH, 18) : 18.0, juz = juzAt(writ, nameH);
            face?.show(page, layout);
            return Stack(
              children: [
                if (leaf)
                  Positioned(
                    key: const ValueKey('leaf'),
                    top: top,
                    bottom: bottom,
                    left: left,
                    right: rightSide,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.leafPaper,
                        borderRadius: right ? const BorderRadius.horizontal(right: Radius.circular(15)) : const BorderRadius.horizontal(left: Radius.circular(15)),
                        // (a soft shadow on the table, then three leaves under this one, the lowest first: each an edge's
                        // line with a line of paper before it)
                        boxShadow: [
                          BoxShadow(color: const Color.fromRGBO(0, 0, 0, .28), offset: Offset(right ? 12 : -12, 3), blurRadius: 7.79),
                          for (final x in const [9.0, 8.0, 6.0, 5.0, 3.0, 2.0]) BoxShadow(color: x % 3 == 0 ? colors.leafEdge : colors.leafUnder, offset: Offset(right ? x : -x, 0)),
                        ],
                      ),
                    ),
                  ),
                Positioned(
                  key: const ValueKey('page-head'),
                  top: top,
                  left: left,
                  right: rightSide,
                  height: headH,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: _headRow(
                      right ? surah : Row(mainAxisSize: MainAxisSize.min, children: [mark(markKey, writ), const SizedBox(width: 4), surah]),
                      right ? Row(mainAxisSize: MainAxisSize.min, children: [juz, const SizedBox(width: 4), mark(markKey, writ)]) : juz,
                      style: writ == 18 ? head : head.copyWith(fontSize: writ),
                      from: left + 10,
                      stacked: source.drawsJuz && headWidth < 600,
                    ),
                  ),
                ),
                // the drawing's frame: a gold line above (none over a surah's banner), and 6 points clear above the lower one
                if (border != null)
                  Positioned(
                    key: const ValueKey('page-border'),
                    top: top + headH,
                    left: left,
                    width: around.width,
                    height: around.height,
                    child: PageBorder(art: wearing!, stand: stand!, dark: colors.dark, moving: moving),
                  ),
                Positioned(
                  key: const ValueKey('page-art'),
                  top: top + headH + (border?.dy ?? 0),
                  bottom: bottom + footHeight + (border?.dy ?? 0),
                  left: border == null ? artLeft : left + border.dx,
                  right: border == null ? artRight : rightSide + border.dx,
                  child: Container(
                    padding: border != null ? null : const EdgeInsets.only(bottom: 7),
                    decoration: border != null ? null : BoxDecoration(
                      border: Border(top: BorderSide(color: layout != null && layout.opensWithBanner ? const Color(0x00000000) : colors.mark)),
                    ),
                    child: page == null
                        ? Center(
                            child: Text(snap.hasError ? 'تعذّر تحميل الصفحة. أعد المحاولة.' : 'جارٍ تحميل الصفحة…', style: TextStyle(color: colors.muted, fontSize: 15)),
                          )
                        : Semantics(
                            container: true,
                            image: true,
                            label: 'صفحة المصحف $number',
                            child: RepaintBoundary(
                              child: CustomPaint(key: face?.key, painter: PagePainter(page, layout!, colors, lit), size: Size.infinite),
                            ),
                          ),
                  ),
                ),
                if (border == null)
                  Positioned(
                    bottom: bottom + footHeight,
                    left: artLeft,
                    right: artRight,
                    height: 1,
                    child: ColoredBox(color: colors.mark),
                  ),
                Positioned(
                  key: const ValueKey('page-foot'),
                  bottom: bottom,
                  left: left,
                  right: rightSide,
                  height: footHeight,
                  child: Center(
                    child: own(
                      GestureDetector(
                        key: const ValueKey('pnum'),
                        behavior: HitTestBehavior.opaque,
                        onTap: onNumber,
                        child: _PageNumber(number: number, colors: colors, open: lit.foot, noted: lit.ground.page(number)),
                      ),
                    ),
                  ),
                ),
                if (nextWord)
                  Positioned(
                    bottom: bottom,
                    left: left + 9,
                    height: footHeight,
                    child: Center(
                      child: NextWord(source: source, number: number, last: meta.pages.length, colors: colors, scale: .86, room: const Size(120, footHeight - 5)),
                    ),
                  ),
                // the leaf darkens toward the spine, as an open book does: a tenth of its width, from its top to its foot
                if (leaf)
                  Positioned(
                    key: const ValueKey('spine'),
                    top: top,
                    bottom: bottom,
                    left: right ? 0 : null,
                    right: right ? null : 0,
                    width: (box.maxWidth - leafOuter) * .1,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: right ? Alignment.centerLeft : Alignment.centerRight,
                            end: right ? Alignment.centerRight : Alignment.centerLeft,
                            colors: const [Color.fromRGBO(0, 0, 0, .22), Color.fromRGBO(0, 0, 0, .07), Color.fromRGBO(0, 0, 0, 0)],
                            stops: const [0, .3, 1],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// What a border planned for a page's place [box] takes from each of its sides (the web app's ornRoom); nothing where there is none.
Offset? _borderRoom(OrnArt? art, Size box) {
  final inside = art?.border?.plan(box.width, box.height)?.inside;
  return inside == null ? null : Offset(inside.left.ceilToDouble() + 1, inside.top.ceilToDouble() + 1);
}

/// The page on a screen wider than a phone held upright (the web app's .page): a box with a line round it and round
/// corners, its leaves' edges showing on its outer side; a head with the surah and the juz; the printed page whole
/// between two gold lines, [artHeight] high (the lines included); and a foot with the page's number ([boxHead], [boxFoot]).
class BoxedPage extends StatelessWidget {
  const BoxedPage({
    super.key,
    required this.number,
    required this.meta,
    required this.source,
    required this.colors,
    required this.artHeight,
    this.lit = PageLit.none,
    this.face,
    this.spine = false,
    this.tabs,
    this.joined = false,
    this.marked = false,
    this.onMark,
    this.onSurah,
    this.onNumber,
    this.onButtonDown,
    this.nextWord = false,
    this.flow,
    this.body,
    this.bare = false,
    this.framed = false,
    this.moving = false,
    this.across,
  });
  final int number;
  final Meta meta;

  /// The page stands in its theme's border, wider for it: its own width, and the paper left outside the border on each side
  /// ([sizeFor]).
  final bool framed;

  /// The room it has is opening or closing at this moment.
  final bool moving;
  final (double, double)? across;

  /// «مفتاح الصفحة التالية»: the first word of the page after this one, at the foot's left corner.
  final bool nextWord;

  /// The page alone, without the line, the leaves and the shadow round it (a phone held sideways).
  final bool bare;
  final PageSource source;
  final MobinColors colors;
  final double artHeight;

  /// «تكبير وتصغير النص»: the page's words set again this much bigger ([flowLayout]), the drawing as tall as its rows.
  final double? flow;

  /// «آية وتفسير»: what stands in the drawing's place, as tall as it is (each ayah as printed with what is chosen under it).
  final Widget Function(MushafPage page)? body;

  /// The size of the squares beside the page ([MarginSquare]), or null where the screen has no room for them.
  final double? tabs;
  final PageLit lit;
  final PageFace? face;

  /// «شكل الكتاب»: the page darkens toward the spine (body.spine .page::after).
  final bool spine;

  /// Two pages joined at the spine (body.book on a tablet): the corners by the spine are square.
  final bool joined;

  /// The page's own mark (its ribbon), and its button in the head.
  final bool marked;
  final VoidCallback? onMark;
  final VoidCallback? onSurah, onNumber, onButtonDown;

  /// The printed page's width to its height (RATIO).
  static const ratio = 345 / 550;

  /// The page's width for a drawing [artHeight] high: Math.round(artH * RATIO + 14).
  static double widthFor(double artHeight) => (artHeight * ratio + 14).roundToDouble();

  /// A page with a border, where the screen has room beside it: wide enough that the writing inside is as large as the height
  /// allows (its lines' width is .607 of their height as printed), with paper outside the border (Ahmad, 31 Dec 2026: «لو عرضت
  /// الصفحة شوية لتستوعب الإطار وتترك فراغا أبيض خارج إطار الزخرفة»; the web app's ornPage). [stage] is the screen's width, for
  /// [n] pages.
  ///
  /// A page made higher or lower on the same screen keeps its shape, so that its border only grows with it.
  static (double, double) sizeFor(double artHeight, double stage, int n) {
    final base = artHeight * ratio + 14, h = artHeight.roundToDouble(), was = _sized;
    if (was != null && identical(was.art, wearing) && was.stage == stage && was.n == n) {
      final k = artHeight / was.high, wide = was.wide * k;
      if (k == 1 || ((k - 1).abs() < .2 && wide <= math.max(base, math.min(base * 1.22, (stage - 176) / n)) + 1)) return (wide.roundToDouble(), (was.out * k).roundToDouble());
    }
    if (_borderRoom(wearing, Size(base.roundToDouble() - 2, h)) == null) return (base.roundToDouble(), 0);
    // (176: the marks beside the pages keep their place)
    final most = math.max(base, math.min(base * 1.22, (stage - 176) / n)), out = (artHeight * (most > base * 1.04 ? .026 : .01)).roundToDouble();
    var b = base - 2 - 2 * out;
    for (var i = 0; i < 3; i++) {
      final q = _borderRoom(wearing, Size(b.roundToDouble(), h));
      if (q == null) break;
      b = .607 * (h - 2 * q.dy) + 2 * q.dx;
    }
    final wide = math.min(most, math.max(base, b + 2 * out + 2)).roundToDouble();
    _sized = (art: wearing!, stage: stage, n: n, high: artHeight, wide: wide, out: out);
    return (wide, out);
  }

  static ({OrnArt art, double stage, int n, double high, double wide, double out})? _sized;

  /// Its height: the head, the drawing, the foot and the line round it.
  static double heightFor(double artHeight) => boxHead(artHeight) + artHeight.roundToDouble() + boxFoot(artHeight) + 2;

  /// The head and the foot keep their share of the page: 57 and 38 beside a drawing 440 wide or more, and less by the
  /// same measure on a smaller one (the web app's boxK, boxHead, boxFoot; Ahmad, 30 Dec 2026, his Huawei tablet, 1000 by
  /// 600: «الجزء المخصص للصورة من فوق كبير جدا»، «والجزء المخصص للرقم أكبر من العادة»). What they give up goes to the page.
  static const fullWidth = 440.0;
  static double boxK(double artHeight) => math.min(1, artHeight * ratio / fullWidth);
  static double boxHead(double artHeight) => (57 * boxK(artHeight)).roundToDouble();
  static double boxFoot(double artHeight) => (38 * boxK(artHeight)).roundToDouble();

  /// How high the drawing may be when the page has [h] to stand in (the web app's roomFor).
  static double roomFor(double h) {
    var a = math.max(h - 99, (h - 4) / (1 + 95 * ratio / fullWidth));
    if (a * ratio > fullWidth) a = h - 99;
    return a - math.max(0, a + boxHead(a) + boxFoot(a) + 4 - h); // (the last: what rounding adds)
  }

  @override
  Widget build(BuildContext context) {
    final wide = across?.$1 ?? widthFor(artHeight), outside = across?.$2 ?? 0.0;
    final pm = meta.page(number), right = number.isOdd;
    Widget own(Widget child) => Listener(onPointerDown: (_) => onButtonDown?.call(), child: child);
    final head = TextStyle(fontFamily: 'Amiri', fontSize: 17, color: colors.headInk);
    // (beside a large drawn name, «الجزء» and the bookmark grow with it: [headWrit])
    final printed = flow == null && body == null; // (a page of running text keeps the full head and foot)
    final k = printed ? boxK(artHeight) : 1.0, headH = printed ? boxHead(artHeight) : 57.0, footH = printed ? boxFoot(artHeight) : 38.0;
    final least = printed ? math.max(13.0, (17 * math.min(1, (wide - 14) / 370)).roundToDouble()) : 17.0;
    final nameH = math.min(headH - 2, nameHigh(artHeight * ratio, fit: false)), writ = source.drawsNames ? headWrit(nameH, least) : least;
    final surah = own(
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onSurah,
        child: DecoratedBox(
          decoration: BoxDecoration(color: lit.head ? colors.tintStrong : null, borderRadius: BorderRadius.circular(6)),
          // (drawn, the name is as large as the name drawn inside the page, and stays within the head)
          child: HeadName(
            source: source,
            surah: pm.surahs.first,
            written: meta.surahName(pm.surahs.first),
            style: lit.head ? head.copyWith(color: colors.accent) : head,
            height: nameH,
            drawnPadding: EdgeInsets.symmetric(horizontal: 8, vertical: math.min(2, (headH - nameH) / 2)),
            // (the browser sets this writing half a point lower in its line than Flutter does)
            writtenPadding: const EdgeInsets.fromLTRB(8, 5, 8, 4),
          ),
        ),
      ),
    );
    // (the browser's line of these words is 4 points longer at its end, past the number)
    final juz = HeadName(
      key: const ValueKey('head-juz'),
      source: source,
      surah: pm.juz,
      juz: true,
      written: 'الجزء ${ar(pm.juz)}',
      style: writ == 17 ? head : head.copyWith(fontSize: writ),
      height: nameH,
      drawnPadding: const EdgeInsets.symmetric(horizontal: 4),
      writtenPadding: EdgeInsets.only(top: 1, left: right ? 4 : 0), // (on a left-hand page nothing follows it)
    );
    Widget mark(GlobalKey key) => own(
      Semantics(
        button: true,
        toggled: marked,
        label: 'علامة على الصفحة',
        excludeSemantics: true,
        child: GestureDetector(
          key: const ValueKey('pmark'),
          behavior: HitTestBehavior.opaque,
          onTap: onMark,
          child: SizedBox(
            key: key,
            width: math.min(55, 34 * writ / 17),
            height: math.min(55, 34 * writ / 17),
            child: Center(
              child: MobinIcon.bookmark.draw(21 * writ / 17, marked ? ribbonRed : colors.headInk, stroke: 1.7 * writ / 17, fill: marked ? ribbonRed : null),
            ),
          ),
        ),
      ),
    );
    final line = colors.line, paper = colors.paper, side = right ? 1.0 : -1.0;
    final grows = flow != null || body != null; // (as tall as what it holds: the page scrolls down)
    return RibbonHost(
      marked: marked,
      builder: (markKey) => SizedBox(
        width: wide,
        height: grows ? null : heightFor(artHeight),
        child: DecoratedBox(
          decoration: bare
              ? BoxDecoration(
                  color: paper,
                  border: Border.all(color: paper),
                )
              : BoxDecoration(
                  color: paper,
                  border: Border.all(color: line),
                  borderRadius: !joined
                      ? BorderRadius.circular(10)
                      : right
                      ? const BorderRadius.horizontal(right: Radius.circular(10))
                      : const BorderRadius.horizontal(left: Radius.circular(10)),
                  // the leaves under it, their edges on the outer side, and its shadow (.page.rt / .page.lt; the browser draws
                  // the first of its list on top, Flutter the last)
                  boxShadow: [
                    BoxShadow(color: const Color.fromRGBO(0, 0, 0, .22), offset: Offset(13 * side, 3), blurRadius: 11.26),
                    BoxShadow(color: line, offset: Offset(7 * side, 0)),
                    BoxShadow(color: paper, offset: Offset(6 * side, 0)),
                    BoxShadow(color: line, offset: Offset(4 * side, 0)),
                    BoxShadow(color: paper, offset: Offset(3 * side, 0)),
                    BoxShadow(color: line, offset: Offset(1 * side, 0)),
                  ],
                ),
          child: FutureBuilder<MushafPage>(
            future: source.page(number),
            initialData: source.peek(number),
            builder: (context, snap) {
              final page = snap.data;
              var art = artHeight.roundToDouble();
              // (the border: the page is trimmed of its margins and its lines fill the height, as on a phone)
              final around = Size(wide - 2 - 2 * outside, art), stand = framed && !grows ? wearing?.border?.stand(around.width, around.height, scaled: true) : null, border = stand?.room(around.width);
              final layout = page == null
                  ? null
                  : border != null
                  ? PageLayout.fit(page, around.width - 2 * border.dx, art - 2 * border.dy)
                  : flow != null
                  ? flowLayout(page, flow!)
                  : PageLayout.printed(page, art - 2);
              // (the drawing as wide as the page less its sides, and as tall as its rows: Math.round(clientWidth * H / W))
              if (flow != null && layout != null) art = ((wide - 14) * layout.viewBox.height / layout.viewBox.width).roundToDouble() + 2;
              face?.show(page, body != null ? null : layout);
              // the squares beside the page: the drawing is headH + 2 down (the line round the box and the head), inside the
              // gold lines, 6 in from the sides
              final width = wide, size = tabs;
              final squares = <Widget>[];
              if (page != null && size != null) {
                final w = border == null ? width - 2 - 12 : around.width - 2 * border.dx, h = border == null ? art - 2 : art - 2 * border.dy, vb = layout!.viewBox, k = math.min(w / vb.width, h / vb.height);
                final onPage = [for (final t in marginItems(page, meta, layout)) t.at(headH + (border == null ? 2 : 1 + border.dy) + (h - vb.height * k) / 2 + (t.y - vb.top) * k)];
                // (placed as the browser places them: by a share of the height inside the line round the box, from its
                // top, and 14 from that line's inner edge)
                final height = heightFor(artHeight);
                for (final t in placeTabs(onPage, height, MarginSquare.highOf(size) / 2)) {
                  squares.add(
                    Positioned(
                      top: 1 + t.y * (height - 2) / height - MarginSquare.highOf(size) / 2,
                      left: right ? width - 1 + 14 : 1 - 14 - size,
                      child: MarginSquare(tab: t, colors: colors, size: size),
                    ),
                  );
                }
              }
              // (inside the line round the box: a decoration's line does not push what is in it)
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  if (border != null)
                    Positioned(
                      key: const ValueKey('page-border'),
                      top: 1 + headH,
                      left: 1 + outside,
                      width: around.width,
                      height: around.height,
                      child: PageBorder(art: wearing!, stand: stand!, dark: colors.dark, moving: moving),
                    ),
                  Padding(
                    padding: const EdgeInsets.all(1),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          key: const ValueKey('page-head'),
                          height: headH,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: right
                                  ? [
                                      surah,
                                      Row(mainAxisSize: MainAxisSize.min, children: [juz, mark(markKey)]),
                                    ]
                                  : [
                                      Row(mainAxisSize: MainAxisSize.min, spacing: 4, children: [mark(markKey), surah]),
                                      juz,
                                    ],
                            ),
                          ),
                        ),
                        Container(
                          key: const ValueKey('page-art'),
                          height: border != null ? art - 2 * border.dy : (body != null && page != null ? null : art),
                          margin: border != null ? EdgeInsets.symmetric(horizontal: border.dx + outside, vertical: border.dy) : const EdgeInsets.symmetric(horizontal: 6),
                          decoration: border != null ? null : BoxDecoration(
                            border: Border(
                              top: BorderSide(color: layout != null && layout.opensWithBanner ? const Color(0x00000000) : colors.mark),
                              bottom: BorderSide(color: colors.mark),
                            ),
                          ),
                          child: page == null
                              ? Center(
                                  child: Text(snap.hasError ? 'تعذّر تحميل الصفحة. أعد المحاولة.' : 'جارٍ تحميل الصفحة…', style: TextStyle(color: colors.muted, fontSize: 15)),
                                )
                              : body != null
                              ? body!(page)
                              : Semantics(
                                  container: true,
                                  image: true,
                                  label: 'صفحة المصحف $number',
                                  child: RepaintBoundary(
                                    child: CustomPaint(key: face?.key, painter: PagePainter(page, layout!, colors, lit, flow != null), size: Size.infinite),
                                  ),
                                ),
                        ),
                        SizedBox(
                          key: const ValueKey('page-foot'),
                          height: footH,
                          width: double.infinity, // (the whole foot: the next page's word stands at its corner, not over the number)
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              if (nextWord && body == null)
                                Positioned(
                                  left: 14,
                                  top: 0,
                                  bottom: 0,
                                  child: Center(
                                    child: NextWord(source: source, number: number, last: meta.pages.length, colors: colors, scale: 1, room: Size(math.min(140, (wide - 2) / 2 - 50), footH - 5)),
                                  ),
                                ),
                              own(
                                GestureDetector(
                                  key: const ValueKey('pnum'),
                                  behavior: HitTestBehavior.opaque,
                                  onTap: onNumber,
                                  child: _PageNumber(number: number, colors: colors, open: lit.foot, noted: lit.ground.page(number), big: true, k: k),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (spine)
                    Positioned(
                      top: 0,
                      bottom: 0,
                      left: right ? 0 : null,
                      right: right ? null : 0,
                      width: (wide - 2) * .09,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: right ? Alignment.centerLeft : Alignment.centerRight,
                              end: right ? Alignment.centerRight : Alignment.centerLeft,
                              colors: const [Color.fromRGBO(0, 0, 0, .22), Color.fromRGBO(0, 0, 0, .07), Color.fromRGBO(0, 0, 0, 0)],
                              stops: const [0, .3, 1],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ...squares,
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// The frame of every drawn name at the page's own measure, in page units (scripts/surah_names.py: 23.654 units of
/// ink, which the page files draw at 4/3).
const nameFrame = 31.54;

/// The same at the head of a page: 15% smaller than the page's writing (Ahmad, 31 Dec 2026: «أصغر 15 من خط الصفحة»).
const headFrame = 26.81;

/// How high the drawn name stands at the head of a page whose drawing is [artWidth] wide, before the page is laid out:
/// as large as the name drawn in the surah's banner inside the page (Ahmad, 24 Dec 2026: «بنفس حجم اسم السورة في الصفحة
/// نفسها»). A phone's page is drawn without its side margins, about 333 of its 345 units wide. The web app's nameHigh.
double nameHigh(double artWidth, {required bool fit}) => math.max(18.0, artWidth * headFrame / (fit ? 333 : 345)).roundToDouble();

/// The head of a phone's page: 34 high, and higher where the drawn name needs it (the web app's fitHead).
/// The size of the head's writing («الجزء» and its number) beside a drawn name [nameHeight] high: half the name's
/// height, as on a phone (18 beside a name of 36), and never under [least]. The page's bookmark grows with it. (Ahmad,
/// 24 Dec 2026, a tablet held upright: «اسم الجزء ورقمه صغير غير متناسب مع حجم خط الصفحة ولا اسم السورة».)
double headWrit(double nameHeight, double least) => math.max(least, (nameHeight / 2).roundToDouble());

double fitHead(double artWidth) => math.max(headHeight, nameHigh(artWidth, fit: true));

/// The same once the page is laid out and its own measure is known (a page trimmed, or held to the screen's height, is
/// not drawn at the measure guessed from its width): [art] is the room its drawing has, [most] the head's height. The
/// web app's nameFit.
double nameFit(Rect viewBox, Size art, double most) => math.min(most, math.max(18.0, headFrame * math.min(art.width / viewBox.width, art.height / viewBox.height))).roundToDouble();

/// The surah's name at the head of a page (the web app's headName): as the mushaf draws it, [height] high and in the
/// head's colour, where the app holds the drawings; the written name where it holds none or cannot read this one. While a
/// drawing is being read the written name keeps the place, unseen. The written name is what a screen reader says.
/// The hour, told in the page's head: [now] is the time in milliseconds, [hole] the camera's hole on the screen, beside
/// which it stands (in the middle where there is none).
class HeadClock {
  const HeadClock({required this.now, this.hole});
  final int Function() now;
  final Rect? hole;
}

class _ClockText extends StatefulWidget {
  const _ClockText({required this.now, required this.style, required this.stacked});
  final int Function() now;
  final TextStyle style;

  /// The hours above the minutes.
  final bool stacked;

  @override
  State<_ClockText> createState() => _ClockTextState();
}

class _ClockTextState extends State<_ClockText> {
  Timer? _next;

  @override
  void dispose() {
    _next?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ms = widget.now(), t = DateTime.fromMillisecondsSinceEpoch(ms);
    _next?.cancel();
    _next = Timer(Duration(milliseconds: 60000 - ms % 60000 + 20), () => setState(() {}));
    final h = MediaQuery.alwaysUse24HourFormatOf(context) ? t.hour : (t.hour + 11) % 12 + 1;
    final words = '${ar(h)}:${ar('${t.minute}'.padLeft(2, '0'))}';
    return Semantics(
      label: 'الساعة $words',
      excludeSemantics: true,
      child: widget.stacked
          ? Column(
              key: const ValueKey('head-clock'),
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final part in words.split(':')) Text(part, textDirection: TextDirection.ltr, style: widget.style.copyWith(fontSize: 16, height: 1, leadingDistribution: TextLeadingDistribution.even)),
              ],
            )
          : Text(words, key: const ValueKey('head-clock'), textDirection: TextDirection.ltr, style: widget.style),
    );
  }
}

/// The head's three pieces: the surah's at the right, the juz's at the left, and the hour between them, clear of the
/// camera's hole: in the middle, or in the wider of the two rooms the hole leaves.
class _HeadPlaces extends MultiChildLayoutDelegate {
  _HeadPlaces(this.hole);

  /// The hole's two sides, counted from the head's left.
  final (double, double)? hole;

  @override
  void performLayout(Size size) {
    double put(String id, double Function(double w) x, [double? most]) {
      final s = layoutChild(id, BoxConstraints(maxWidth: most ?? size.width, maxHeight: size.height));
      positionChild(id, Offset(x(s.width), (size.height - s.height) / 2));
      return s.width;
    }

    final r = size.width - put('surah', (w) => size.width - w), l = put('juz', (_) => 0);
    var a = l + 8, b = r - 8;
    if (hole case (final x, final y)) {
      if (x - 5 - a >= b - y - 5) {
        b = x - 5;
      } else {
        a = y + 5;
      }
    }
    final room = b > a ? b - a : 0.0;
    // (the page's own middle where nothing is in the way)
    put('clock', (w) => hole == null && size.width / 2 - w / 2 >= a && size.width / 2 + w / 2 <= b ? (size.width - w) / 2 : a + (room - w) / 2, room);
  }

  @override
  bool shouldRelayout(_HeadPlaces old) => old.hole != hole;
}

class HeadName extends StatefulWidget {
  const HeadName({
    super.key,
    required this.source,
    required this.surah,
    this.juz = false,
    required this.written,
    required this.style,
    required this.height,
    required this.drawnPadding,
    required this.writtenPadding,
    this.writtenShift = 0,
  });
  final PageSource source;
  final int surah;

  /// The name is a juz's ([surah] is its number).
  final bool juz;
  final String written;
  final TextStyle style;
  final double height;
  final EdgeInsets drawnPadding, writtenPadding;

  /// How far down the written name is moved to stand on a whole point (PageShell.headShift).
  final double writtenShift;

  @override
  State<HeadName> createState() => _HeadNameState();
}

class _HeadNameState extends State<HeadName> {
  NameInk? _ink;
  bool _waiting = false;

  @override
  void initState() {
    super.initState();
    _read();
  }

  @override
  void didUpdateWidget(HeadName old) {
    super.didUpdateWidget(old);
    if (old.surah != widget.surah || old.juz != widget.juz || old.source != widget.source) _read();
  }

  void _read() {
    final source = widget.source, surah = widget.surah, juz = widget.juz;
    _ink = juz ? source.peekJuz(surah) : source.peekName(surah);
    _waiting = _ink == null && (juz ? source.drawsJuz : source.drawsNames);
    if (!_waiting) return;
    (juz ? source.juzName(surah) : source.name(surah)).then((ink) {
      if (!mounted || widget.source != source || widget.surah != surah || widget.juz != juz) return;
      setState(() {
        _ink = ink;
        _waiting = false;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final ink = _ink;
    if (ink == null) {
      return Padding(
        padding: widget.writtenPadding,
        child: Transform.translate(
          offset: Offset(0, widget.writtenShift),
          child: Text(widget.written, style: _waiting ? widget.style.copyWith(color: const Color(0x00000000)) : widget.style),
        ),
      );
    }
    return Semantics(
      label: widget.written,
      child: Padding(
        key: ValueKey(widget.juz ? 'head-juz-drawn' : 'head-name-drawn'),
        padding: widget.drawnPadding,
        child: CustomPaint(size: Size(ink.size.width * widget.height / ink.size.height, widget.height), painter: _NamePainter(ink, widget.style.color!)),
      ),
    );
  }
}

class _NamePainter extends CustomPainter {
  _NamePainter(this.ink, this.color);
  final NameInk ink;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.height / ink.size.height);
    canvas.drawPath(ink.outline, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_NamePainter old) => old.ink != ink || old.color != color;
}

/// The red of the page's own mark and its ribbon.
const ribbonRed = Color(0xFFC0392B);

/// A page that carries the ribbon of its own mark: when the mark is put on it, a red ribbon 15 wide comes down from the
/// mark's button to the page's foot, stays a second and fades (1.9 s; the web app's pageMark and @keyframes ribbon). The
/// button is the one [builder] gives the key to.
class RibbonHost extends StatefulWidget {
  const RibbonHost({super.key, required this.marked, required this.builder, this.bottom = 0});
  final bool marked;

  /// How far above the host's foot the page's foot is.
  final double bottom;
  final Widget Function(GlobalKey markKey) builder;

  @override
  State<RibbonHost> createState() => _RibbonHostState();
}

class _RibbonHostState extends State<RibbonHost> with SingleTickerProviderStateMixin {
  final _mark = GlobalKey(), _host = GlobalKey();
  late final _run = AnimationController(vsync: this, duration: const Duration(milliseconds: 1900));

  @override
  void didUpdateWidget(RibbonHost old) {
    super.didUpdateWidget(old);
    if (widget.marked && !old.marked && !(MediaQuery.maybeDisableAnimationsOf(context) ?? false)) _run.forward(from: 0);
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    key: _host,
    clipBehavior: Clip.none,
    children: [
      widget.builder(_mark),
      AnimatedBuilder(
        animation: _run,
        builder: (context, _) {
          final host = _host.currentContext?.findRenderObject(), mark = _mark.currentContext?.findRenderObject();
          if (!_run.isAnimating || host is! RenderBox || mark is! RenderBox || !host.hasSize || !mark.hasSize) return const SizedBox.shrink();
          final at = mark.localToGlobal(Offset.zero, ancestor: host), top = at.dy + mark.size.height - 4, len = math.max(0.0, host.size.height - widget.bottom - top);
          // (0 to 20 in the hundred: it comes down; to 73: it stays; then it fades; each step eased out)
          final t = _run.value, ease = Curves.easeOut.transform;
          final height = t < .2 ? len * ease(t / .2) : len, fade = t < .73 ? 1.0 : 1 - ease((t - .73) / .27);
          return Positioned(
            key: const ValueKey('ribbon'),
            left: at.dx + mark.size.width / 2 - 7.5,
            top: top,
            width: 15,
            height: height,
            child: IgnorePointer(
              child: Opacity(
                opacity: fade.clamp(0, 1),
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    boxShadow: [BoxShadow(color: Color.fromRGBO(0, 0, 0, .25), offset: Offset(0, 1), blurRadius: 3.46)],
                  ),
                  child: ClipPath(
                    clipper: const _RibbonCut(),
                    child: const DecoratedBox(
                      decoration: BoxDecoration(
                        color: ribbonRed,
                        borderRadius: BorderRadius.vertical(bottom: Radius.circular(2)),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    ],
  );
}

/// The ribbon's foot cut in a notch 7 deep (clip-path: polygon(0 0,100% 0,100% 100%,50% calc(100% - 7px),0 100%)).
class _RibbonCut extends CustomClipper<Path> {
  const _RibbonCut();

  @override
  Path getClip(Size s) => Path()
    ..moveTo(0, 0)
    ..lineTo(s.width, 0)
    ..lineTo(s.width, s.height)
    ..lineTo(s.width / 2, s.height - 7)
    ..lineTo(0, s.height)
    ..close();

  @override
  bool shouldReclip(_RibbonCut old) => false;
}

/// The number in the middle of the foot, in the ayah's own ornament (Ahmad, 30 Dec 2026).
class _PageNumber extends StatelessWidget {
  const _PageNumber({required this.number, required this.colors, this.open = false, this.noted, this.big = false, this.k = 1});
  final int number;

  /// On a wide screen.
  final bool big;

  /// The page's measure on a small wide screen ([BoxedPage.boxK]); the number stays easy to read.
  final double k;
  final bool open; // (open in the window: .page.sel .foot button)

  /// The colour of the reader's note on this page: the number stands on it (.foot button.noted).
  final Color? noted;
  final MobinColors colors;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'الصفحة $number',
    excludeSemantics: true,
    child: Padding(
      padding: EdgeInsets.symmetric(horizontal: 6, vertical: big ? 1 : 2.5),
      child: PageNumberFrame(
        number: number,
        size: big ? Size(62, 28) * math.max(.74, k) : const Size(55.5, 25),
        letters: big ? math.max(12, 15.5 * k) : 14.5,
        colors: colors,
        open: open,
        noted: noted,
      ),
    ),
  );
}
