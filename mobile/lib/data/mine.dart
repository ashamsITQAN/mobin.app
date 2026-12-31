// What the reader makes in the mushaf, kept as the web app keeps it (its rawNotes and rawAct, under the same keys and
// in the same shape, so a backup file, the Drive copy and Quran ID mean the same in both): the notes, each under the
// name of its place ("ayah:2:7", "word:2:7:3", "surah:2", "page:3"), a note taken away left as a mark with its time
// so the taking away reaches the reader's other devices; and the colours of the tags.
import 'dart:convert';
import 'dart:ui' show Color, VoidCallback;

import 'plans.dart';
import 'stats.dart';
import 'store.dart';

/// The colours a note or a tag can be highlighted in, with their names (the web app's NOTE_COLS).
const noteColours = [('#f2c200', 'أصفر'), ('#3fae5a', 'أخضر'), ('#3b8fe0', 'أزرق'), ('#e0569b', 'وردي'), ('#f08a24', 'برتقالي'), ('#9a6be0', 'بنفسجي')];

/// The colour of a note that has none of its own and no tag with one.
const noteYellow = '#f2c200';

/// "#3fae5a" as a colour.
Color? colourOf(String? hex) {
  final m = hex == null ? null : RegExp(r'^#([0-9a-fA-F]{6})$').firstMatch(hex);
  return m == null ? null : Color(0xFF000000 | int.parse(m[1]!, radix: 16));
}

/// The place the reader reached, and the places he was at before (the web app's moveOn; Ahmad, 29 Dec 2026: a surah
/// started from its beginning by mistake took the place he had reached). A session that began at [start] (and was to
/// end at [end], when that is known) has gone as far as [last]. The first time it is counted ([begun]), the place it
/// leaves is kept in `prev` (the ayah to go on from; the newest first, two at most), when that session had been cut
/// short and this one does not simply go on from it (a stray of three ayat or fewer after a kept place is no place).
/// Going back to a place, or a few ayat before it, lets it go with what came after it, and so does passing over it. The
/// ayat are counted from 0 in the whole mushaf.
Map<String, dynamic> moveOn(Map<String, dynamic> was, int start, int last, {required bool begun, int? end, required int Function(int g) surahEnd}) {
  var prev = placesBefore(was);
  if (begun) {
    final back = prev.indexWhere((g) => start <= g && g - start <= 5), w = (was['last'] as num?)?.toInt() ?? -1, from = (was['start'] as num?)?.toInt();
    if (back >= 0) {
      prev = prev.sublist(back + 1);
    } else if (w >= 0 && start != w && start != w + 1 && w < ((was['end'] as num?)?.toInt() ?? surahEnd(w)) && !(prev.isNotEmpty && from != null && w - from < 3)) {
      prev = [w + 1, ...prev.where((g) => g != w + 1)];
    }
  }
  return {'last': last, 'start': start, 'end': end, 'prev': prev.where((g) => g < start || g > last + 1).take(2).toList()};
}

/// The places kept in `prev` (see [moveOn]).
List<int> placesBefore(Map<String, dynamic> at) => [
  for (final g in at['prev'] is List ? at['prev'] as List : const [])
    if (g is num) g.toInt(),
];

/// Recitation keeps its sessions: its places before are found by going over the latest of them ([kind] "h": the words
/// hidden; "r": in sight). [sessions] come newest first.
List<int> recitedBefore(List<Map<String, dynamic>> sessions, String kind, int Function(int g) surahEnd) {
  var at = <String, dynamic>{'last': -1};
  final of = [for (final x in sessions) if (x['k'] == kind && x['r'] is List && (x['r'] as List).isNotEmpty) x].take(60).toList();
  for (final x in of.reversed) {
    final r = x['r'] as List;
    at = moveOn(at, ((r.first as List)[0] as num).toInt(), ((r.last as List)[1] as num).toInt(), begun: true, surahEnd: surahEnd);
  }
  return placesBefore(at);
}

