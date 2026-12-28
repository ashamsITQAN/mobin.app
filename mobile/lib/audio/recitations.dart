// The recitations the app plays, as the web app finds them: every complete Hafs recitation in Fanar, listed by the
// site itself (data/recitations.json, rebuilt there every day) with the surahs each has timed; the file of a surah
// and where each ayah begins and ends in it, asked of Fanar; and, for the recitations that have them, the moments of
// every word and of the reciter's own stops (timings/<reciter>/NNN.json, listed in data/timings.json).
import 'dart:convert';

import '../data/content.dart';
import '../data/fanar.dart';
import '../data/store.dart';
import 'kept.dart';

String _ar(Object n) => '$n'.replaceAllMapped(RegExp(r'\d'), (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)]);

class Reciter {
  const Reciter({required this.id, required this.name, required this.timed, this.part = 0, this.surahs, this.who = '', this.riwayah = '', this.source = ''});
  final String id;

  /// The reciter, the riwayah, and what tells two recitations of one reciter apart.
  final String name;

  /// Whether Fanar has the ayat's moments for it; [part]: in how many surahs, when not in all; [surahs]: which.
  final bool timed;
  final int part;
  final List<int>? surahs;
  final String who, riwayah;

  /// Where the recitation comes from (its publisher).
  final String source;

  /// The name in a list: every recitation offered is Hafs, so the riwayah is left out.
  String get short => name.replaceFirst(' · حفص عن عاصم', '');

  /// The name in a plain list of one line each (the web app's recLabel()).
  String get label => short + (!timed ? ' (غير مزمّنة)' : (part > 0 ? ' (مزمّنة في ${_ar(part)} سورة)' : ''));

  /// Whether the recitation is timed for one surah.
  bool timedIn(int surah) => surahs?.contains(surah) ?? timed;

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'timed': timed, 'part': part, 'tset': ?surahs, 'who': who, 'riw': riwayah, 'pub': source};

  static Reciter fromJson(Map<String, dynamic> j) => Reciter(
    id: '${j['id']}',
    name: '${j['name']}',
    timed: j['timed'] == true,
    part: (j['part'] as num?)?.toInt() ?? 0,
    surahs: (j['tset'] as List?)?.map((x) => (x as num).toInt()).toList(),
    who: '${j['who'] ?? ''}',
    riwayah: '${j['riw'] ?? ''}',
    source: '${j['pub'] ?? ''}',
  );
}

/// The file of one surah in a recitation: where it is, and where each ayah begins and ends in it (in thousandths of a
/// second); no moments at all when the recitation is not timed.
class Track {
  const Track({required this.url, required this.at, required this.duration, this.own = false, this.kept = false});

  /// Where the sound is: Fanar's address, or the file on the phone when the surah is kept there ([kept]).
  final String url;
  final bool kept;
  final Map<int, (int, int)>? at;
  final int duration;

  /// The ayat's moments are the app's own (Fanar has none for this recitation).
  final bool own;
}

/// A stop of the reciter's: from [start] to [end] of the file, the words from ayah [from] to ayah [to]; [place] is
/// its number among the stops that begin in its ayah.
class Breath {
  Breath(this.start, this.end, this.from, this.to, this.place);
  final int start, end, from, to, place;
}

/// The room a passage from [st] to [en] is played with, before its voice and after it (the web app's padRound; Ahmad,
/// 26 Dec 2026: «أريد المشغل يحتاط ويشغل قبل بداية الصوت ب 100 ملي سكند ويقف بعد الصوت ب 100 ملي سكند… لكن انتبه لتداخل
/// الأصوات»): 100 ms each way, for the moments lie on the voice itself and a letter is clipped where one is a little off,
/// but never past the middle of the silence that parts the passage from the voice beside it. Where the moments run end
/// to start nothing is added. Before a surah's first ayah lies its opening, which has no moments: 50.
(int, int) padRound(Map<int, (int, int)>? at, Fine? fine, num st, num en) {
  if (at == null) return (0, 0);
  int? before, after;
  void look(int a, int b) {
    if (a < st && b < en && (before == null || b > before!)) before = b;
    if (b > en && a > st && (after == null || a < after!)) after = a;
  }

  for (final (a, b) in at.values) {
    look(a, b);
  }
  for (final g in fine?.groups ?? const <Breath>[]) {
    look(g.start, g.end);
  }
  int room(num gap) => (gap / 2).clamp(0, 100).round();
  return (before == null ? st.clamp(0, 50).round() : room(st - before!), after == null ? 100 : room(after! - en));
}

/// The moments of every word and of every stop of the reciter's in one surah.
class Fine {
  Fine({required this.words, required this.groups, required this.count, this.at, this.ends = const {}});

  /// Each ayah's words: the word's number and the moment it begins.
  final Map<int, List<(int word, int start)>> words;
  final List<Breath> groups;

  /// How many stops begin in each ayah.
  final Map<int, int> count;
  final Map<int, (int, int)>? at;

  /// Where each word of an ayah ends (the same order as [words]; empty where the file does not say).
  final Map<int, List<int>> ends;

