// The content of the place window: every service's entries are files of the site itself (content/<service>/<page>.json,
// written when the site is published from Fanar and the Surah site), read when a place is opened and kept on the
// device, so a place opened once opens again without a connection. Nothing of the content is changed here.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import 'edition.dart';
import 'place.dart';
import 'projects.dart';
import 'tajweed.dart';
import 'topics.dart';

/// Reads a file of the site by its path there ("content/al-mokhtasar/003.json"), or a whole address.
typedef ReadText = Future<String> Function(String path);

const site = 'https://mobin.app/';

/// The Surah site's own service, asked only for an ayah the site's files do not hold.
const surahApi = 'https://dev.surahapp.com';

String _pad(int n) => n.toString().padLeft(3, '0');

/// A phrase that recurs in the mushaf: how many times it comes and in how many ayat, and where: each ayah with the
/// words the phrase takes in it (counted from 1; an ayah may hold it more than once).
class MutPhrase {
  const MutPhrase(this.times, this.ayat, this.where);
  final int times, ayat;
  final Map<String, List<(int, int)>> where;
}

/// The phrases that recur (the site's data/mutashabihat.json, made from QUL's list by scripts/mutashabihat.py), and
/// for every ayah the phrases it holds, as the web app's loadMut() lists them.
class Mutashabihat {
  Mutashabihat(this.phrases) {
    // (the web app goes through the phrases in the order of their numbers, the order a browser keeps such names in)
    for (final id in phrases.keys.toList()..sort((a, b) => (int.tryParse(a) ?? 0).compareTo(int.tryParse(b) ?? 0))) {
      phrases[id]!.where.forEach((ayah, ranges) {
        for (final (from, to) in ranges) {
          (by[ayah] ??= []).add((id: id, from: from, to: to));
        }
      });
    }
  }
  factory Mutashabihat.parse(dynamic j) => Mutashabihat({
    for (final e in (j['p'] as Map<String, dynamic>).entries)
      e.key: MutPhrase(e.value[0] as int, e.value[1] as int, {
        for (final w in (e.value[3] as Map<String, dynamic>).entries) w.key: [for (final r in w.value as List) (r[0] as int, r[1] as int)],
      }),
  });

  final Map<String, MutPhrase> phrases;
  final by = <String, List<({String id, int from, int to})>>{};

  /// The phrases of [ayah], each once, by where they begin in it; those that hold the word [focus] first.
  List<({String id, int from, int to})> of(String ayah, {int focus = 0}) {
    final once = <String, ({String id, int from, int to})>{};
    for (final r in by[ayah] ?? const <({String id, int from, int to})>[]) {
      once[r.id] = r;
    }
    final out = once.values.toList();
    bool before(({String id, int from, int to}) a, ({String id, int from, int to}) b) {
      final fa = focus >= a.from && focus <= a.to, fb = focus >= b.from && focus <= b.to;
      return fa != fb ? fa : a.from < b.from;
    }

    // (a stable sort, as a browser's: phrases that begin at one word keep their order)
    for (var i = 1; i < out.length; i++) {
      for (var j = i; j > 0 && before(out[j], out[j - 1]); j--) {
        final t = out[j];
        out[j] = out[j - 1];
        out[j - 1] = t;
      }
    }
    return out;
  }
}

class ContentSource {
  ContentSource([ReadText? read]) : _read = read ?? SiteFiles(null).read;
  final ReadText _read;
  final _json = <String, Future<dynamic>>{};
  final _views = <String, Map<String, dynamic>>{}, _surah = <String, Future<Map<String, dynamic>>>{};
  dynamic _have; // which ayat of the Surah site's services the site's files hold (data/surah-site.json)

  /// A file of the site, read once. One that failed is asked for again the next time.
  Future<dynamic> json(String path) => _json[path] ??= _read(path).then(jsonDecode).onError<Object>((e, s) {
    _json.remove(path);
    return Future<dynamic>.error(e, s);
  });

