// «دون اتصال» (the web app's offline packs): the reader chooses what to keep for use without a connection (the mushaf's
// index and search, a tafsir…), and its files are kept on the phone where the app reads the site's files from.
// data/offline.json lists every file with a short hash: on each start with a connection the packs on the phone are
// compared with it and only what changed at the source is fetched again. The pages of the current print are in the app
// itself; those of the 1405 print are kept made into the app's own page files.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../mushaf/svg_pages.dart';
import 'projects.dart';

/// What the reader sees: one row, of one or more of the list's packs.
class OfflineUnit {
  const OfflineUnit(this.id, this.name, this.packs, this.bytes, {this.part = 100});

  /// How much of a Surah site's service has come from its source, in a hundred.
  final int part;
  final String id, name;
  final List<String> packs;
  final int bytes;
}

class Offline extends ChangeNotifier {
  Offline(this.dir, this.fetch, {this.apart = true, this.clock});

  /// Where the site's files are kept (the app reads them from there first).
  final Directory? dir;
  final Future<String> Function(String path) fetch;
  final bool apart;
  final int Function()? clock;

  /// The rows being downloaded: how many of how many files.
  final busy = <String, (int, int)>{};

  bool get can => dir != null;
  bool _syncing = false;

  Future<Map<String, dynamic>> list() async => jsonDecode(await fetch('data/offline.json?t=${clock?.call() ?? DateTime.now().millisecondsSinceEpoch}')) as Map<String, dynamic>;

  static Map<String, dynamic> _packs(Map<String, dynamic> list) => list['packs'] as Map<String, dynamic>;
  static Map<String, dynamic> _files(Map<String, dynamic> list, String k) => (_packs(list)[k] as Map<String, dynamic>)['files'] as Map<String, dynamic>;

  File _stateFile(String k) => File('${dir!.path}/__state/$k.json');

  /// What of a pack is on the phone: each file and its hash (none: not kept).
  Future<Map<String, String>?> state(String k) async {
    final f = _stateFile(k);
    if (dir == null || !await f.exists()) return null;
    try {
      return ((jsonDecode(await f.readAsString()) as Map<String, dynamic>)['files'] as Map<String, dynamic>).cast<String, String>();
    } catch (_) {
      return null;
    }
  }

  Future<void> _save(String k, Map<String, String> files) async {
    final f = _stateFile(k);
    await f.parent.create(recursive: true);
    await f.writeAsString(jsonEncode({'files': files}));
  }

  /// The rows: the indexes and the search, the pages of the 1405 print (the 1439 print's are in the app), then each service that has files ([have]: how much of a Surah site's
  /// service the site holds, as data/surah-site.json says).
  List<OfflineUnit> units(Map<String, dynamic> list, Projects projects, {String? Function(String surah)? have}) {
    final packs = _packs(list), seen = <String>{};
    final out = <(String, String, List<String>, int)>[
      if (packs.containsKey('mushaf-1405')) ('print-1405', 'صفحات طبعة ١٤٠٥', ['mushaf-1405'], 100),
      if (packs.containsKey('core')) ('mushaf', 'الفهارس والبحث', ['core'], 100),
    ];
    for (final p in projects.all) {
      final d = dirOf(p);
      if (d == null || seen.contains(d) || !packs.containsKey(d)) continue;
      seen.add(d);
      final h = p.surah == null ? null : have?.call(p.surah!);
      final part = h == null || h.isEmpty ? 100 : ('1'.allMatches(h).length / h.length * 100).floor();
      // (with the tajweed colours, the printed mushafs' ways of colouring)
      out.add((d, p.tj ? 'ألوان التجويد' : p.name, [d, if (d == 'tajweed' && packs.containsKey('tajweed-schemes')) 'tajweed-schemes'], part));
    }
    return [
      for (final (id, name, ps, part) in out)
        OfflineUnit(id, name, ps, ps.fold(0, (t, k) => t + _files(list, k).entries.fold(0, (x, e) => x + ((e.value as List)[1] as num).toInt() ~/ (e.key.endsWith('.svg') ? 4 : 1))), part: part),
    ];
  }

  /// The pack a service's text is in (none: it needs none of its own).
  static String? dirOf(Project p) {
    final m = RegExp(r'^content/([^/]+)/\{page\}\.json$').firstMatch(p.file ?? '');
    return m != null ? m[1]! : (p.surah != null ? 'surah-${p.surah}' : (p.tj ? 'tajweed' : null));
  }

  // the rows whose download the reader stopped: what has come stays
  final _halt = <String>{};
  void stop(String id) => _halt.add(id);

  /// How many files of a row kept on the phone differ from the list (0: in step); null: not kept.
  Future<int?> stale(Map<String, dynamic> list, OfflineUnit u) async {
    var n = 0;
    for (final k in u.packs) {
      final s = await state(k);
      if (s == null) return null;
      n += _files(list, k).entries.where((e) => s[e.key] != (e.value as List)[0]).length;
    }
    return n;
  }

