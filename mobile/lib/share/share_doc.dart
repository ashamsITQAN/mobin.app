// What is shared (the web app's "doc"): a mark or a note of the reader's (docOf), the content a place's window shows
// (docShown), several ayat with the service's text for each (docMulti), or ayat alone as printed (docRange); and the
// plain writing of each, to copy or to send as a text file (docText).
import '../data/dates.dart';
import '../data/meta.dart';
import '../data/mine.dart';
import '../sheet/note_card.dart' show noteDates;
import '../ui/colors.dart' show ar;

/// The file names begin with the app's address (FILE_PRE).
const filePre = 'mobin.app-';

/// One ayah of several: where it is, and the service's text for it (none when the ayat are shared alone).
class ShareSection {
  const ShareSection({required this.key, required this.page, this.body = '', this.rabt = ''});
  final String key;
  final int page;
  final String body, rabt;
}

/// Ayat of one surah shared alone, as printed.
class ShareRange {
  const ShareRange({required this.surah, required this.from, required this.to, required this.lines, required this.caption});
  final int surah, from, to, lines;
  final String caption;
}

class ShareDoc {
  const ShareDoc({
    required this.name,
    required this.title,
    this.source = '',
    this.body = '',
    this.foot = '',
    this.page,
    this.ayah = '',
    this.mark = '',
    this.word = '',
    this.voice,
    this.sections,
    this.range,
    this.bare = false,
    this.isMark = false,
  });

  /// The file's name, without its kind ("mobin.app-ayah-2-7").
  final String name;
  final String title, source, body, foot;
  final int? page;

  /// The ayah ("2:7") whose printed lines head the card, or none.
  final String ayah;

  /// What of the ayah is marked on the card: "sel" (the word), "mt" (the recurring phrases), or nothing.
  final String mark;

  /// The word the content is on ("2:7:3"), marked when [mark] is "sel".
  final String word;
  final Map<String, dynamic>? voice;
  final List<ShareSection>? sections;
  final ShareRange? range;
  final bool bare, isMark;

  /// The window's line under «مشاركة»: the service, then the title.
  String get what => [source, title].where((x) => x.isNotEmpty).join(' · ');
}

/// One of the reader's marks ("hifz", "read", "rev") or notes ("ayah:2:7"), as the web app's docOf().
ShareDoc? docOf(String k, Mine mine, Meta meta, {required String Function(String k, Map<String, dynamic> v) where}) {
  for (final (kind, _, name) in Mine.markKinds) {
    if (kind != k) continue;
    final v = mine.marks[k];
    if (v == null) return null;
    final key = v['key'] as String, a = key.split(':');
    return ShareDoc(
      name: '${filePre}mark-$k',
      title: '${meta.surahName(int.parse(a[0]))} · الآية ${ar(a[1])}',
      body: 'علامة $name',
      foot: 'وُضعت ${_date(v['t'])}',
      page: (v['page'] as num?)?.toInt(),
      ayah: key,
      isMark: true,
    );
  }
  final v = mine.notes[k];
  if (v == null) return null;
  final a = k.split(':'), title = '${v['title'] ?? ''}', text = '${v['t'] ?? ''}';
  return ShareDoc(
    name: '$filePre${k.replaceAll(':', '-')}',
    title: where(k, v),
    source: title.isNotEmpty ? 'تعليقي: $title' : 'تعليقي',
    body: text.isNotEmpty ? text : (title.isNotEmpty ? title : 'تعليق صوتي'),
    foot: '${mine.author.isEmpty ? '' : '${mine.author} · '}${noteDates(v)}',
    page: (v['page'] as num?)?.toInt(),
    ayah: a[0] == 'ayah' || a[0] == 'word' ? '${a[1]}:${a[2]}' : '',
    voice: v['voice'] is Map<String, dynamic> ? v['voice'] as Map<String, dynamic> : null,
  );
}

String _date(Object? t) => t is num ? fmtDate(t.toInt()) : '';

/// A volume and page mark of a printed book, kept inside the text (PAGE_MARK).
final pageMark = RegExp(r'^ج\s*\d+\s*ص\s*\d+$');

/// The text of a service's entry with its footnotes numbered and listed beneath, and its link to what follows (the
/// web app's plainEntry): footnote numbers wrapped in \u0003…\u0004, a book's page marks in \u0001…\u0002.
({String body, String rabt}) plainEntry(Map<String, dynamic> entry, {bool rabt = true}) {
  final notes = <String>[];
  var n = 0;
  final body = '${entry['النص'] ?? ''}'.replaceAllMapped(RegExp('¬([^¥]*)¥?'), (m) {
    final t = m[1]!.trim();
    if (t.isEmpty) return '';
    if (pageMark.hasMatch(t)) return ' \u0001${ar(t)}\u0002 ';
    n += 1;
    notes.add('\u0003${ar(n)}\u0004 $t');
    return '\u0003${ar(n)}\u0004';
  }).trim();
  final extra = entry['الهامش'] == null ? const <String>[] : '${entry['الهامش']}'.split(RegExp(r'\n+')).where((x) => x.isNotEmpty).toList();
  return (body: [body, ...notes, ...extra].join('\n'), rabt: rabt && entry['الربط'] != null ? '${entry['الربط']}'.trim() : '');
}

/// The marks of footnotes and pages as plain writing: [ج ١ ص ٢] and (١).
String plainMarks(String t) =>
    t.replaceAllMapped(RegExp('\u0001([^\u0002]*)\u0002'), (m) => '[${m[1]}]').replaceAllMapped(RegExp('\u0003\\(?([^\u0004)]*)\\)?\u0004'), (m) => '(${m[1]})');

/// The writing of [d] (the web app's docText): the ayah, the place, the service, the text, and the signature.
/// [ayahPlain] gives an ayah's words on its page ("" when they cannot be read).
Future<String> docText(ShareDoc d, Future<String> Function(int page, String key) ayahPlain, {int Function(String key)? pageOf}) async {
  Future<String> ayah(int? page, String key) async {
    if (page == null || key.isEmpty) return '';
    try {
      return await ayahPlain(page, key);
    } catch (_) {
      return '';
    }
  }

  const app = 'تطبيق مبين · mobin.app';
  if (d.range case final r?) {
    final out = ['[${d.title}]', ''];
    for (var a = r.from; a <= r.to; a++) {
      final key = '${r.surah}:$a', t = await ayah(pageOf?.call(key), key);
      out.add('${t.isNotEmpty ? '﴿$t﴾ ' : ''}($a)');
    }
    return '${out.join('\n')}\n— $app';
  }
  if (d.sections case final secs?) {
    final out = ['[${d.title}]', if (d.source.isNotEmpty) d.source, ''];
    for (final s in secs) {
      final t = await ayah(s.page, s.key);
      out.addAll([
        '${t.isNotEmpty ? '﴿$t﴾ ' : ''}(${s.key.split(':')[1]})',
        if (s.body.isNotEmpty) plainMarks(s.body),
        if (s.rabt.isNotEmpty) '◂ ${plainMarks(s.rabt)}',
        if (!d.bare) '',
      ]);
    }
    if (d.bare) out.add('');
    return '${out.join('\n')}— ${[d.foot, app].where((x) => x.isNotEmpty).join(' · ')}';
  }
  final t = await ayah(d.page, d.ayah);
  return '${t.isNotEmpty ? '﴿$t﴾\n' : ''}[${d.title}]${d.source.isNotEmpty ? '\n${d.source}' : ''}\n\n${plainMarks(d.body)}\n\n— ${[d.foot, app].where((x) => x.isNotEmpty).join(' · ')}';
}
