// The small marks outside the page, in the ayah's own ornament made taller, level with the line where a quarter of a hizb begins, a prostration falls or a
// pause without breath is made (the web app's marginTabs and .mtab). Beside the page where the screen has room for
// them; on a phone held upright there is none, and they are seen only in the strip that opens while a finger holds
// the page aside to turn it (gapShow).
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/meta.dart';
import '../ui/colors.dart';
import '../ui/ornament.dart';
import '../ui/themes.dart';
import 'page_data.dart';
import 'page_layout.dart';

/// Hafs's pauses without breath (سكتات): four that must be made, on the word before the pause, and two that may be
/// (Ahmad, 19 Dec 2026, from islamqa.info/ar/answers/298693): ماليه هلك, and the end of al-Anfal joined to at-Tawba.
/// The word's key, and whether the pause may be left.
const sakt = [('18:1:11', false), ('36:52:6', false), ('75:27:2', false), ('83:14:2', false), ('69:28:4', true), ('8:75:22', true)];

/// The fifteen prostrations, which both prints' pages mark. A 1405 page kept on the phone from before 31 Dec 2026 carries no
/// such mark: there the sign stands level with the end of the ayah.
const sajd = ['7:206', '13:15', '16:50', '17:109', '19:58', '22:18', '22:77', '25:60', '27:26', '32:15', '38:24', '41:38', '53:62', '84:21', '96:19'];

class MarginTab {
  const MarginTab(this.y, this.big, {this.small, this.smallFirst = false, this.word = false});

  /// Its middle, down from the top of the page, in points (or, from [marginItems], in the drawing's units).
  final double y;
  final String big;
  final String? small;

  /// The small word stands above the big one (the first quarter: «الجزء» over its number).
  final bool smallFirst;

  /// Its big writing is a word, not a number (.mtab.word).
  final bool word;

  MarginTab at(double y) => MarginTab(y, big, small: small, smallFirst: smallFirst, word: word);
}

/// What has a square on [page], each at the middle of its ink in the drawing as [layout] sets it out (in page units).
List<MarginTab> marginItems(MushafPage page, Meta meta, PageLayout layout) {
  final words = <String, MNode>{for (final w in page.root.byClass('word')) w['data-word-key'] ?? '': w};
  double? middle(MNode n) {
    Rect? box;
    for (final x in n.all) {
      if (x.box == null || x.children.isNotEmpty && x.tag != 'path') continue;
      var dy = 0.0;
      for (MNode? a = x; a != null; a = a.parent) {
        dy += layout.moves[a] ?? 0;
      }
      final r = x.box!.shift(Offset(0, dy));
      box = box == null ? r : box.expandToInclude(r);
    }
    return box?.center.dy;
  }

  final out = <MarginTab>[];
  for (final r in meta.rub.where((r) => r.page == page.number)) {
    final w = words['${r.ayah}:1'], y = w == null ? null : middle(w);
    if (y == null) continue;
    out.add(r.n == 1 ? MarginTab(y, ar(r.juz ?? r.hizb), small: r.juz != null ? 'الجزء' : 'الحزب', smallFirst: true) : MarginTab(y, const ['', '', '١/٤', '١/٢', '٣/٤'][r.n], small: 'الحزب'));
  }
  for (final g in page.root.byClass('sajdah-mark')) {
    final y = middle(g);
    if (y != null) out.add(MarginTab(y, 'سجدة', word: true));
  }
  if (oldMark && page.root.byClass('sajdah-mark').isEmpty) {
    for (final k in sajd) {
      final w = words.entries.where((e) => e.key.startsWith('$k:')).lastOrNull, y = w == null ? null : middle(w.value);
      if (y != null) out.add(MarginTab(y, 'سجدة', word: true));
    }
  }
  for (final (k, may) in sakt) {
    final w = words[k], y = w == null ? null : middle(w);
    if (y != null) out.add(MarginTab(y, 'سكتة', small: may ? 'جائزة' : null, word: true));
  }
  return out;
}

/// The marks at their places on a page [height] high, given where their lines are on it: in order down the page, each
/// [half] its height from the page's top and its foot at least, and never over one another.
List<MarginTab> placeTabs(Iterable<MarginTab> onPage, double height, [double half = 41]) {
  final sorted = [...onPage]..sort((a, b) => a.y.compareTo(b.y)), ys = <double>[];
  for (final t in sorted) {
    final y = math.max(half, math.min(height - half, t.y));
    ys.add(ys.isEmpty ? y : math.max(y, ys.last + half * 2 + 5));
  }
  var end = height - half;
  for (var i = ys.length - 1; i >= 0; i--) {
    ys[i] = math.min(ys[i], end);
    end = ys[i] - half * 2 - 5;
  }
  return [for (final (i, t) in sorted.indexed) t.at(ys[i])];
}