/// An ayah mark that is moved to [key] on [page]: reading on moves it a little forward; one that goes back, or more than
/// two juz ahead, leaves its place behind it (the web app's markPrev).
Map<String, dynamic>? markPrev(Map<String, dynamic>? old, String key, int page) {
  if (old == null || old['del'] == true || old['key'] is! String) return null;
  int at(String k) {
    final p = k.split(':');
    return int.parse(p[0]) * 1000 + int.parse(p[1]);
  }

  int pageOf(Map<dynamic, dynamic> a) => (a['page'] as num?)?.toInt() ?? 0;
  bool on(Map<dynamic, dynamic> a) => at(key) >= at(a['key'] as String) && page - pageOf(a) <= 40;
  final prev = old['prev'];
  if (prev is Map && on(prev)) return null;
  if (on(old)) return prev is Map ? Map<String, dynamic>.from(prev) : null;
  return pageOf(old) >= 603 ? null : {'key': old['key'], 'page': old['page']};
}

class Mine {
  Mine(this.store)
    : _notes = _read(store, 'notes'),
      // (with the web app's own start: no sittings, and a khatma not begun)
      _act = {
        's': <String, dynamic>{},
        'kh': <String, dynamic>{'n': 0, 'done': <dynamic>[], 'last': -1, 't': 0},
        ..._read(store, 'activity'),
      },
      _marks = _read(store, 'marks');
  final Store store;
  final Map<String, dynamic> _notes, _act, _marks;

  /// The kinds of the reader's marks, each one place only (the web app's KINDS): its name, its letter, its word.
  static const markKinds = [('hifz', 'ح', 'الحفظ'), ('read', 'ق', 'القراءة'), ('rev', 'م', 'المراجعة')];

  /// The marks there are now ("hifz", "read", "rev", and "page", the page's own ribbon): each {key: "2:7", page, t}.
  Map<String, Map<String, dynamic>> get marks => {
    for (final e in _marks.entries)
      if (e.value case final Map<String, dynamic> v when v['del'] != true && v['key'] is String) e.key: v,
  };

  /// Puts the mark of [kind] on the ayah [key] of [page], moving it from where it was, or ([key] null) takes it away;
  /// a mark taken away is kept as such with its time, so that the taking away reaches the reader's other copies.
  void setMark(String kind, {String? key, int? page, int? now}) {
    final at = now ?? DateTime.now().millisecondsSinceEpoch;
    final prev = key == null || kind == 'page' ? null : markPrev(_marks[kind], key, page ?? 0);
    _marks[kind] = key == null ? {'del': true, 't': at} : {'key': key, 'page': page, 'prev': ?prev, 't': at};
    _save('marks');
  }

  /// Told after every change the reader makes (the copies elsewhere follow: Drive, Quran.com), not after one that came
  /// from them.
  final List<VoidCallback> listeners = [];
  bool _quiet = false;

  void _save(String key) {
    store.set(key, jsonEncode(switch (key) {
      'marks' => _marks,
      'notes' => _notes,
      _ => _act,
    }));
    if (_quiet) return;
    for (final f in [...listeners]) {
      f();
    }
  }

  /// Saves what another copy brought, without telling the copies (saveMine(true)).
  void savedFrom() {
    _quiet = true;
    try {
      _save('marks');
      _save('notes');
      _save('activity');
    } finally {
      _quiet = false;
    }
  }

  /// The raw marks (each kind's place, or its taking away with its time), for a copy elsewhere.
  Map<String, dynamic> get rawMarks => _marks;

  /// Puts a mark as another copy had it ({key, page, t} or {del, t}), without telling the copies.
  void takeMark(String kind, Map<String, dynamic> v) {
    _marks[kind] = v;
    savedFrom();
  }

  /// The whole of what the reader made, as the web app's backup file and Drive copy hold it (exportObj).
  Map<String, dynamic> exportObj({DateTime? now}) => {
    'app': 'iqra-quran-app',
    'version': 1,
    'exported': (now ?? DateTime.now()).toUtc().toIso8601String(),
    'marks': _marks,
    'notes': _notes,
    'activity': _act,
    'prefs': store.prefsOut(),
  };