  Future<Mutashabihat>? _mut;

  /// The phrases that recur, read once (asked for again if the reading failed).
  Future<Mutashabihat> mut() => _mut ??= json('data/mutashabihat.json').then(Mutashabihat.parse).onError<Object>((e, s) {
    _mut = null;
    return Future<Mutashabihat>.error(e, s);
  });

  Future<({Map<String, List<int>> words, Set<String> missing})?>? _qir;

  /// The words the readers differ on, ayah by ayah (the site's data/qiraat.json, made with the site); [missing]: the
  /// ayat it could not be made for, which are asked of the service itself. Nothing when it cannot be read (asked for
  /// again the next time).
  Future<({Map<String, List<int>> words, Set<String> missing})?> qiraatIndex() => _qir ??= json('data/qiraat.json')
      .then<({Map<String, List<int>> words, Set<String> missing})?>(
        (j) => (
          words: {
            for (final e in ((j['w'] ?? const {}) as Map<String, dynamic>).entries) e.key: [for (final n in e.value as List) (n as num).toInt()],
          },
          missing: {...((j['missing'] ?? const []) as List).cast<String>()},
        ),
      )
      .onError<Object>((_, _) {
        _qir = null;
        return null;
      });

  Future<TajweedRules>? _tj;

  /// The hukums of tajweed, their categories and topics (the site's data/tajweed-rules.json), read once.
  Future<TajweedRules> tajweedRules() => _tj ??= json('data/tajweed-rules.json').then(TajweedRules.parse).onError<Object>((e, s) {
    _tj = null;
    return Future<TajweedRules>.error(e, s);
  });

  /// The hukums on each character of each word of a page: {"2:6:1": [[place, hukum, ...], ...]}.
  Future<Map<String, dynamic>> tajweedPage(int page) async => (await json('content/tajweed/${_pad(page)}.json')) as Map<String, dynamic>;

  Future<List<TjScheme>>? _tjSchemes;

  /// The ways printed tajweed mushafs colour (the site's data/tajweed-schemes.json), read once.
  Future<List<TjScheme>> tajweedSchemes() => _tjSchemes ??= json('data/tajweed-schemes.json').then(TjScheme.list).onError<Object>((e, s) {
    _tjSchemes = null;
    return Future<List<TjScheme>>.error(e, s);
  });

  /// The scheme the reader chose ([id], kept under `tjscheme`), or null for the app's own colours (also when the list
  /// no longer has it).
  Future<TjScheme?> tajweedScheme(String id) async => id.isEmpty ? null : (await tajweedSchemes()).where((s) => s.id == id).firstOrNull;

  /// What a scheme colours on a page: {"2:6:1": [[first, last, class], ...]}.
  Future<Map<String, dynamic>> tajweedSchemePage(int page, String scheme) async =>
      ((await json('content/tajweed-schemes/${_pad(page)}.json')) as Map<String, dynamic>)[scheme] as Map<String, dynamic>? ?? const {};

  Future<Topics>? _topics;

  /// The thematic division (the site's data/topics.json), read once (asked for again if the reading failed).
  Future<Topics> topics() => _topics ??= json('data/topics.json').then(Topics.parse).onError<Object>((e, s) {
    _topics = null;
    return Future<Topics>.error(e, s);
  });

  /// An ayah as commonly written (the site's content/ayah-text), for what is copied or shared; nothing when it
  /// cannot be read.
  Future<String> ayahPlain(int page, String ayah) async {
    try {
      return '${((await json('content/ayah-text/${_pad(_filed(ayah, page))}.json')) as Map<String, dynamic>)[ayah]['النص'] ?? ''}';
    } catch (_) {
      return '';
    }
  }

  Future<Map<String, List<double>>>? _gaps;

