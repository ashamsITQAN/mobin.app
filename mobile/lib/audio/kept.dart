// «التلاوات» of «دون اتصال» (the web app's offr…): a recitation's sound, kept on the phone for listening and memorising
// with no connection. Fanar has one file a surah (a whole mushaf is 1.4 to 1.6 GB), so the reader keeps a recitation
// whole or surah by surah. Beside each folder of files is its record: for every surah kept, the file's address in
// Fanar, its size and digest, its length, and where each ayah begins and ends in it. A file is brought to a «.part»
// beside its place and moved in when it is whole; one stopped half way is carried on from where it stopped.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

String _ar(Object n) => '$n'.replaceAllMapped(RegExp(r'\d'), (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)]);

/// «سورة واحدة», «سورتان», «٧ سور», «١١٤ سورة» (the web app's offrN).
String surahsCount(int n) => n == 1 ? 'سورة واحدة' : (n == 2 ? 'سورتان' : (n <= 10 ? '${_ar(n)} سور' : '${_ar(n)} سورة'));

/// «١٫٤ غ.ب», «١٣٢ م.ب», «٨٤٩ ك.ب» (the web app's offrSize).
String soundSize(int b) => b >= 1073741824
    ? '${_ar((b / 1073741824).toStringAsFixed(b >= 10737418240 ? 0 : 1)).replaceFirst('.', '٫')} غ.ب'
    : (b >= 1048576 ? '${_ar((b / 1048576).round())} م.ب' : '${_ar((b / 1024).round() < 1 ? 1 : (b / 1024).round())} ك.ب');

/// A surah of a recitation as Fanar has it now.
class FanarTrack {
  const FanarTrack({required this.surah, required this.url, required this.size, required this.sha, required this.duration, this.at});
  final int surah;
  final String url, sha;
  final int size, duration;

  /// Where each ayah begins and ends in the file (none: Fanar has no moments for it).
  final Map<int, (int, int)>? at;

  static FanarTrack? parse(Object? r) {
    if (r is! Map<String, dynamic>) return null;
    final url = r['audio_url'], n = r['surah_number'], timings = r['ayahs_timings'];
    if (url is! String || url.isEmpty || n is! num) return null;
    return FanarTrack(
      surah: n.toInt(),
      url: url,
      size: (r['size_bytes'] as num?)?.toInt() ?? 0,
      sha: '${r['sha256'] ?? ''}',
      duration: (r['duration_ms'] as num?)?.toInt() ?? 0,
      at: timings is List && timings.isNotEmpty ? {for (final x in timings) int.parse('${x['ayah_key']}'.split(':')[1]): ((x['start_ms'] as num).toInt(), (x['end_ms'] as num).toInt())} : null,
    );
  }
}

/// A surah kept: what its file was in Fanar when it was brought.
class KeptSurah {
  const KeptSurah({required this.url, required this.size, required this.sha, required this.duration, this.at, this.own = false});
  final String url, sha;
  final int size, duration;
  final Map<int, (int, int)>? at;

  /// The ayat's moments are the app's own (Fanar has none for this recitation).
  final bool own;

  Map<String, dynamic> toJson() => {
    'url': url,
    'size': size,
    'sha': sha,
    'dur': duration,
    'at': at == null
        ? null
        : {
            for (final e in at!.entries) '${e.key}': [e.value.$1, e.value.$2],
          },
    if (own) 'own': 1,
  };

  static KeptSurah fromJson(Map<String, dynamic> j) => KeptSurah(
    url: '${j['url']}',
    size: (j['size'] as num?)?.toInt() ?? 0,
    sha: '${j['sha'] ?? ''}',
    duration: (j['dur'] as num?)?.toInt() ?? 0,
    at: j['at'] is Map ? {for (final e in (j['at'] as Map<String, dynamic>).entries) int.parse(e.key): (((e.value as List)[0] as num).toInt(), (e.value[1] as num).toInt())} : null,
    own: j['own'] == 1,
  );
}

/// A recitation with surahs on the phone.
class KeptRec {
  KeptRec(this.id, this.name, this.source, this.surahs);
  final String id, name, source;
  final Map<int, KeptSurah> surahs;

  int get bytes => surahs.values.fold(0, (x, s) => x + s.size);

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'pub': source,
    'surahs': {for (final e in surahs.entries) '${e.key}': e.value.toJson()},
  };

  static KeptRec fromJson(Map<String, dynamic> j) => KeptRec('${j['id']}', '${j['name'] ?? ''}', '${j['pub'] ?? ''}', {
    for (final e in ((j['surahs'] ?? const {}) as Map<String, dynamic>).entries) int.parse(e.key): KeptSurah.fromJson(e.value as Map<String, dynamic>),
  });
}