  /// The same, without the time it was made: what the Drive copy is compared by.
  String sameAs(Map<String, dynamic> d) =>
      jsonEncode([d['marks'], d['notes'], d['activity'], (d['prefs'] is Map ? d['prefs']['hzsets'] : null) ?? '[]']);
  String get sameHere => jsonEncode([_marks, _notes, _act, store.get('hzsets', '[]')]);

  /// Takes in another copy (a backup file, or the Drive copy): the newer of each item wins (mergeMine). Returns how many
  /// changed here, and how many of them were settings (taken only from a file the reader chose). Throws a
  /// [FormatException] when [d] is not such a copy. Nothing is saved: call [savedFrom] (or save yourself).
  ({int n, int prefs}) merge(Object? d, {bool fromFile = false}) {
    var n = 0, prefs = 0;
    if (d is Map<String, dynamic> && d['prefs'] is Map<String, dynamic>) {
      final pr = d['prefs'] as Map<String, dynamic>;
      // the named sets of memorisation settings are joined by name, from a file or from Drive alike
      try {
        final theirs = jsonDecode(pr['hzsets'] is String ? pr['hzsets'] as String : '[]') as List;
        final mine = jsonDecode(store.get('hzsets', '[]')) as List;
        var ch = false;
        for (final x in theirs) {
          if (x is Map && x['name'] != null && !mine.any((y) => y is Map && y['name'] == x['name'])) {
            mine.add(x);
            ch = true;
          }
        }
        if (ch) {
          store.set('hzsets', jsonEncode(mine));
          n += 1;
        }
      } catch (_) {}
      // the other settings are taken only from a file the reader chose to restore (each device keeps its own look otherwise)
      if (fromFile) {
        for (final e in pr.entries) {
          if (e.key != 'hzsets' && !Store.skip.hasMatch(e.key) && e.value is String && store.raw(e.key) != e.value) {
            store.set(e.key, e.value as String);
            prefs += 1;
          }
        }
        n += prefs;
      }
    }
    if (d is! Map<String, dynamic> || d['notes'] is! Map || d['marks'] is! Map) throw const FormatException('shape');
    int num0(Object? x) => x is num ? x.toInt() : 0;
    for (final e in (d['notes'] as Map).entries) {
      final v = e.value;
      if (v is Map<String, dynamic> && (v['del'] == true || v['t'] is String) && num0(v['u']) > num0((_notes[e.key] as Map?)?['u'])) {
        _notes[e.key as String] = v;
        n += 1;
      }
    }
    for (final e in (d['marks'] as Map).entries) {
      final v = e.value, k = e.key as String;
      if (v is Map<String, dynamic> &&
          (v['del'] == true || v['key'] != null) &&
          (k == 'page' || markKinds.any((x) => x.$1 == k)) &&
          num0(v['t']) > num0((_marks[k] as Map?)?['t'])) {
        _marks[k] = v;
        n += 1;
      }
    }
    // my activity: sessions are joined (a removed one stays removed); the khatma kept is the one touched last
    final a = d['activity'];
    if (a is Map<String, dynamic>) {
      final mineS = _act['s'] is Map<String, dynamic> ? _act['s'] as Map<String, dynamic> : (_act['s'] = <String, dynamic>{});
      if (a['s'] is Map) {
        for (final e in (a['s'] as Map).entries) {
          final v = e.value, here = mineS[e.key];
          if (v is Map && (here == null || (v['del'] == true && (here as Map)['del'] != true))) {
            mineS[e.key as String] = v;
            n += 1;
          }
        }
      }
      int t(Object? m) => m is Map ? num0(m['t']) : 0;
      if (a['kh'] is Map && t(a['kh']) > t(_act['kh'])) {
        _act['kh'] = a['kh'];
        n += 1;
      }
      if (a['lk'] is Map && t(a['lk']) > t(_act['lk'])) {
        _act['lk'] = a['lk'];
        n += 1;
      }
      if (num0(a['tgt']) > num0(_act['tgt'])) {
        _act['tagc'] = a['tagc'] ?? <String, dynamic>{};
        _act['tgt'] = a['tgt'];
        n += 1;
      }
      if (num0(a['pt']) > num0(_act['pt'])) {
        _act['plans'] = a['plans'] ?? <dynamic>[];
        _act['rn'] = a['rn'] ?? 0;
        _act['pt'] = a['pt'];
        n += 1;
      }
      if (num0(a['gt']) > num0(_act['gt'])) {
        _act['goals'] = a['goals'] ?? <dynamic>[];
        _act['gd'] = a['gd'] ?? <String, dynamic>{};
        _act['gt'] = a['gt'];
        n += 1;
      }
    }
    return (n: n, prefs: prefs);
  }