  /// Where the line under a word of a recurring phrase is broken, by the word (the app's own
  /// assets/data/mark-gaps.json, see tool/mark_gaps.py). Without the file the lines are whole.
  Future<Map<String, List<double>>> markGaps() => _gaps ??= json('data/mark-gaps.json')
      .then(
        (j) => {
          for (final e in (j['words'] as Map<String, dynamic>).entries) e.key: [for (final x in e.value as List) (x as num).toDouble()],
        },
      )
      .onError<Object>((_, _) => const {});

  /// The name of a place at [level], as the entries are filed: "2:7:3", "2:7", the surah's or the page's number.
  static String keyFor(Level level, Place at) => switch (level) {
    Level.word => at.word!,
    Level.ayah => at.ayah!,
    Level.surah => '${at.surah}',
    Level.page => '${at.page}',
  };

  static String _surahText(Object? t) => '${t ?? ''}'.replaceAll(RegExp(r'\r\n?'), '\n').replaceAllMapped(RegExp(r'\*([^*\n]+)\*'), (m) => '﴿${m[1]}﴾').trim();

  /// The mushaf shown, when it is not the one the content is filed by (the 1405 print): an ayah's files are found by it.
  /// How much of each Surah site service the site's files hold: a '1' for each ayah held, '0' for one not yet
  /// (data/surah-site.json; nothing when it cannot be read).
  Future<Map<String, String>> surahHave() async {
    try {
      _have ??= await json('data/surah-site.json');
    } catch (_) {}
    final h = _have is Map ? _have['have'] : null;
    return {
      if (h is Map)
        for (final e in h.entries)
          if (e.value is String) '${e.key}': e.value as String,
    };
  }

  Edition? edition;
  int _filed(String? key, int page) => edition?.filedAt(key, page) ?? page;

  /// The entries of [p] around [at]: of its page, of its ayah, or of the whole mushaf, by the name of each place.
  Future<Map<String, dynamic>> entries(Project p, Place at) async {
    if (p.field != null) {
      // one file, a part of it for each service (the introductions of the surahs)
      final j = await json(p.file!) as Map<String, dynamic>;
      return _views[p.id] ??= {
        for (final e in j.entries)
          if (e.value is Map && e.value[p.field] != null && '${e.value[p.field]}'.isNotEmpty) e.key: {'النص': e.value[p.field]},
      };
    }
    if (p.surah == null) return (await json(p.file!.replaceAll('{page}', _pad(_filed(at.ayah ?? at.word, at.page))))) as Map<String, dynamic>;
    final pre = at.ayah!, word = p.level == Level.word;
    Map<String, dynamic> shape(Object? raw) => {
      'النص': word ? (p.qiraat ? '$raw'.replaceAll(RegExp(r'\r\n?'), '\n').trim() : _surahText(raw).replaceFirst(RegExp(r'^\{[^{}]*\}:\s*'), '')) : _surahText(raw),
    };
    Future<Map<String, dynamic>> live() {
      final sa = pre.split(':'), url = word ? '$surahApi/api/v1/word/${p.surah}/${sa[0]}/${sa[1]}/1/300' : '$surahApi/api/v1/aya/${p.surah}/${sa[0]}/${sa[1]}';
      return _surah[url] ??= _read(url)
          .then((t) {
            final j = jsonDecode(t), out = <String, dynamic>{};
            if (j is List) {
              for (final w in j) {
                if (w is Map && w['content'] != null && '${w['content']}'.isNotEmpty) out['$pre:${w['word_number']}'] = shape(w['content']);
              }
            } else if (j is Map && j['content'] != null && '${j['content']}'.isNotEmpty) {
              out[pre] = shape(j['content']);
            }
            return out;
          })
          .onError<Object>((e, s) {
            _surah.remove(url);
            return Future<Map<String, dynamic>>.error(e, s);
          });
    }

    // the site's own copy, kept in step with the Surah site when it is published: quick, and there without a connection
    final key = 'own:${p.surah}:${at.page}:$pre';
    return _surah[key] ??=
        () async {
          try {
            _have ??= await json('data/surah-site.json');
          } catch (_) {
            // (not known: the copy is tried, and the Surah site itself after it)
          }
          final have = _have is Map && _have['have'] is Map ? _have['have'][p.surah] : null;
          if (_have != null && (have is! String || !_holds(have, pre))) return live();
          final j = await json('content/surah-${p.surah}/${_pad(_filed(pre, at.page))}.json') as Map<String, dynamic>;
          return {
            for (final k in j.keys)
              if (word ? k.startsWith('$pre:') : k == pre) k: shape(j[k]),
          };
        }().onError<Object>((e, s) {
          _surah.remove(key);
          return live();
        });
  }