/// A download under way: surah [n] + 1 of [count], [got] of [need] bytes; [surahs]: the ones asked for.
class KeptJob {
  KeptJob(this.id, this.surahs, this.need);
  final String id;
  final List<int> surahs;
  final int need;
  int n = 0, got = 0, failed = 0;
  bool stopped = false, full = false;
  int get count => surahs.length;
}

/// What opens a file of Fanar's from byte [from] on: the answer's number (200: the whole file, 206: from there) and
/// its bytes.
typedef OpenSound = Future<({int status, Stream<List<int>> body})> Function(String url, int from);

class KeptRecitations extends ChangeNotifier {
  KeptRecitations(this.dir, {this.api = 'https://api.cms.itqan.dev', Future<String> Function(String url)? text, OpenSound? open, this.clock}) {
    _text = text ?? _getText;
    _open = open ?? _getSound;
  }

  /// Where the recitations are kept (none: nothing can be kept on this device).
  final Directory? dir;
  final String api;
  final int Function()? clock;
  late final Future<String> Function(String url) _text;
  late final OpenSound _open;

  bool get can => dir != null;

  /// Counts the times a surah was added to the phone or taken off it (what is played is looked for again).
  final changed = ValueNotifier<int>(0);

  /// The download under way.
  KeptJob? busy;

  final _tracks = <String, Future<List<FanarTrack>>>{};
  int _told = 0;

  static String _pad(int n) => '$n'.padLeft(3, '0');
  File sound(String id, int surah) => File('${dir!.path}/$id/${_pad(surah)}.mp3');
  File _recFile(String id) => File('${dir!.path}/$id/rec.json');

