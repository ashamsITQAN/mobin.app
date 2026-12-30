// The small squares outside the page, level with the line where a quarter of a hizb begins, a prostration falls or a
// pause without breath is made (the web app's marginTabs and .mtab). Beside the page where the screen has room for
// them; on a phone held upright there is none, and they are seen only in the strip that opens while a finger holds
// the page aside to turn it (gapShow).
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/meta.dart';
import '../ui/colors.dart';
import 'page_data.dart';
import 'page_layout.dart';

/// Hafs's pauses without breath (سكتات): four that must be made, on the word before the pause, and two that may be
/// (Ahmad, 19 Dec 2026, from islamqa.info/ar/answers/298693): ماليه هلك, and the end of al-Anfal joined to at-Tawba.
/// The word's key, and whether the pause may be left.
const sakt = [('18:1:11', false), ('36:52:6', false), ('75:27:2', false), ('83:14:2', false), ('69:28:4', true), ('8:75:22', true)];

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
  for (final (k, may) in sakt) {
    final w = words[k], y = w == null ? null : middle(w);
    if (y != null) out.add(MarginTab(y, 'سكتة', small: may ? 'جائزة' : null, word: true));
  }
  return out;
}

/// The squares at their places on a page [height] high, given where their lines are on it: in order down the page,
/// kept 27 from its top and its foot, and never over one another.
List<MarginTab> placeTabs(Iterable<MarginTab> onPage, double height, [double half = 27]) {
  final sorted = [...onPage]..sort((a, b) => a.y.compareTo(b.y));
  var last = -1e9;
  return [
    for (final t in sorted)
      () {
        var y = math.max(half, math.min(height - half, t.y));
        if (y - half < last + 5) y = last + 5 + half;
        last = y + half;
        return t.at(y);
      }(),
  ];
}

/// The size of a square beside a page with [room] between its edge and the screen's, or null where there is no room
/// (14 from the page, 10 from the screen's edge).
double? tabSize(double room, [double full = 54]) {
  final s = (room - 24).floorToDouble();
  return s < 40 ? null : math.min(full, s);
}

/// One square, [size] wide and high.
class MarginSquare extends StatelessWidget {
  const MarginSquare({super.key, required this.tab, required this.colors, this.size = 50});
  final MarginTab tab;
  final MobinColors colors;
  final double size;

  /// Its size beside a page of the measure [k] (BoxedPage.boxK): 54, and less beside a small page.
  static double fullSize(double k) => (54 * math.max(.78, k)).roundToDouble();

  @override
  Widget build(BuildContext context) {
    final em = size < 50 ? 16 * .86 : 16.0;
    TextStyle style(double s, {bool bold = false}) =>
        TextStyle(fontFamily: 'Amiri', fontSize: s, height: 1.15, leadingDistribution: TextLeadingDistribution.even, fontWeight: bold ? FontWeight.w700 : FontWeight.w400, color: colors.ink);
    final big = Text(tab.big, textAlign: TextAlign.center, textDirection: tab.word ? TextDirection.rtl : TextDirection.ltr, style: style(em * (tab.word ? .95 : 1.2), bold: true));
    final small = tab.small == null ? null : Text(tab.small!, textAlign: TextAlign.center, style: style(em * (tab.word ? .9 : .78)));
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: Color.alphaBlend(colors.banner, colors.panel),
          border: Border.all(color: colors.mark),
          borderRadius: BorderRadius.circular(9),
          boxShadow: const [BoxShadow(color: Color.fromRGBO(0, 0, 0, .16), offset: Offset(0, 2), blurRadius: 6.06)],
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, spacing: 1, children: [if (small != null && tab.smallFirst) small, big, if (small != null && !tab.smallFirst) small]),
      ),
    );
  }
}