  /// The number of ayat in each surah before it, to find an ayah's place in the order of the mushaf.
  List<int>? ayahCounts;
  bool _holds(String have, String ayah) {
    final counts = ayahCounts;
    if (counts == null) return true;
    final sa = ayah.split(':').map(int.parse).toList();
    var g = sa[1] - 1;
    for (var k = 1; k < sa[0]; k++) {
      g += counts[k - 1];
    }
    return g < have.length && have[g] == '1';
  }

  /// A word's readings as the Surah site writes them: "@readers/what they read@…", then the same again under
  /// "---{عند الوصل}---"; "لا خلاف…" where all read alike. The parts on which the readers differ.
  static List<({String label, List<String> items})> readings(Object? raw) {
    final text = '${raw ?? ''}', mark = RegExp(r'\n?---\{([^}]*)\}---\n?'), out = <({String label, List<String> items})>[];
    var from = 0, label = '';
    void part(String t) {
      t = t.trim();
      if (t.isEmpty || t.startsWith('لا خلاف')) return;
      out.add((
        label: label,
        items: [
          for (final x in t.split('@'))
            if (x.trim().isNotEmpty) x.trim(),
        ],
      ));
    }

    for (final m in mark.allMatches(text)) {
      part(text.substring(from, m.start));
      label = m[1]!;
      from = m.end;
    }
    part(text.substring(from));
    return out;
  }

  /// Whether a service has anything to show at this place (the web app's hasHere()). The reader's own tabs, the
  /// colours of tajweed and the topics are always there; so is a service whose entries could not be read.
  Future<bool> hasHere(Project p, Level level, Place at) async {
    if (p.notes || p.player || p.topics || p.tj || (p.file == null && p.surah == null && !p.mut)) return true;
    if (p.mut) return (await mut()).by[at.ayah]?.isNotEmpty ?? false;
    final data = await entries(p, at);
    bool full(Object? e) => e is Map && (p.qiraat ? readings(e['النص']).isNotEmpty : '${e['النص'] ?? 'x'}'.trim().isNotEmpty);
    if (p.level == Level.word && level == Level.ayah) return data.keys.any((k) => k.startsWith('${at.ayah}:') && full(data[k]));
    return full(data[keyFor(level, at)]);
  }
}

/// The site's files as the app holds them: the few it carries in its bundle; the others from the site, each kept in
/// [dir] once read and read from there afterwards. A copy older than [fresh] is still shown at once, and brought up to
/// date behind for the next time. The site's data files (data/) are brought up to date behind once each time the app
/// is opened; the recitations' moments of words (timings/ and data/timings.json) are asked of the site first, once
/// each time the app is opened, and the kept copy is shown only when the site does not answer: what Fanar is given
/// reaches the app as soon as the site has it (Ahmad, 22 Dec 2026: «أريد التحديث أولا بأول»).
///
/// What colours the words of the page (the guide of stopping, the phrases that recur, the readings, the ghareeb and the
/// colours of tajweed) also comes with the app, as the site had it on the day the app was built ([seed], put there by
/// tool/seed.py), so the colours show from the first opening and with no connection (Ahmad, 24 Dec 2026: «لماذا لا
/// تكون مع النسخة التي تنزل من المتجر مباشرة؟»). A file the device has not read yet is shown from that copy at once
/// and brought from the site behind, for the next time; once kept, it is treated as any kept file.
class SiteFiles {
  SiteFiles(this.dir, {this.fresh = const Duration(days: 7), Future<String> Function(String url)? fetch, DateTime? opened, this.seed}) : opened = opened ?? DateTime.now() {
    _fetch = fetch ?? _get;
  }
  final Directory? dir;
  final Duration fresh;