  static Map<String, dynamic> _read(Store store, String key) {
    try {
      final j = jsonDecode(store.get(key, '{}'));
      return j is Map<String, dynamic> ? j : {};
    } catch (_) {
      return {};
    }
  }

  /// The notes there are now: every one kept that was not taken away.
  Map<String, Map<String, dynamic>> get notes => {
    for (final e in _notes.entries)
      if (e.value case final Map<String, dynamic> v when v['del'] != true && v['t'] is String) e.key: v,
  };

  Map<String, dynamic>? note(String id) => switch (_notes[id]) {
    final Map<String, dynamic> v when v['del'] != true && v['t'] is String => v,
    _ => null,
  };

  /// Keeps a note under its place's name with the time of this change (and of its first writing), or takes it away.
  void setNote(String id, Map<String, dynamic>? v, {int? now}) {
    final at = now ?? DateTime.now().millisecondsSinceEpoch, old = note(id);
    _notes[id] = v == null ? {'del': true, 'u': at} : {...v, 'u': at, 'c': old?['c'] ?? old?['u'] ?? at};
    _save('notes');
  }

  /// Gives [tag] a colour ("#3fae5a"), or none; the set of colours is the one touched last among the reader's copies.
  void setTagColour(String tag, String? hex, {int? now}) {
    final m = _act['tagc'] is Map<String, dynamic> ? _act['tagc'] as Map<String, dynamic> : (_act['tagc'] = <String, dynamic>{});
    if (hex == null) {
      m.remove(tag);
    } else {
      m[tag] = hex;
    }
    _act['tgt'] = now ?? DateTime.now().millisecondsSinceEpoch;
    _save('activity');
  }

  /// The colour the reader gave each tag (chosen in «مساحتي» ← «تعليقاتي»).
  Map<String, String> get tagColours => switch (_act['tagc']) {
    final Map<String, dynamic> m => {
      for (final e in m.entries)
        if (e.value is String) e.key: e.value as String,
    },
    _ => const {},
  };

  /// A note is highlighted in its own colour; else in the colour of the first of its tags that has one; else in yellow.
  String colourOfNote(Map<String, dynamic> v) {
    if (v['col'] case final String c when c.isNotEmpty) return c;
    final tags = tagColours;
    for (final t in tagsOf(v)) {
      if (tags[t] case final c?) return c;
    }
    return noteYellow;
  }

  static List<String> tagsOf(Map<String, dynamic>? v) => [
    if (v?['tags'] case final List l)
      for (final t in l)
        if (t is String) t,
  ];

  /// Every tag in use, the most used first.
  List<String> get allTags {
    final count = <String, int>{};
    for (final v in notes.values) {
      for (final t in tagsOf(v)) {
        count[t] = (count[t] ?? 0) + 1;
      }
    }
    return count.keys.toList()..sort((a, b) => count[b] != count[a] ? count[b]! - count[a]! : a.compareTo(b));
  }

  /// What the page shades for the notes, by each note's place: an ayah, a word, a surah's banner, a page's number.
  Map<String, Color> get noted {
    final out = <String, Color>{};
    notes.forEach((id, v) {
      final c = colourOf(colourOfNote(v));
      if (c == null) return;
      final at = switch (id.split(':')) {
        ['surah', final s, ...] => 'surah:${v['surah'] ?? s}',
        ['page', final p, ...] => 'page:${v['page'] ?? p}',
        _ => id,
      };
      out[at] = c;
    });
    return out;
  }

