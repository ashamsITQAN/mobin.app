// One service's entry for a place, as the web app's card() lays it out: what kind of content it is and whose, its
// source, then the entry's own fields in their order: the text, «الربط» in its box, and the rest as a short list.
import 'package:material_ui/material_ui.dart';

import '../data/projects.dart';
import '../ui/colors.dart';
import '../ui/exact_text.dart';
import '../ui/on_point.dart';
import '../ui/start_box.dart';
import 'rich_text.dart';

/// What a card has to show.
sealed class CardBody {
  const CardBody();
}

/// The entry of the place.
class CardEntry extends CardBody {
  const CardEntry(this.entry);
  final Map<String, dynamic> entry;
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

  /// A service this trial does not show yet.
  static const later = CardWord('تأتي هذه الخدمة في مرحلة قادمة من نسخة التجربة.');
}

const _ui = 'IBM Plex Sans Arabic';

class ContentCard extends StatelessWidget {
  const ContentCard({super.key, required this.project, required this.body, required this.colors, required this.ayat, required this.rabt});
  final Project project;
  final CardBody body;
  final MobinColors colors;

  /// The reader's choices: the Quran's words set apart in the text, and «الربط» shown.
  final bool ayat, rabt;

  @override
  Widget build(BuildContext context) {
    final c = colors, p = project, ui = TextStyle(fontFamily: _ui, color: c.ink, fontWeight: FontWeight.w400);
    Widget tag(String t, {bool src = false}) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        border: Border.all(color: src ? c.mark : c.line),
        borderRadius: BorderRadius.circular(999),
      ),
      child: ExactText(t, style: ui.copyWith(fontSize: 11, color: src ? c.mark : c.muted), lineHeight: 17, hug: true),
    );
    Widget para(String t) => OnPoint(
      child: ExactText(t, style: ui.copyWith(fontSize: 13, color: c.muted), lineHeight: 19),
    );

    final rows = <Widget>[
      Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: OnPoint(child: Wrap(spacing: 6, runSpacing: 6, children: [tag(p.kind), tag(p.source, src: true)])),
      ),
      if (p.credit != null) Padding(padding: const EdgeInsets.only(bottom: 6), child: para('المصدر: ${p.credit}')),
    ];
    final b = body;
    if (b is CardWord) {
      rows.add(para(b.words));
    } else if (b is CardEntry) {
      final list = <(String, String)>[];
      for (final e in b.entry.entries) {
        final k = e.key, v = e.value;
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
              padding: const EdgeInsets.only(top: 16),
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
                        child: Text(k, style: ui.copyWith(fontSize: 14, height: 1.5, color: c.muted)),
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
                              style: TextStyle(fontFamily: 'Amiri', fontSize: 16, height: 1.75, color: c.ink, fontWeight: FontWeight.w400),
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
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows),
    );
  }
}
