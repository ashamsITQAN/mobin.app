// The window that opens for a place on the page: a word, an ayah, a surah or the page itself (the web app's #sheet).
// Its frame is here: the title, the levels, the way to the next and the previous, and the way out. What it shows of
// each place (tafsir, meanings, readings…) comes with the content.
import 'package:material_ui/material_ui.dart';

import '../data/meta.dart';
import '../ui/colors.dart';
import '../ui/exact_text.dart';

enum Level { word, ayah, surah, page }

const levelNames = {Level.word: 'الكلمة', Level.ayah: 'الآية', Level.surah: 'السورة', Level.page: 'الصفحة'};

/// A place in the mushaf, as far down as it was pointed at: always a page and a surah; an ayah ("2:7") where there is
/// one; a word ("2:7:3", with its writing) when one word was chosen.
@immutable
class Place {
  const Place({required this.page, required this.surah, this.ayah, this.word, this.text, this.only});
  final int page, surah;
  final String? ayah, word, text;

  /// A place that is one thing only (a page with no writing of that surah read yet): no other level is offered.
  final Level? only;

  List<Level> get levels => only != null ? [only!] : [if (word != null) Level.word, if (ayah != null) Level.ayah, Level.surah, Level.page];
}

class PlaceSheet extends StatelessWidget {
  const PlaceSheet({super.key, required this.place, required this.level, required this.meta, required this.colors, required this.onLevel, required this.onStep, required this.onClose});
  final Place place;
  final Level level;
  final Meta meta;
  final MobinColors colors;
  final ValueChanged<Level> onLevel;

  /// To the next (1) or the previous (-1) of the same kind.
  final ValueChanged<int> onStep;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final c = colors, ui = TextStyle(fontFamily: 'IBM Plex Sans Arabic', color: c.ink);
    final an = place.ayah == null ? '' : ar(place.ayah!.split(':')[1]);
    final (String big, String sub) = switch (level) {
      Level.word => (place.text ?? '', '${meta.surahName(place.surah)} · الآية $an · الكلمة ${ar(place.word!.split(':')[2])}'),
      Level.ayah => ('${meta.surahName(place.surah)} · الآية $an', 'الصفحة ${ar(place.page)}'),
      Level.surah => (meta.surahName(place.surah), '${ar(meta.surahs[place.surah]!.ayahs)} آية'),
      Level.page => ('الصفحة ${ar(place.page)}', divisionName(meta, meta.page(place.page))),
    };
    Widget square(String sign, String label, VoidCallback? onTap, {required double size, Color? color, FontWeight weight = FontWeight.w400}) => Semantics(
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
            border: Border.all(color: c.line),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            sign,
            style: ui.copyWith(fontSize: size, height: 1, color: color ?? c.ink, fontWeight: weight),
          ),
        ),
      ),
    );
    Widget chip(Level l) {
      final on = l == level;
      return Semantics(
        button: true,
        selected: on,
        label: levelNames[l],
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onLevel(l),
          child: Container(
            height: 29,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: on ? c.accent : c.paper,
              border: Border.all(color: on ? c.accent : c.line),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Center(
              widthFactor: 1,
              child: Text(
                levelNames[l]!,
                style: ui.copyWith(fontSize: 13, height: 19 / 13, color: on ? c.panel : c.ink, fontWeight: on ? FontWeight.w500 : FontWeight.w400),
              ),
            ),
          ),
        ),
      );
    }

    Widget nav(String name, String label, int dir) => Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onStep(dir),
        child: Container(
          height: 33,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: c.paper,
            border: Border.all(color: c.line),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(name, style: ui.copyWith(fontSize: 13, height: 19 / 13)),
        ),
      ),
    );

    final levels = place.levels;
    final tight = MediaQuery.sizeOf(context).width <= 480; // four buttons share the row on a phone
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      label: big,
      explicitChildNodes: true,
      child: Container(
        decoration: BoxDecoration(
          color: c.panel,
          border: Border.all(color: c.line),
          borderRadius: BorderRadius.circular(14),
          boxShadow: const [BoxShadow(color: Color.fromRGBO(0, 0, 0, .28), offset: Offset(0, 12), blurRadius: 33.77)],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // a word is shown as the mushaf writes it; the other titles are plain
                        level == Level.word
                            ? ExactText(
                                big,
                                style: TextStyle(fontFamily: 'Amiri Quran', fontSize: 30, color: c.ink),
                                lineHeight: 57,
                              )
                            : ExactText(big, style: ui.copyWith(fontSize: 18, fontWeight: FontWeight.w600), lineHeight: 27),
                        ExactText(sub, style: ui.copyWith(fontSize: 13, color: c.muted), lineHeight: 19),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  square('×', 'إغلاق', onClose, size: 18),
                ],
              ),
            ),
            if (levels.length > 1)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: Wrap(spacing: 6, runSpacing: 6, children: [for (final l in levels) chip(l)]),
              ),
            Container(height: 1, color: c.line),
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Text(
                    'محتوى هذه النافذة (التفسير والمعاني والقراءات وغيرها) يأتي في مرحلة المحتوى.',
                    textAlign: TextAlign.center,
                    style: ui.copyWith(fontSize: 14, height: 1.7, color: c.muted),
                  ),
                ),
              ),
            ),
            Container(height: 1, color: c.line),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  nav(tight ? 'السابقة' : '${levelNames[level]} السابقة', '${levelNames[level]} السابقة', -1),
                  nav(tight ? 'التالية' : '${levelNames[level]} التالية', '${levelNames[level]} التالية', 1),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// «ربع الحزب ١ · الجزء ١»: where a page lies; a page on which a quarter begins says which quarter.
String divisionName(Meta meta, PageMeta p) {
  const quarters = ['', 'الحزب ', 'ربع الحزب ', 'نصف الحزب ', 'ثلاثة أرباع الحزب '];
  final begins = meta.rub.any((r) => r.page == p.page);
  return '${begins && p.rub >= 1 && p.rub <= 4 ? quarters[p.rub] : 'الحزب '}${ar(p.hizb)} · الجزء ${ar(p.juz)}';
}
