// «آية وتفسير» (the web app's fillTafsir()): the page as one long column, each ayah as printed with the short content
// the reader chose under it. A touch on the ayah opens its window; the surah's name, at its start, the surah's.
import 'dart:math' as math;
import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/ayat.dart';
import '../data/content.dart';
import '../data/meta.dart';
import '../data/place.dart';
import '../data/projects.dart';
import '../data/store.dart';
import '../sheet/ayah_block.dart';
import '../sheet/content_card.dart';
import '../sheet/rich_text.dart';
import '../sheet/word_rows.dart' show WordRow, QirText;
import '../ui/ornament.dart';
import '../ui/themes.dart';
import '../ui/colors.dart';
import '../ui/exact_text.dart';
import '../ui/on_point.dart';
import '../ui/start_box.dart';
import 'page_data.dart';
import 'page_painter.dart' show PageMarks;

/// What may stand under each ayah, in the order it stands there.
const tvAll = ['al-mokhtasar', 'tafseer-muyassar', 'tafsir-alsaadi', 'al-jami-al-wajeez', 'ghareeb', 'word-meanings', 'irab-word', 'irab-nahj', 'sarf-word', 'qiraat-word'];

/// The reader's choice (store `tvset`), or the three the app starts with.
List<String> tvSetOf(Store store) {
  try {
    final a = jsonDecode(store.get('tvset', ''));
    if (a is List) return [for (final x in a) '$x'];
  } catch (_) {}
  return const ['al-mokhtasar', 'tafseer-muyassar', 'ghareeb'];
}

/// [id] chosen or not; the rest kept, in [tvAll]'s order.
void tvChoose(Store store, String id, bool on) {
  final now = tvSetOf(store);
  store.set(
    'tvset',
    jsonEncode([
      for (final x in tvAll)
        if (x == id ? on : now.contains(x)) x,
    ]),
  );
}

/// The service behind an id (the mukhtasar in the reader's language; of the ghareeb, the [book] chosen).
Project? tvProj(Projects ps, String id, {String lang = 'ar', String book = ''}) {
  if (id == 'ghareeb') return ps.gharib(book);
  if (id == 'al-mokhtasar') {
    for (final p in ps.all) {
      if (p.group == 'mokhtasar' && p.lang == lang) return p;
    }
  }
  for (final p in ps.all) {
    if (p.id == id) return p;
  }
  return null;
}

/// The name each stands under (the mukhtasar's whatever its language).
const tvNames = {
  'al-mokhtasar': 'المختصر في التفسير',
  'tafseer-muyassar': 'التفسير الميسر',
  'tafsir-alsaadi': 'تفسير السعدي',
  'al-jami-al-wajeez': 'الجامع الوجيز',
  'word-meanings': 'معاني المفردات',
  'irab-word': 'الإعراب',
  'irab-nahj': 'إعراب النهج القويم',
  'sarf-word': 'الصرف',
  'qiraat-word': 'القراءات',
};

String tvName(Project p) => p.group == 'mokhtasar'
    ? tvNames['al-mokhtasar']!
    : p.marksWords
    ? p.bookName
    : tvNames[p.id] ?? p.short ?? p.name;

const _ui = 'IBM Plex Sans Arabic';

class TafsirBody extends StatefulWidget {
  const TafsirBody({
    super.key,
    required this.page,
    required this.number,
    required this.meta,
    required this.colors,
    required this.projects,
    required this.content,
    required this.ayat,
    required this.store,
    required this.marks,
    required this.onAyah,
    required this.onSurah,
  });
  final MushafPage page;
  final int number;
  final Meta meta;
  final MobinColors colors;
  final Projects projects;
  final ContentSource content;
  final AyatSource ayat;
  final Store store;
  final PageMarks marks;
  final ValueChanged<String> onAyah;
  final ValueChanged<int> onSurah;

  @override
  State<TafsirBody> createState() => _TafsirBodyState();
}

class _TafsirBodyState extends State<TafsirBody> {
  /// Each card's content once read; null where there is nothing to show (the card is then left out).
  final _cards = <String, Future<CardBody?>>{};

  Future<CardBody?> _card(Project p, String key) => _cards.putIfAbsent('${p.id}|$key', () => _load(p, key));