  static Fine parse(Object? j) {
    final m = j as Map<String, dynamic>, count = <int, int>{};
    (int, int) pair(Object? v) => (((v as List)[0] as num).toInt(), (v[1] as num).toInt());
    return Fine(
      words: {
        for (final e in (m['ayahs'] as Map<String, dynamic>).entries) int.parse(e.key): [for (final r in e.value as List) pair(r)],
      },
      groups: [
        for (final g in m['groups'] as List)
          () {
            final a = ((g as List)[2] as num).toInt();
            count[a] = (count[a] ?? 0) + 1;
            return Breath((g[0] as num).toInt(), (g[1] as num).toInt(), a, (g[3] as num).toInt(), count[a]!);
          }(),
      ],
      count: count,
      ends: {
        for (final e in (m['ayahs'] as Map<String, dynamic>).entries) int.parse(e.key): [for (final r in e.value as List) (r as List).length > 2 ? (r[2] as num).toInt() : -1],
      },
      at: m['at'] is Map ? {for (final e in (m['at'] as Map<String, dynamic>).entries) int.parse(e.key): pair(e.value)} : null,
    );
  }

  /// The printed words recited between two moments of ayat [a] to [b], as the words' names ("2:7:3").
  List<String> wordsIn(int surah, int a, int b, num start, num end) {
    final keys = <String>{};
    for (var n = a; n <= b; n++) {
      for (final (word, at) in words[n] ?? const <(int, int)>[]) {
        if (at >= start - 1 && at < end) keys.add('$surah:$n:$word');
      }
    }
    return keys.toList();
  }
}

/// «مزمّنة على مستوى …»: down to what a recitation is timed, said under its name ([fine]: the surahs it has words'
/// moments for; [surahName] names one).
String timedDownTo(Reciter r, List<int> fine, String Function(int surah) surahName) {
  if (!r.timed) return 'غير مزمّنة';
  final part = r.part > 0 ? ' في ${_ar(r.part)} سورة' : '';
  if (fine.isEmpty) return 'مزمّنة على مستوى الآية$part';
  final where = fine.length == 1 ? 'سورة ${surahName(fine[0])}' : '${_ar(fine.length)} سورة';
  return 'مزمّنة على مستوى الكلمة - الجملة - الآية${fine.length < (r.surahs?.length ?? 114) ? ' (الكلمة والجملة في $where فقط${part.isEmpty ? '' : '، والآية$part'})' : part}';
}

/// Names in the order of the Arabic alphabet, as near as this comes to a browser's own ordering of Arabic: the forms
/// of a letter count as the letter (أ إ آ as ا, ؤ as و, ئ as ي), the marks over and under letters do not count, and a
/// space comes before any letter. (Held to the browser's order of the site's whole list in test/audio_data_test.dart.)
int byArabic(String a, String b) {
  List<int> key(String s) => [
    for (final r in s.runes)
      if (!(r >= 0x64B && r <= 0x65F) && r != 0x670 && r != 0x640)
        switch (r) {
          0x622 || 0x623 || 0x625 || 0x671 => 0x627,
          0x624 => 0x648,
          0x626 => 0x64A,
          _ => r,
        },
  ];
  final x = key(a), y = key(b);
  for (var i = 0; i < x.length && i < y.length; i++) {
    if (x[i] != y[i]) return x[i] - y[i];
  }
  return x.length != y.length ? x.length - y.length : a.compareTo(b);
}

class Recitations {
  Recitations(this.content, this.store, {this.api = 'https://api.cms.itqan.dev', this.kept}) {
    // (a surah brought to the phone or taken off it is looked for again the next time it is played)
    kept?.changed.addListener(_tracks.clear);
  }
  final ContentSource content;
  final Store store;
  final String api;

  /// The recitations kept on the phone for use without a connection («دون اتصال»).
  final KeptRecitations? kept;

  static const untimed = 'تلاوة هذه السورة غير مزمّنة في فنار لهذا القارئ: يتاح بها الاستماع إلى السورة كاملة فقط، ولا يتاح الحفظ ولا الاستماع إلى آية بعينها.';

  Future<List<Reciter>>? _reciters;
  final _tracks = <String, Future<Track>>{}, _fine = <String, Future<Fine?>>{};
  Future<Map<String, List<int>>>? _have;

  /// The site's rows as the list the reader chooses from: the timed first, those timed in part after those timed
  /// whole, then by name.
  static List<Reciter> fromSite(List<dynamic> rows) {
    final seen = <String, int>{};
    for (final x in rows) {
      seen['${x['reciter']}'] = (seen['${x['reciter']}'] ?? 0) + 1;
    }
    final list = [
      for (final x in rows)
        () {
          final title = '${x['title'] ?? ''}', who = '${x['reciter']}', timed = (x['timed'] as List).map((n) => (n as num).toInt()).toList();
          final madd = title.contains('قصر') ? 'بقصر المنفصل' : (title.contains('توسط') ? 'بالتوسط' : '');
          return Reciter(
            id: '${x['id']}',
            name: '$who · ${x['riwayah']}${madd.isNotEmpty ? ' · $madd' : ((seen[who] ?? 0) > 1 && title.isNotEmpty ? ' · $title' : '')}',
            timed: timed.isNotEmpty,
            part: timed.isNotEmpty && timed.length < (x['surahs'] as List).length ? timed.length : 0,
            surahs: timed,
            who: who,
            riwayah: '${x['riwayah']}',
            source: '${x['publisher'] ?? ''}',
          );
        }(),
    ];
    int n(bool b) => b ? 1 : 0;
    return list..sort((a, b) => n(b.timed) - n(a.timed) != 0 ? n(b.timed) - n(a.timed) : (n(a.part > 0) - n(b.part > 0) != 0 ? n(a.part > 0) - n(b.part > 0) : byArabic(a.name, b.name)));
  }