  /// The listening khatma (the web app's `activity.lk`): the ayat heard in «استماع», each by its place in the whole
  /// mushaf counted from 0, kept as stretches; [last] is the one heard last, and when every ayah of the mushaf
  /// ([total]) has been heard the count of khatmas goes up by one and the stretches start again.
  Map<String, dynamic> get listening => switch (_act['lk']) {
    final Map<String, dynamic> m => m,
    _ => {'n': 0, 'done': <dynamic>[], 'last': -1, 't': 0},
  };

  /// [from] and [to]: what the session was to play, when it is the first time it is counted ([begun]) the place it
  /// leaves is kept (see [moveOn]; [surahEnd]: the last ayah of an ayah's surah).
  void listened(List<int> ayat, int total, {int? now, int? from, int? to, bool begun = false, int Function(int g)? surahEnd}) {
    if (ayat.isEmpty) return;
    final lk = {...listening}, have = <int>{};
    for (final r in lk['done'] is List ? lk['done'] as List : const []) {
      if (r is List && r.length == 2 && r[0] is num && r[1] is num) {
        for (var g = (r[0] as num).toInt(); g <= (r[1] as num).toInt(); g++) {
          have.add(g);
        }
      }
    }
    have.addAll(ayat);
    if (from != null && surahEnd != null) {
      lk.addAll(moveOn(lk, from, ayat.last, begun: begun, end: to, surahEnd: surahEnd));
    } else {
      lk['last'] = ayat.last;
    }
    lk['t'] = now ?? DateTime.now().millisecondsSinceEpoch;
    if (have.length >= total) {
      lk['n'] = ((lk['n'] as num?)?.toInt() ?? 0) + 1;
      if (planOf('listen') == null) stats?.khatma('listen'); // (a plan counts its own end)
      lk['done'] = <dynamic>[];
    } else {
      final sorted = have.toList()..sort(), out = <List<int>>[];
      for (final g in sorted) {
        if (out.isNotEmpty && g <= out.last[1] + 1) {
          out.last[1] = g;
        } else {
          out.add([g, g]);
        }
      }
      lk['done'] = out;
    }
    _act['lk'] = lk;
    _save('activity');
  }