/// The size of a square beside a page with [room] between its edge and the screen's, or null where there is no room
/// (14 from the page, 10 from the screen's edge).
double? tabSize(double room, [double full = 54]) {
  final s = (room - 24).floorToDouble();
  return s < 40 ? null : math.min(full, s);
}

/// One mark, [size] wide: the ayah's own ornament made taller, of the print that is shown.
class MarginSquare extends StatelessWidget {
  const MarginSquare({super.key, required this.tab, required this.colors, this.size = 50});
  final MarginTab tab;
  final MobinColors colors;
  final double size;

  /// Its size beside a page of the measure [k] (BoxedPage.boxK): 54 (62 in a theme), and less beside a small page.
  static double fullSize(double k) => ((wearing == null ? 54 : 62) * math.max(.78, k)).roundToDouble();

  /// How high it stands when [size] wide.
  static double highOf(double size) => (size * (wearing == null ? 1.63 : wearing!.tabHigh / 100)).roundToDouble();

  /// In a theme: its own mark, the words in the place it has for them.
  Widget _dressedIn(OrnArt art) {
    final k = size / 100, slot = art.tabSlot, em = size * (tab.word ? .265 : .25);
    Text words(String t, double s, {bool bold = false}) => Text(
      t,
      textAlign: TextAlign.center,
      textDirection: tab.word || !bold ? TextDirection.rtl : TextDirection.ltr,
      style: TextStyle(fontFamily: 'Amiri', fontSize: s, height: 1.1, leadingDistribution: TextLeadingDistribution.even, fontWeight: bold ? FontWeight.w700 : FontWeight.w400, color: colors.ink),
    );
    final big = words(tab.big, em * (tab.word ? .92 : 1.2), bold: true), small = tab.small == null ? null : words(tab.small!, em * .72);
    return IgnorePointer(
      child: CustomPaint(
        painter: OrnPainter(art.ink(dark: colors.dark).tab, Size(100, art.tabHigh)),
        child: SizedBox(
          width: size,
          height: highOf(size),
          child: Stack(
            children: [
              Positioned.fromRect(
                rect: Rect.fromLTWH(slot.left * k, slot.top * k, slot.width * k, slot.height * k),
                child: OverflowBox(
                  maxWidth: size,
                  maxHeight: size * 2,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [if (small != null && tab.smallFirst) small, big, if (small != null && !tab.smallFirst) small]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (wearing case final art?) return _dressedIn(art);
    final em = size < 50 ? 13.8 : 16.0;
    TextStyle style(double s, {bool bold = false}) =>
        TextStyle(fontFamily: 'Amiri', fontSize: s, height: 1.15, leadingDistribution: TextLeadingDistribution.even, fontWeight: bold ? FontWeight.w700 : FontWeight.w400, color: colors.ink);
    final big = Text(tab.big, textAlign: TextAlign.center, textDirection: tab.word ? TextDirection.rtl : TextDirection.ltr, style: style(em * (tab.word ? .92 : 1.2), bold: true));
    final small = tab.small == null ? null : Text(tab.small!, textAlign: TextAlign.center, style: style(em * .72));
    return IgnorePointer(
      child: CustomPaint(
        painter: _TallPainter(colors.mark, Color.alphaBlend(colors.banner, colors.panel), oldMark),
        child: Container(
          width: size,
          height: highOf(size),
          padding: EdgeInsets.only(top: em * (oldMark ? .19 : .31)),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [if (small != null && tab.smallFirst) small, big, if (small != null && !tab.smallFirst) small]),
        ),
      ),
    );
  }
}

class _TallPainter extends CustomPainter {
  _TallPainter(this.line, this.fill, this.old);
  final Color line, fill;
  final bool old;

  @override
  void paint(Canvas canvas, Size size) {
    final under = tallOrnament(Offset.zero & size, silhouette: true);
    if (!debugDisableShadows) canvas.drawPath(under.shift(const Offset(0, 2)), const BoxShadow(color: Color.fromRGBO(0, 0, 0, .14), blurRadius: 4.33).toPaint());
    canvas
      ..drawPath(under, Paint()..color = fill)
      ..drawPath(tallOrnament(Offset.zero & size), Paint()..color = line);
  }

  @override
  bool shouldRepaint(_TallPainter o) => o.line != line || o.fill != fill || o.old != old;
}