  /// The reciters: the site's list, read at every start; the copy kept on the phone is only for when it cannot be
  /// read. (Without either the web app asks Fanar recitation by recitation; here the reader is told to connect.)
  Future<List<Reciter>> reciters() => _reciters ??=
      () async {
        try {
          final list = fromSite(await content.json('data/recitations.json') as List);
          if (list.isNotEmpty) {
            store.set('reciters3', jsonEncode({'t': DateTime.now().millisecondsSinceEpoch, 'list': list}));
            return list;
          }
        } catch (_) {}
        final kept = jsonDecode(store.get('reciters3', 'null'));
        final list = kept is Map && kept['list'] is List ? [for (final j in kept['list'] as List) Reciter.fromJson(j as Map<String, dynamic>)] : const <Reciter>[];
        if (list.isEmpty) throw StateError('no recitations');
        return list;
      }().onError<Object>((e, s) {
        _reciters = null;
        return Future<List<Reciter>>.error(e, s);
      });

  /// The surahs each recitation has words' moments for.
  Future<Map<String, List<int>>> fineSurahs() => _have ??= content
      .json('data/timings.json')
      .then((j) => {for (final e in (j as Map<String, dynamic>).entries) e.key: (e.value as List).map((n) => (n as num).toInt()).toList()})
      .onError<Object>((e, s) {
        _have = null;
        return const <String, List<int>>{};
      });

  /// The words' moments of one surah in one recitation; nothing when it has none (or they cannot be read now).
  Future<Fine?> fine(String reciter, int surah) => _fine['$reciter:$surah'] ??= () async {
    try {
      if (!((await fineSurahs())[reciter] ?? const []).contains(surah)) return null;
      return Fine.parse(await content.json('timings/$reciter/${'$surah'.padLeft(3, '0')}.json'));
    } catch (_) {
      return null;
    }
  }();

  /// The file of a surah and its ayat's moments, from Fanar; where Fanar has no moments for it, from the app's own
  /// where it has them. A surah kept on the phone is played from there: with a connection its moments are still
  /// Fanar's of now, and the kept file is used only while it is the file Fanar has; with none (or with Fanar slow to
  /// answer), the file and the moments kept with it.
  Future<Track> track(String reciter, int surah) => _tracks['$reciter:$surah'] ??=
      () async {
        Map<String, dynamic>? pick(Object? j) {
          final rows = j is Map && j['results'] is List ? j['results'] as List : const [];
          for (final r in rows) {
            if (r is Map<String, dynamic> && r['surah_number'] == surah) return r;
          }
          return null;
        }

        final have = await kept?.kept(reciter, surah);
        Track mine() => Track(url: Uri.file(have!.$1.path).toString(), at: have.$2.at, duration: have.$2.duration, own: have.$2.own, kept: true);
        Map<String, dynamic>? t;
        try {
          final asked = () async {
            return pick(await content.json('$api/recitations/$reciter/?page=$surah&page_size=1')) ?? pick(await content.json('$api/recitations/$reciter/?page_size=114'));
          }();
          t = await (have == null ? asked : asked.timeout(const Duration(seconds: 4)));
        } catch (_) {
          if (have == null) rethrow;
          return mine();
        }
        var url = t?['audio_url'];
        if (t == null || url is! String || url.isEmpty) {
          if (have == null) throw StateError('no track');
          return mine();
        }
        url = fanarBare(url);
        final sha = '${t['sha256'] ?? ''}', same = have != null && have.$2.url == url && (have.$2.sha.isEmpty || sha.isEmpty || have.$2.sha == sha);
        url = same ? Uri.file(have.$1.path).toString() : fanarSound(url);
        final dur = (t['duration_ms'] as num?)?.toInt() ?? 0, timings = t['ayahs_timings'];
        if (timings is! List || timings.isEmpty) {
          final f = await fine(reciter, surah);
          return Track(url: url, at: f?.at, duration: dur, own: f?.at != null, kept: same);
        }
        // (the moments are taken as they are)
        return Track(url: url, at: {for (final x in timings) int.parse('${x['ayah_key']}'.split(':')[1]): ((x['start_ms'] as num).toInt(), (x['end_ms'] as num).toInt())}, duration: dur, kept: same);
      }().onError<Object>((e, s) {
        _tracks.remove('$reciter:$surah');
        return Future<Track>.error(e, s);
      });
}