  Future<CardBody?> _load(Project p, String key) async {
    final s = int.parse(key.split(':').first), at = Place(page: widget.number, surah: s, ayah: key);
    if (p.file == null && p.surah == null) return null;
    try {
      if (p.level == Level.ayah) {
        final e = (await widget.content.entries(p, at))[ContentSource.keyFor(Level.ayah, at)];
        if (e == null) return null;
        return CardEntry(e is Map<String, dynamic> ? e : {'النص': '$e'});
      }
      // a service of the words: the words of the ayah that have an entry, each with it (written as the page prints it)
      final data = await widget.content.entries(p, at), words = (await widget.ayat.load()).words(key) ?? const <String>[];
      final printed = {
        for (final w in AyahInk.of(widget.page, key)?.words ?? const <MNode>[])
          if (w['data-word-key'] != null && w['data-rasm-uthmani'] != null) w['data-word-key']!: w['data-rasm-uthmani']!,
      };
      final rows = [
        for (final (i, w) in words.indexed)
          if (data['$key:${i + 1}'] case final Map e when '${e['النص'] ?? ''}'.isNotEmpty && (!p.qiraat || ContentSource.readings(e['النص']).isNotEmpty))
            WordRow('$key:${i + 1}', printed['$key:${i + 1}'] ?? w, '${e['النص']}'),
      ];
      return rows.isEmpty ? null : CardWords(rows, qiraat: p.qiraat);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.colors, page = widget.page;
    final keys = <String>[];
    for (final f in page.root.byClass('ayah-fragment')) {
      final k = f['data-ayah-key'];
      if (k != null && !keys.contains(k)) keys.add(k);
    }
    final words = {for (final w in page.root.byClass('word')) w['data-word-key']};
    final chosen = [for (final id in tvSetOf(widget.store)) ?tvProj(widget.projects, id, book: widget.store.gharibBook)];
    final ayat = widget.store.get('ayat', '1') == '1';
    final list = <Widget>[];
    for (final key in keys) {
      final s = int.parse(key.split(':')[0]), a = int.parse(key.split(':')[1]);
      if (a == 1 && words.contains('$key:1')) list.add(_SurahButton(name: widget.meta.surahName(s), colors: c, onTap: () => widget.onSurah(s)));
      final ink = AyahInk.of(page, key);
      list.add(
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              key: ValueKey('tv-$key'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                _Quote(
                  onOpen: () => widget.onAyah(key),
                  child: ink != null
                      ? AyahBlock(ink: ink, colors: c, marks: widget.marks, maxWidth: double.infinity, onWord: (_) {})
                      : OnPoint(
                          child: Text(
                            '${widget.meta.surahName(s)} · الآية ${ar(a)}',
                            style: TextStyle(fontFamily: _ui, fontSize: 15, color: c.ink),
                          ),
                        ),
                ),
                for (final p in chosen)
                  FutureBuilder<CardBody?>(
                    key: ValueKey('tv-card-${p.id}-$key'),
                    future: _card(p, key),
                    builder: (context, snap) {
                      if (snap.connectionState == ConnectionState.done && snap.data == null) return const SizedBox.shrink();
                      return _TvCard(
                        title: tvName(p),
                        colors: c,
                        child: snap.data == null
                            ? OnPoint(
                                child: ExactText(
                                  '…',
                                  style: TextStyle(fontFamily: 'Amiri', fontSize: 17, color: c.ink),
                                  lineHeight: 32.3,
                                ),
                              )
                            : snap.data is CardWords
                            ? _TvWords(rows: (snap.data as CardWords).rows, qiraat: p.qiraat, colors: c)
                            : ContentCard(project: p, body: snap.data!, colors: c, ayat: ayat, bare: true),
                      );
                    },
                  ),
              ],
            ),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 10, 6, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: list),
    );
  }
}

/// The ayah as printed: a touch beside its writing opens its window, as a long press anywhere on it does (a short tap
/// on the writing itself opens nothing, as on the page).
class _Quote extends StatelessWidget {
  const _Quote({required this.onOpen, required this.child});
  final VoidCallback onOpen;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'افتح نافذة الآية',
    child: RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      gestures: {
        TapGestureRecognizer: GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(TapGestureRecognizer.new, (r) => r.onTap = onOpen),
        LongPressGestureRecognizer: GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
          () => LongPressGestureRecognizer(duration: const Duration(milliseconds: 450)),
          (r) => r.onLongPress = () {
            HapticFeedback.selectionClick();
            onOpen();
          },
        ),
      },
      child: child,
    ),
  );
}

/// One service's card under the ayah: its name, then what it says.
class _TvCard extends StatelessWidget {
  const _TvCard({required this.title, required this.colors, required this.child});
  final String title;
  final MobinColors colors;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = colors;
    return StartBox(
      fill: c.panel,
      line: c.line,
      start: c.accent,
      startWidth: 3,
      radius: 10,
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: OnPoint(
              child: ExactText(
                title,
                style: TextStyle(fontFamily: _ui, fontSize: 12.5, fontWeight: FontWeight.w600, color: c.accent),
                lineHeight: 19,
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

/// The surah's name where it starts on the page.
class _SurahButton extends StatelessWidget {
  const _SurahButton({required this.name, required this.colors, required this.onTap});
  final String name;
  final MobinColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = colors, art = wearing, wide = art == null ? 260.0 : math.min(340.0, MediaQuery.sizeOf(context).width * .86);
    return Center(
      child: Semantics(
        button: true,
        child: GestureDetector(
          key: const ValueKey('tv-surah'),
          onTap: onTap,
          child: CustomPaint(
            painter: art == null ? OrnamentPainter(c.mark, c.banner) : OrnPainter(art.ink(dark: c.dark).head, Size(art.headWide, 100)),
            child: SizedBox(
              width: wide,
              height: art == null ? 42 : wide * 100 / art.headWide,
              child: Center(
                child: OnPoint(
                  child: ExactText(
                    name,
                    style: TextStyle(fontFamily: 'Amiri', fontSize: 20, color: c.ink),
                    lineHeight: 35,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The words of the ayah, each with what the service says of it: the word in the mushaf's face, beside it the text.
class _TvWords extends StatelessWidget {
  const _TvWords({required this.rows, required this.qiraat, required this.colors});
  final List<WordRow> rows;
  final bool qiraat;
  final MobinColors colors;

  @override
  Widget build(BuildContext context) {
    final c = colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final r in rows)
          Padding(
            key: ValueKey('tv-word-${r.key}'),
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              textDirection: TextDirection.rtl,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 10,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 85.5),
                  child: OnPoint(
                    child: Text.rich(TextSpan(children: [quranWord(r.word, 19, c.accent)]), textDirection: TextDirection.rtl, softWrap: false, maxLines: 1),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: qiraat
                        ? QirText(r.text, colors: c, inRow: true)
                        : OnPoint(
                            child: Text(
                              (r.text ?? '').replaceAll(RegExp(r'\s+'), ' ').trim(),
                              textAlign: TextAlign.justify,
                              textDirection: TextDirection.rtl,
                              style: textStyle(c, size: 17, height: 1.9),
                              strutStyle: strutOf(size: 17, height: 1.9),
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