  /// Whether any pack of a row is (partly) on the phone.
  Future<bool> some(OfflineUnit u) async {
    for (final k in u.packs) {
      if (await state(k) != null) return true;
    }
    return false;
  }

  // a file of the site where the app reads it from: a page of the 1405 print made into the app's own page file
  Future<void> _put(String path, String hash) async {
    final text = await fetch('$path?h=$hash');
    if (path.endsWith('.svg')) {
      final bytes = apart ? await mbnApart(text) : mbnOf(text); // (handed over from where only the text is in reach)
      await _write(File('${dir!.path}/${path.replaceFirst(RegExp(r'\.svg$'), '.mbn')}'), bytes);
    } else {
      jsonDecode(text); // (only what reads as JSON is kept)
      await _write(File('${dir!.path}/$path'), utf8.encode(text));
    }
  }

  static Future<void> _write(File at, List<int> bytes) async {
    await at.parent.create(recursive: true);
    final part = File('${at.path}.part');
    await part.writeAsBytes(bytes, flush: true);
    await part.rename(at.path);
  }

  Future<void> _drop(String path) async {
    final f = File('${dir!.path}/${path.replaceFirst(RegExp(r'\.svg$'), '.mbn')}');
    if (await f.exists()) await f.delete();
  }

  /// Brings a row's packs in step with the list.
  Future<({int total, int failed})> pull(Map<String, dynamic> list, OfflineUnit u) async {
    if (dir == null) return (total: 0, failed: 1);
    final jobs = <(String, String, Map<String, String>)>[], states = <String, Map<String, String>>{};
    for (final k in u.packs) {
      final want = _files(list, k), have = states[k] = {...?await state(k)};
      for (final f in [...have.keys]) {
        if (!want.containsKey(f)) {
          await _drop(f);
          have.remove(f);
        }
      }
      for (final e in want.entries) {
        if (have[e.key] != (e.value as List)[0]) jobs.add((e.key, '${e.value[0]}', have));
      }
    }
    final total = jobs.length;
    if (total == 0) {
      for (final k in u.packs) {
        await _save(k, states[k]!);
      }
      return (total: 0, failed: 0);
    }
    var next = 0, done = 0, failed = 0;
    _halt.remove(u.id);
    busy[u.id] = (0, total);
    notifyListeners();
    Future<void> worker() async {
      while (next < jobs.length && !_halt.contains(u.id)) {
        final (f, h, have) = jobs[next++];
        try {
          await _put(f, h);
          have[f] = h;
        } catch (_) {
          failed++;
        }
        done++;
        busy[u.id] = (done, total);
        if (done % 40 == 0) {
          for (final k in u.packs) {
            await _save(k, states[k]!);
          }
        }
        if (done % 5 == 0 || done == total) notifyListeners();
      }
    }

    try {
      await Future.wait([for (var i = 0; i < 5; i++) worker()]);
      for (final k in u.packs) {
        await _save(k, states[k]!);
      }
    } finally {
      busy.remove(u.id);
      notifyListeners();
    }
    return (total: total, failed: failed);
  }

  /// Takes a row's files off the phone.
  Future<void> remove(OfflineUnit u) async {
    for (final k in u.packs) {
      for (final f in (await state(k))?.keys ?? const <String>[]) {
        await _drop(f);
      }
      final s = _stateFile(k);
      if (await s.exists()) await s.delete();
    }
    notifyListeners();
  }

  /// On start with a connection: what is kept is brought up to date with its sources, quietly.
  Future<void> sync(Projects projects, {String? Function(String surah)? have}) async {
    if (_syncing || dir == null || !await Directory('${dir!.path}/__state').exists()) return;
    _syncing = true;
    try {
      final l = await list();
      for (final u in units(l, projects, have: have)) {
        if (busy.containsKey(u.id)) continue;
        if (await stale(l, u) != null) await pull(l, u);
      }
    } catch (_) {
    } finally {
      _syncing = false;
    }
  }

  /// What the app keeps on the phone, in bytes.
  Future<int> used() async {
    final root = dir?.parent;
    if (root == null || !await root.exists()) return 0;
    var n = 0;
    await for (final f in root.list(recursive: true, followLinks: false)) {
      if (f is File) n += await f.length().catchError((Object _) => 0);
    }
    return n;
  }
}

String _ar(Object n) => '$n'.replaceAllMapped(RegExp(r'\d'), (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)]);

/// «نحو ١٥٠ م.ب», «٣ ك.ب» (the web app's mb()).
String offSize(int b) => b >= 1048576 ? '${_ar((b / 1048576).round())} م.ب' : '${_ar((b / 1024).round() < 1 ? 1 : (b / 1024).round())} ك.ب';