  Future<KeptRec?> rec(String id) async {
    if (dir == null) return null;
    final f = _recFile(id);
    try {
      if (!await f.exists()) return null;
      return KeptRec.fromJson(jsonDecode(await f.readAsString()) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> _save(KeptRec r) async {
    final f = _recFile(r.id);
    if (r.surahs.isEmpty) {
      final d = f.parent;
      if (await d.exists()) await d.delete(recursive: true);
      return;
    }
    await f.parent.create(recursive: true);
    final part = File('${f.path}.part');
    await part.writeAsString(jsonEncode(r), flush: true);
    await part.rename(f.path);
  }

  /// The recitations that have surahs on the phone, by name.
  Future<List<KeptRec>> all() async {
    final d = dir, out = <KeptRec>[];
    if (d == null || !await d.exists()) return out;
    await for (final e in d.list(followLinks: false)) {
      if (e is! Directory) continue;
      final r = await rec(e.uri.pathSegments.lastWhere((s) => s.isNotEmpty));
      if (r != null && r.surahs.isNotEmpty) out.add(r);
    }
    return out..sort((a, b) => a.name.compareTo(b.name));
  }

  /// A surah's kept file and its record, or nothing.
  Future<(File, KeptSurah)?> kept(String id, int surah) async {
    final m = (await rec(id))?.surahs[surah];
    if (m == null) return null;
    final f = sound(id, surah);
    return await f.exists() ? (f, m) : null;
  }

  /// A recitation's surahs as Fanar has them now.
  Future<List<FanarTrack>> tracks(String id) => _tracks[id] ??=
      () async {
        final j = jsonDecode(await _text('$api/recitations/$id/?page_size=114'));
        final list = [for (final r in (j is Map && j['results'] is List ? j['results'] as List : const [])) ?FanarTrack.parse(r)]..sort((a, b) => a.surah - b.surah);
        if (list.isEmpty) throw StateError('no tracks');
        return list;
      }().onError<Object>((e, s) {
        _tracks.remove(id);
        return Future<List<FanarTrack>>.error(e, s);
      });

  /// 0: not on the phone; 1: on it, but Fanar's file is another now; 2: on it.
  static int got(KeptRec? r, FanarTrack t) {
    final m = r?.surahs[t.surah];
    if (m == null) return 0;
    return m.url == t.url && (m.sha.isEmpty || t.sha.isEmpty || m.sha == t.sha) ? 2 : 1;
  }

  void _tell({bool now = false}) {
    final t = clock?.call() ?? DateTime.now().millisecondsSinceEpoch;
    if (!now && t - _told < 250) return;
    _told = t;
    notifyListeners();
  }

  /// Brings the surahs one after another; what was brought stays if the rest is stopped or fails. [moments]: the
  /// app's own moments of a surah's ayat, for a recitation Fanar has none for (and what keeps the words' moments).
  Future<KeptJob> pull(String id, String name, String source, List<FanarTrack> list, {Future<Map<int, (int, int)>?> Function(int surah)? moments}) async {
    final job = busy = KeptJob(id, [for (final t in list) t.surah], list.fold(0, (x, t) => x + t.size));
    final r = await rec(id) ?? KeptRec(id, name, source, {});
    _tell(now: true);
    try {
      for (final t in list) {
        if (job.stopped) break;
        final base = job.got;
        try {
          await _bring(t, sound(id, t.surah), job, base);
          if (job.stopped) break;
          var at = t.at, own = false;
          final mine = await moments?.call(t.surah).catchError((Object _) => null);
          if (at == null && mine != null) {
            at = mine;
            own = true;
          }
          r.surahs[t.surah] = KeptSurah(url: t.url, size: t.size > 0 ? t.size : job.got - base, sha: t.sha, duration: t.duration, at: at, own: own);
          await _save(r);
          changed.value++;
        } on FileSystemException catch (e) {
          if (job.stopped) break;
          if (e.osError?.errorCode == 28) {
            job.full = true; // (no room left on the phone)
            break;
          }
          job.failed++;
        } catch (_) {
          if (job.stopped) break;
          job.failed++;
        }
        job.got = base + t.size;
        job.n++;
        _tell(now: true);
      }
    } finally {
      busy = null;
      _tell(now: true);
    }
    return job;
  }

  // One file, to «.part» and then to its place; a part left from before is carried on when the server gives the rest.
  Future<void> _bring(FanarTrack t, File to, KeptJob job, int base) async {
    await to.parent.create(recursive: true);
    final part = File('${to.path}.part');
    var have = await part.exists() ? await part.length() : 0;
    if (t.size > 0 && have >= t.size) have = 0;
    final res = await _open(t.url, have);
    if (res.status != 200 && res.status != 206) {
      await res.body.drain<void>().catchError((Object _) {});
      throw HttpException('${res.status}', uri: Uri.parse(t.url));
    }
    if (res.status == 200) have = 0;
    final out = part.openWrite(mode: have > 0 ? FileMode.append : FileMode.write);
    var seen = have;
    job.got = base + seen;
    try {
      await for (final chunk in res.body) {
        if (job.stopped) break;
        out.add(chunk);
        seen += chunk.length;
        job.got = base + seen;
        _tell();
        if (seen % (4 << 20) < chunk.length) await out.flush(); // (what is written is not held in memory)
      }
    } finally {
      await out.flush().catchError((Object _) {});
      await out.close().catchError((Object _) {});
    }
    if (job.stopped) return;
    if (t.size > 0 && seen != t.size) {
      if (seen > t.size) await part.delete(); // (not the file Fanar describes: begun again the next time)
      throw const FormatException('size'); // (a file cut short on the way is not kept)
    }
    if (await to.exists()) await to.delete();
    await part.rename(to.path);
  }

  /// Stops the download under way; what came whole stays.
  void stop() {
    busy?.stopped = true;
    _tell(now: true);
  }

  /// Takes surahs of a recitation off the phone (all of them when none are named).
  Future<void> drop(String id, [Iterable<int>? surahs]) async {
    final r = await rec(id);
    if (r == null) return;
    for (final n in [...(surahs ?? r.surahs.keys)]) {
      for (final f in [sound(id, n), File('${sound(id, n).path}.part')]) {
        if (await f.exists()) await f.delete();
      }
      r.surahs.remove(n);
    }
    await _save(r);
    changed.value++;
    _tell(now: true);
  }

  static final _web = HttpClient()..connectionTimeout = const Duration(seconds: 12);

  static Future<String> _getText(String url) async {
    final req = await _web.getUrl(Uri.parse(url)), res = await req.close().timeout(const Duration(seconds: 20));
    if (res.statusCode != 200) {
      await res.drain<void>();
      throw HttpException('${res.statusCode}', uri: Uri.parse(url));
    }
    return res.transform(utf8.decoder).join().timeout(const Duration(seconds: 40));
  }

  static Future<({int status, Stream<List<int>> body})> _getSound(String url, int from) async {
    final req = await _web.getUrl(Uri.parse(url));
    if (from > 0) req.headers.set(HttpHeaders.rangeHeader, 'bytes=$from-');
    final res = await req.close().timeout(const Duration(seconds: 20));
    // (a connection that goes quiet is given up, so the reader can ask again)
    return (status: res.statusCode, body: res.timeout(const Duration(seconds: 30)));
  }
}
