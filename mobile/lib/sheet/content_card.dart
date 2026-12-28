// One service's entry for a place, as the web app's card() lays it out: the line of its source, then the entry's own
// fields in their order: the text, «الربط» in its box, and the rest as a short list.
import 'package:material_ui/material_ui.dart';

import '../data/projects.dart';
import '../data/tajweed.dart';
import '../ui/colors.dart';
import '../ui/exact_text.dart';
import '../ui/on_point.dart';
import '../ui/start_box.dart';
import 'mut_card.dart';
import 'rich_text.dart';
import 'tajweed_card.dart';
import 'topics_card.dart';
import 'word_rows.dart';

/// What a card has to show.
sealed class CardBody {
  const CardBody();
}

/// The entry of the place.
class CardEntry extends CardBody {
  const CardEntry(this.entry);
  final Map<String, dynamic> entry;
}

/// The words of the ayah, each with the service's text for it.
class CardWords extends CardBody {
  const CardWords(this.rows, {required this.qiraat});
  final List<WordRow> rows;
  final bool qiraat;
}

/// The phrases of the ayah that recur elsewhere, each with the ayat that hold it; and where the line under a marked
/// word is broken, by the word.
class CardMut extends CardBody {
  const CardMut(this.groups, {this.gaps = const {}});
  final List<MutGroup> groups;
  final Map<String, List<double>> gaps;
}

/// The hukums of tajweed found on the ayah or the word, by category; whether the page is coloured by them now.
class CardTajweed extends CardBody {
  const CardTajweed(this.lines, {required this.word, required this.marking, this.scheme, this.schemeLines = const [], this.schemeOff = const {}});
  final List<TjLine> lines;
  final bool word, marking;

  /// The printed mushaf's way of colouring chosen, and the lines of its legend that colour something here.
  final TjScheme? scheme;
  final List<TjLegend> schemeLines;

  /// The names of the scheme's lines the reader switched off.
  final Set<String> schemeOff;
}

/// The subjects of the thematic division on the page.
class CardTopics extends CardBody {
  const CardTopics(this.rows, {required this.proposed});
  final List<TopicLine> rows;
  final bool proposed;
}

/// The reader's own note on the place (drawn by the window itself: see NoteCard).
class CardNote extends CardBody {
  const CardNote();
}

/// A line said in place of an entry.
class CardWord extends CardBody {
  const CardWord(this.words, {this.unlinked = false});
  final String words;

  /// The service is listed but nothing feeds it yet.
  final bool unlinked;

  static const failed = CardWord('تعذّر تحميل محتوى هذا المشروع.');
  static const surahFailed = CardWord('تعذّر تحميل هذا المحتوى من موقع سورة. تحقق من الاتصال ثم أعد المحاولة.');
  static const none = CardWord('لا يوجد محتوى لهذا الموضع.');
  static const notLinked = CardWord('لم يُربط بعد. يُضاف هذا المشروع من فنار.', unlinked: true);

  static const mutFailed = CardWord('تعذّر تحميل بيانات المتشابهات.');
  static const mutNone = CardWord('لا متشابهات مسجّلة لهذه الآية.');
  static const tajweedFailed = CardWord('تعذّر تحميل بيانات التجويد. تحقق من الاتصال ثم أعد فتح النافذة.');
  static const later = CardWord('تأتي هذه الخدمة في مرحلة قادمة من نسخة التجربة.');
}

const _ui = 'IBM Plex Sans Arabic';

class ContentCard extends StatelessWidget {
  const ContentCard({
    super.key,
    required this.project,
    required this.body,
    required this.colors,
    required this.ayat,
    required this.rabt,
    this.picked,
    this.reveal = 0,
    this.onPick,
    this.onJump,
    this.onRules,
    this.onShow,
    this.bare = false,
    this.flush = false,
  });
  final Project project;
  final CardBody body;
  final MobinColors colors;

  /// The reader's choices: the Quran's words set apart in the text, and «الربط» shown.
  final bool ayat, rabt;

  /// For the rows of words: the word chosen, a count that changes when its row is to be shown, and a touch on a row.
  final String? picked;
  final int reveal;
  final ValueChanged<String>? onPick;

  /// A touch on an ayah listed in the card: its page, and the ayah.
  final void Function(int page, String ayah)? onJump;

  /// «اختيار الأحكام الملوّنة» under the colours of tajweed.
  final VoidCallback? onRules;

  /// A touch on one of the page's subjects: its ayat on the page.
  final ValueChanged<Set<String>>? onShow;

  /// Under an ayah in «آية وتفسير» (the web app's .tv-body): no line of the source, «الربط» 8 below the text, the
  /// rest of the entry in the face of the text.
  final bool bare;

  /// One of several entries in the card (the books of the ghareeb): no room of its own above and below.
  final bool flush;