  /// One sitting of recitation in which at least one whole ayah was read (the web app's actSave, `activity.s` and
  /// `activity.kh`): when it began ([t0]) and how long it lasted, with the words hidden ("h") or in sight ("r"), the
  /// ayat read whole ([ayat], each by its place in the mushaf counted from 0) as stretches, how many times the reader
  /// was told the reading had left its place, how many ayat were looked over and how many prompts were shown, the
  /// words given to look at again and why: [word, kind, what the ayah has, what was heard, the word as written].
  void session({
    required int t0,
    required int seconds,
    required String kind,
    required Set<int> ayat,
    required int total,
    int notes = 0,
    int judged = 0,
    int hints = 0,
    List<String> flagged = const [],
    List<List<String>> flags = const [],
    int? now,
  }) {
    if (ayat.isEmpty) return;
    List<List<int>> stretches(Iterable<int> of) {
      final sorted = of.toList()..sort(), out = <List<int>>[];
      for (final g in sorted) {
        if (out.isNotEmpty && g <= out.last[1] + 1) {
          out.last[1] = g;
        } else {
          out.add([g, g]);
        }
      }
      return out;
    }

    // khatmas recited from memory without a plan: as many as the ayah recited fewest times (the web's hifzKhatmas)
    int byHeart() {
      final t = List<int>.filled(total, 0);
      for (final x in _act['s'] is Map ? (_act['s'] as Map).values : const <dynamic>[]) {
        if (x is! Map || x['k'] != 'h' || x['r'] is! List) continue;
        for (final y in x['r'] as List) {
          if (y is! List || y.length != 2 || y[0] is! num || y[1] is! num) continue;
          for (var g = (y[0] as num).toInt(); g <= (y[1] as num).toInt() && g < total; g++) {
            t[g]++;
          }
        }
      }
      return t.fold(1 << 30, (m, v) => v < m ? v : m);
    }

    final heart = kind == 'h' && planOf('hifz') == null, h0 = heart ? byHeart() : 0;
    final r = stretches(ayat), s = _act['s'] is Map<String, dynamic> ? _act['s'] as Map<String, dynamic> : (_act['s'] = <String, dynamic>{});
    s['$t0'] = {'t': t0, 'd': seconds, 'k': kind, 'r': r, 'w': notes, 'j': judged, 'f': flagged, 'h': hints, 'fl': flags.take(300).toList()};
    final hDone = heart && byHeart() > h0;
    if (hDone) stats?.khatma('hifz');
    final kh = _act['kh'] is Map<String, dynamic> ? {...(_act['kh'] as Map<String, dynamic>)} : <String, dynamic>{'n': 0, 'done': <dynamic>[], 'last': -1, 't': 0}, all = <int>{...ayat};
    for (final x in kh['done'] is List ? kh['done'] as List : const []) {
      if (x is List && x.length == 2 && x[0] is num && x[1] is num) {
        for (var g = (x[0] as num).toInt(); g <= (x[1] as num).toInt(); g++) {
          all.add(g);
        }
      }
    }
    kh['last'] = r.last[1];
    kh['t'] = now ?? DateTime.now().millisecondsSinceEpoch;
    if (all.length >= total) {
      kh['n'] = ((kh['n'] as num?)?.toInt() ?? 0) + 1;
      if (!hDone && planOf('voice') == null && planOf('hifz') == null) stats?.khatma('voice');
      kh['done'] = <dynamic>[];
    } else {
      kh['done'] = stretches(all);
    }
    _act['kh'] = kh;
    _save('activity');
  }

  // ---------- plans and goals (rawAct.plans, rawAct.goals, rawAct.gd) ----------

  /// The reader's plans, one of each kind at most (the maps themselves: change them, then [plansChanged]).
  List<Map<String, dynamic>> get plans {
    if (_act['plans'] is! List) _act['plans'] = <dynamic>[];
    return [
      for (final p in _act['plans'] as List)
        if (p is Map<String, dynamic>) p,
    ];
  }

  Map<String, dynamic>? planOf(String kind) {
    for (final p in plans) {
      if (p['kind'] == kind) return p;
    }
    return null;
  }

  /// Kept, with the time of the change (the web app's planTouch: `pt`).
  void plansChanged({int? now}) {
    _act['pt'] = now ?? DateTime.now().millisecondsSinceEpoch;
    _save('activity');
  }

  /// A new plan, in the place of one of its kind.
  void addPlan(Map<String, dynamic> pl, {int? now}) {
    _act['plans'] = [...plans.where((p) => p['kind'] != pl['kind']), pl];
    plansChanged(now: now);
  }

  void deletePlan(Map<String, dynamic> pl, {int? now}) {
    _act['plans'] = [...plans.where((p) => !identical(p, pl))];
    plansChanged(now: now);
  }

  /// A wird said done or not done. When the khatma is complete it is counted, and the next begins tomorrow on the same
  /// division: then the words to say.
  String? planMark(Map<String, dynamic> pl, int i, bool done, {int? now}) {
    final at = now ?? DateTime.now().millisecondsSinceEpoch, d = planDone(pl);
    String? said;
    if (done) {
      d['$i'] = at;
    } else {
      d.remove('$i');
    }
    if (done && planCur(pl) < 0) {
      pl['n'] = ((pl['n'] as num?)?.toInt() ?? 0) + 1;
      stats?.khatma('${pl['kind']}');
      if (pl['kind'] == 'read') _act['rn'] = ((_act['rn'] as num?)?.toInt() ?? 0) + 1;
      pl['done'] = <String, dynamic>{};
      pl['start'] = dayOf(at) + day;
      said = 'تمّت الختمة. تقبّل الله منك، والختمة التالية تبدأ غدًا.';
    }
    plansChanged(now: at);
    return said;
  }

