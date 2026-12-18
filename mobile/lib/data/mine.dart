// What the reader makes in the mushaf, kept as the web app keeps it (its rawNotes and rawAct, under the same keys and
// in the same shape, so a backup file, the Drive copy and Quran ID mean the same in both): the notes, each under the
// name of its place ("ayah:2:7", "word:2:7:3", "surah:2", "page:3"), a note taken away left as a mark with its time
// so the taking away reaches the reader's other devices; and the colours of the tags.
import 'dart:convert';
import 'dart:ui' show Color;

import 'plans.dart';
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

class Mine {
  Mine(this.store) : _notes = _read(store, 'notes'), _act = _read(store, 'activity'), _marks = _read(store, 'marks');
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
    _marks[kind] = key == null ? {'del': true, 't': at} : {'key': key, 'page': page, 't': at};
    store.set('marks', jsonEncode(_marks));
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
    store.set('notes', jsonEncode(_notes));
  }

  /// The colour the reader gave each tag (chosen in «بياناتي»).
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

  void listened(List<int> ayat, int total, {int? now}) {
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
    lk['last'] = ayat.last;
    lk['t'] = now ?? DateTime.now().millisecondsSinceEpoch;
    if (have.length >= total) {
      lk['n'] = ((lk['n'] as num?)?.toInt() ?? 0) + 1;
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
    store.set('activity', jsonEncode(_act));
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

    final r = stretches(ayat), s = _act['s'] is Map<String, dynamic> ? _act['s'] as Map<String, dynamic> : (_act['s'] = <String, dynamic>{});
    s['$t0'] = {'t': t0, 'd': seconds, 'k': kind, 'r': r, 'w': notes, 'j': judged, 'f': flagged, 'h': hints, 'fl': flags.take(300).toList()};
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
      kh['done'] = <dynamic>[];
    } else {
      kh['done'] = stretches(all);
    }
    _act['kh'] = kh;
    store.set('activity', jsonEncode(_act));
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
    store.set('activity', jsonEncode(_act));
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
    store.set('activity', jsonEncode(_act));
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
    store.set('activity', jsonEncode(_act));
  }

  Map<String, dynamic> get sessions => _act['s'] is Map<String, dynamic> ? _act['s'] as Map<String, dynamic> : const {};

  /// The name the reader signs notes with (asked for the first time a note is about to be written).
  String get author => store.get('author', '');
  set author(String name) => store.set('author', name);
  bool get authorAsked => store.get('author-asked', '0') == '1';
  void askedAuthor() => store.set('author-asked', '1');
}