  @override
  Widget build(BuildContext context) {
    final c = colors, p = project, ui = TextStyle(fontFamily: _ui, color: c.ink, fontWeight: FontWeight.w400);
    Widget para(String t) => OnPoint(
      child: ExactText(t, style: ui.copyWith(fontSize: 13, color: c.muted), lineHeight: 19),
    );

    // (the recurring phrases name their source under the list, and nothing over it)
    final rows = <Widget>[
      if (!p.mut && !bare)
        if (p.sourceLine case final line?) Padding(padding: const EdgeInsets.only(bottom: 6), child: para(line)),
    ];
    final b = body;
    if (b is CardWord) {
      rows.add(para(b.words));
    } else if (b is CardMut) {
      rows.add(MutList(groups: b.groups, gaps: b.gaps, colors: c, onJump: onJump ?? (_, _) {}));
      if (p.sourceLine case final line?) rows.add(para(line));
    } else if (b is CardTajweed) {
      rows.add(
        TajweedCard(
          lines: b.lines,
          word: b.word,
          marking: b.marking,
          scheme: b.scheme,
          schemeLines: b.schemeLines,
          schemeOff: b.schemeOff,
          colors: c,
          onRules: onRules ?? () {},
          under: p.sourceLine != null,
        ),
      );
    } else if (b is CardTopics) {
      rows.add(TopicsCard(rows: b.rows, proposed: b.proposed, colors: c, onShow: onShow ?? (_) {}));
    } else if (b is CardWords) {
      if (b.rows.isEmpty) {
        rows.add(para(b.qiraat ? 'لا خلاف بين القراء في كلمات هذه الآية.' : 'لا يوجد محتوى لهذه الآية.'));
      } else {
        if (b.qiraat) rows.add(para('تُعرض الكلمات التي فيها خلاف فقط؛ وبقية كلمات الآية لا خلاف فيها.'));
        rows.add(WordRows(rows: b.rows, qiraat: b.qiraat, colors: c, picked: picked, reveal: reveal, onPick: onPick ?? (_) {}));
      }
    } else if (b is CardEntry) {
      final list = <(String, String)>[];
      for (final e in b.entry.entries) {
        final k = e.key, v = e.value;
        if (k == 'النص' && p.qiraat) {
          rows.add(QirText(v, colors: c, inRow: false));
          continue;
        }
        if (k == 'النص') {
          final extra = b.entry['الهامش'];
          rows.add(
            RichTextView(
              text: '$v',
              extraNotes: extra == null || '$extra'.isEmpty ? const [] : '$extra'.split(RegExp(r'\n+')).where((x) => x.isNotEmpty).toList(),
              gharib: p.marksWords,
              ayat: ayat,
              colors: c,
            ),
          );
          continue;
        }
        if (k == 'الهامش' || (p.marksWords && k == 'الكلمات')) continue;
        if (k == 'الربط') {
          if (!rabt) continue;
          rows.add(
            Padding(
              padding: EdgeInsets.only(top: bare ? 8 : 16),
              child: Semantics(
                label: 'الربط بين الآيات',
                container: true,
                child: StartBox(
                  fill: c.banner,
                  line: c.mark,
                  start: c.mark,
                  startWidth: 4,
                  radius: 8,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: RichPara('$v', colors: c, ayat: ayat),
                ),
              ),
            ),
          );
          continue;
        }
        list.add((k, v is num || RegExp(r'^[\d:\s–-]+$').hasMatch('$v') ? ar(v ?? '') : '$v'));
      }
      if (list.isNotEmpty) {
        // the rest of the entry: each field's name, and its value beside it
        rows.add(
          Table(
            columnWidths: const {0: IntrinsicColumnWidth(), 1: FlexColumnWidth()},
            children: [
              for (final (i, (k, v)) in list.indexed)
                TableRow(
                  children: [
                    Padding(
                      padding: EdgeInsetsDirectional.only(top: i > 0 ? 4 : 0, end: 14),
                      child: OnPoint(
                        child: Text(
                          k,
                          style: ui.copyWith(fontSize: bare ? 12.5 : 14, height: bare ? 32.3 / 12.5 : 1.5, color: c.muted),
                        ),
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.only(top: i > 0 ? 4 : 0),
                      child: OnPoint(
                        child: Directionality(
                          textDirection: directionOf(v),
                          child: Align(
                            alignment: AlignmentDirectional.topStart,
                            child: Text(
                              v,
                              style: TextStyle(fontFamily: 'Amiri', fontSize: bare ? 17 : 16, height: bare ? 1.9 : 1.75, color: c.ink, fontWeight: FontWeight.w400),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        );
      }
    }
    return Padding(
      padding: EdgeInsets.symmetric(vertical: bare || flush ? 0 : 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows),
    );
  }
}