  /// A sitting of recitation counted towards the wird of the recorded khatma (words shown, [k] "r") or of revision
  /// (hidden, "h"): the wird is done once every ayah of it was read, in one sitting or more. The words to say, if any.
  List<String> planAuto(String k, List<List<int>> read, {int? now}) {
    final said = <String>[];
    for (final pl in plans) {
      if (!((pl['kind'] == 'voice' && k == 'r') || (pl['kind'] == 'rev' && k == 'h'))) continue;
      final i = planCur(pl);
      if (i < 0) continue;
      final seg = planSegsOf(pl)[i], a = seg[0], b = seg[1];
      if (pl['gi'] != i) {
        pl['gi'] = i;
        pl['got'] = <dynamic>[];
      }
      final have = <int>{
        for (final r in pl['got'] is List ? pl['got'] as List : const [])
          if (r is List && r.length == 2)
            for (var g = (r[0] as num).toInt(); g <= (r[1] as num).toInt(); g++) g,
      };
      final had = have.length;
      for (final r in read) {
        for (var g = r[0] > a ? r[0] : a; g <= (r[1] < b ? r[1] : b); g++) {
          have.add(g);
        }
      }
      if (have.length == had) continue;
      if (have.length >= b - a + 1) {
        pl['got'] = <dynamic>[];
        pl['gi'] = null;
        said.add(pl['kind'] == 'rev' ? 'تمّ ورد المراجعة ✓' : 'تمّ ورد الختمة الصوتية ✓');
        final done = planMark(pl, i, true, now: now);
        if (done != null) said.add(done);
      } else {
        pl['got'] = stretchesOf(have);
        plansChanged(now: now);
      }
    }
    return said;
  }

  /// The reader's goals (the maps themselves).
  List<Map<String, dynamic>> get goals {
    if (_act['goals'] is! List) _act['goals'] = <dynamic>[];
    return [
      for (final g in _act['goals'] as List)
        if (g is Map<String, dynamic>) g,
    ];
  }

  void _goalsChanged(int at) {
    _act['gt'] = at;
    _save('activity');
  }

  void addGoal(Map<String, dynamic> gl, {int? now}) {
    final at = now ?? DateTime.now().millisecondsSinceEpoch;
    _act['goals'] = [
      ...goals,
      {'id': 'g${at.toRadixString(36)}', ...gl},
    ];
    _goalsChanged(at);
  }

  void deleteGoal(String id, {int? now}) {
    _act['goals'] = [...goals.where((g) => g['id'] != id)];
    _goalsChanged(now ?? DateTime.now().millisecondsSinceEpoch);
  }

  /// A goal the reader ticks: done today (this week, this month), or not.
  void tickGoal(String id, bool done, {int? now}) {
    final at = now ?? DateTime.now().millisecondsSinceEpoch;
    final gd = _act['gd'] is Map<String, dynamic> ? _act['gd'] as Map<String, dynamic> : (_act['gd'] = <String, dynamic>{});
    if (done) {
      gd[id] = at;
    } else {
      gd.remove(id);
    }
    _goalsChanged(at);
  }

  /// The whole of what is kept of the reader's going through the Quran (the web app's rawAct), to read only.
  Map<String, dynamic> get activity => _act;

  /// The sittings of recitation kept, by the moment each began.
  /// A sitting taken away from «الجلسات» (kept as taken away, so that a sync does not bring it back).
  void deleteSession(int t) {
    if (_act['s'] is! Map<String, dynamic>) return;
    (_act['s'] as Map<String, dynamic>)['$t'] = {'del': true, 't': t};
    _save('activity');
  }

  Map<String, dynamic> get sessions => _act['s'] is Map<String, dynamic> ? _act['s'] as Map<String, dynamic> : const {};

  /// The name the reader signs notes with (asked for the first time a note is about to be written).
  String get author => store.get('author', '');
  set author(String name) => store.set('author', name);
  bool get authorAsked => store.get('author-asked', '0') == '1';
  void askedAuthor() => store.set('author-asked', '1');
}