  /// The copy of a file of the site that came with the app, or null when the app carries none of it.
  final Future<String?> Function(String path)? seed;

  /// The app's own bundle as [seed]: "content/tajweed/003.json" is the asset assets/seed/content~tajweed~003.json.
  static Future<String?> carried(String path) async {
    try {
      return await rootBundle.loadString('assets/seed/${path.replaceAll('/', '~')}', cache: false);
    } catch (_) {
      return null; // (not a file the app carries)
    }
  }

  /// When the app was opened: a copy kept before it is looked at again.
  final DateTime opened;
  static bool _timings(String path) => path.startsWith('timings/') || path == 'data/timings.json';
  static const bundled = {'data/projects.json', 'data/surah-intro.json', 'data/mark-gaps.json'};
  final _client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
  final _busy = <String>{};

  /// Brings a file from its address (the tests give their own).
  late final Future<String> Function(String url) _fetch;

  Future<String> read(String path) async {
    if (bundled.contains(path)) return rootBundle.loadString('assets/$path');
    final outside = path.startsWith('https://'), kept = dir == null || outside ? null : File('${dir!.path}/$path');
    if (kept != null && await kept.exists()) {
      final text = await kept.readAsString(), at = await kept.lastModified();
      if (_timings(path) && at.isBefore(opened)) {
        try {
          final now = await _fetch(site + path).timeout(const Duration(seconds: 8));
          await _keep(kept, now);
          return now;
        } catch (_) {
          return text; // (no connection, or not a file of the site's: the copy kept)
        }
      }
      if (path.startsWith('data/') ? at.isBefore(opened) : DateTime.now().difference(at) > fresh) _behind(path, kept);
      return text;
    }
    if (!outside && seed != null && !_timings(path)) {
      final first = await seed!(path);
      if (first != null) {
        if (kept != null) _behind(path, kept);
        return first;
      }
    }
    final text = await _fetch(outside ? path : site + path);
    if (kept != null) await _keep(kept, text).catchError((_) {});
    return text;
  }

  /// Brings a file from the site into its place on the device without being waited for; a failure leaves what there is.
  void _behind(String path, File kept) {
    if (!_busy.add(path)) return;
    unawaited(Future.sync(() => _fetch(site + path)).then((t) => _keep(kept, t)).catchError((_) {}).whenComplete(() => _busy.remove(path)));
  }

  /// A file of the site as it is now, not kept (a page of the 1405 print: the page itself is kept, made into the app's own).
  Future<String> fetchNow(String path) => _fetch(site + path);

  Future<String> _get(String url) async {
    final req = await _client.getUrl(Uri.parse(url)), res = await req.close().timeout(const Duration(seconds: 20));
    if (res.statusCode != 200) {
      await res.drain<void>();
      throw HttpException('${res.statusCode}', uri: Uri.parse(url));
    }
    return res.transform(utf8.decoder).join().timeout(const Duration(seconds: 40));
  }

  /// Kept whole or not at all: written beside its place first, then moved into it. Only what reads as JSON is kept.
  Future<void> _keep(File at, String text) async {
    jsonDecode(text);
    await at.parent.create(recursive: true);
    final part = File('${at.path}.part');
    await part.writeAsString(text, flush: true);
    await part.rename(at.path);
  }
}
