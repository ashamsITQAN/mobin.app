// The recitation heard in the app: listening to an ayah, a page or a surah, and the memorising session (the web
// app's startSession, act, playSeg, tick, togglePlay, jumpStep and stopSession, in public/index.html). The method of
// a memorising session is the Tikrar component's (tikrar.dart); this file finds the session's passages in the
// recitation's moments, plays them, says what the player's bar shows and what the page lights as the reciter goes.
//
// Nothing here knows how sound is made: it speaks to an [AudioOut], the phone's player in the app and a clock in
// the tests.
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../data/meta.dart';
import '../data/mine.dart';
import '../data/store.dart';
import '../ui/colors.dart' show ar;
import 'recitations.dart';
import 'tikrar.dart';

/// What plays a file of a recitation.
abstract class AudioOut {
  /// The file open now.
  String? get url;

  /// Opens a file; done once its length is known.
  Future<void> open(String url);

  /// Starts (done once it has started, not when the file ends) and stops where it is.
  Future<void> play();
  Future<void> pause();
  Future<void> seek(int ms);
  Future<void> rate(double speed);

  /// Where it is in the file, and the file's length (once known), in thousandths of a second.
  int get at;
  int? get length;

  /// Whether the file has played to its end.
  bool get ended;

  /// The file reached its end; the file could not be read; the phone's own controls (the locked screen, a headset)
  /// asked to go on, to stop for a while, or to end the recitation.
  VoidCallback? onEnded, onError, onPlay, onPause, onStop;

  /// What the phone shows of the recitation on its locked screen.
  void says(String title, String part);

  /// What the phone's own controls offer: a session that is going (the reciter, or the learner's timed pause) can
  /// be stopped for a while, one that waits (stopped for a while, or for the learner's «التالي») can go on; with no
  /// session ([going] is null) they are put away.
  void shows(bool? going);
  Future<void> close();
}

/// No way to play (a screen made with none): opening a file fails, and the session says the recitation could not
/// be played.
class NoAudio implements AudioOut {
  @override
  VoidCallback? onEnded, onError, onPlay, onPause, onStop;
  @override
  String? get url => null;
  @override
  Future<void> open(String url) => Future.error(StateError('no audio'));
  @override
  Future<void> play() async {}
  @override
  Future<void> pause() async {}
  @override
  Future<void> seek(int ms) async {}
  @override
  Future<void> rate(double speed) async {}
  @override
  int get at => 0;
  @override
  int? get length => null;
  @override
  bool get ended => false;
  @override
  void says(String title, String part) {}
  @override
  void shows(bool? going) {}
  @override
  Future<void> close() async {}
}

/// The settings of a session, as the web app keeps them (its `hz`, under the key "hifz"): the passage, the reciter,
/// what is taught each time, the counts, the kind of repetition, the way of reciting back, the pause, the speed,
/// and whether the ayat hide while the learner recites. A session asked for carries besides: that it is plain
/// listening, how many times, and which of them this is.
@immutable
class Hz {
  const Hz({
    this.surah = 1,
    this.from = 1,
    this.to = 7,
    this.reciter = '',
    this.unit = 1,
    this.r1 = 5,
    this.r2 = 5,
    this.r3 = 3,
    this.link = TikrarKind.linked,
    this.mode = 'repeat',
    this.gap = '1',
    this.speed = '1',
    this.hide = false,
    this.listen = false,
    this.times = 1,
    this.run = 1,
    this.swap = false,
  });
  final int surah, from, to;
  final String reciter;

  /// How many ayat are taught each time; 0: one of the reciter's own stops («جملة», the web app's "g").
  final int unit;
  final int r1, r2, r3;
  final TikrarKind link;

  /// "repeat" (hear, then recite back), "turns" (the app listens for the end of the learner's turn) or "listen".
  final String mode;

  /// The pause as a share of the passage's length ("0.5", "1", "1.5", "2"), or "manual".
  final String gap, speed;
  final bool hide;
  final bool listen, swap;
  final int times, run;

  static TikrarKind kindOf(Object? v) => switch (v) {
    'plain' || 'none' => TikrarKind.plain,
    'cumulative' => TikrarKind.cumulative,
    'deep' => TikrarKind.deep,
    _ => TikrarKind.linked, // (and the names kept before Tikrar 2: prev, cum)
  };

  static Hz parse(String text) {
    Object? j;
    try {
      j = jsonDecode(text);
    } catch (_) {}
    final m = j is Map<String, dynamic> ? j : const <String, dynamic>{};
    int n(String k, int d) => switch (m[k]) {
      final num v => v.toInt(),
      final String v => int.tryParse(v) ?? d,
      _ => d,
    };
    String s(String k, String d) => m[k] == null ? d : '${m[k]}';
    var mode = s('mode', 'repeat'), gap = s('gap', '1');
    if (gap == 'ql') {
      // (taking turns was first a choice of the pause)
      mode = 'turns';
      gap = '1';
    }
    return Hz(
      surah: n('surah', 1),
      from: n('from', 1),
      to: n('to', 7),
      reciter: s('reciter', ''),
      unit: m['unit'] == 'g' ? 0 : math.max(1, n('unit', 1)),
      r1: n('r1', 5),
      r2: n('r2', 5),
      r3: n('r3', 3),
      link: kindOf(m['link'] ?? 'linked'),
      mode: mode,
      gap: gap,
      speed: s('speed', '1'),
      hide: m['hide'] == true,
    );
  }

  static Hz read(Store store) => parse(store.get('hifz', '{}'));
  void save(Store store) => store.set('hifz', jsonEncode(toJson()));

  Map<String, dynamic> toJson() => {
    'surah': surah,
    'from': from,
    'to': to,
    'reciter': reciter,
    'unit': unit == 0 ? 'g' : unit,
    'r1': r1,
    'r2': r2,
    'r3': r3,
    'link': link.name,
    'mode': mode,
    'gap': gap,
    'speed': speed,
    'hide': hide,
  };

  Hz copyWith({
    int? surah,
    int? from,
    int? to,
    String? reciter,
    int? unit,
    int? r1,
    int? r2,
    int? r3,
    TikrarKind? link,
    String? mode,
    String? gap,
    String? speed,
    bool? hide,
    bool? listen,
    int? times,
    int? run,
    bool? swap,
  }) => Hz(
    surah: surah ?? this.surah,
    from: from ?? this.from,
    to: to ?? this.to,
    reciter: reciter ?? this.reciter,
    unit: unit ?? this.unit,
    r1: r1 ?? this.r1,
    r2: r2 ?? this.r2,
    r3: r3 ?? this.r3,
    link: link ?? this.link,
    mode: mode ?? this.mode,
    gap: gap ?? this.gap,
    speed: speed ?? this.speed,
    hide: hide ?? this.hide,
    listen: listen ?? this.listen,
    times: times ?? this.times,
    run: run ?? this.run,
    swap: swap ?? this.swap,
  );

  /// The method's own settings (the web app's tkOpts()).
  TikrarOptions get tikrar =>
      TikrarOptions(talqin: r1, wasl: r2, sard: r3, kind: link, listen: mode == 'listen', gap: mode == 'turns' || gap == 'manual' ? null : (num.tryParse(gap) ?? 1), speed: num.tryParse(speed) ?? 1);

  /// Whether the learner says when to go on.
  bool get manual => mode == 'turns' || (mode == 'repeat' && gap == 'manual');
}

/// A step of a session: ayat [a] to [b] (or part of them), from [st] to [en] of the file, heard [reps] times.
class PlayStep {
  PlayStep({required this.kind, required this.a, required this.b, required this.st, required this.en, required this.reps, required this.label});
  final String kind; // talqin, wasl, sard, listen
  final int a, b, reps;
  final num st;
  num en;
  final String label;

  /// The printed words the step holds, where the recitation has the words' moments.
  List<String>? keys;

  static const kinds = {'talqin': 'تلقين', 'wasl': 'وصل', 'sard': 'سرد', 'listen': 'استماع'};
}

class _Unit {
  _Unit(this.a, this.b, this.st, this.en, [this.k = 0]);
  final int a, b, k;
  final num st, en;
}

/// «الآية ٣» or «الآيات ٣–٥».
String rangeLabel(int a, int b) => a == b ? 'الآية ${ar(a)}' : 'الآيات ${ar(a)}–${ar(b)}';

/// A length of time in words, to the minute.
String clockWords(num ms) {
  final m = (ms / 60000 + .5).floor();
  return m < 1 ? 'أقل من دقيقة' : (m < 60 ? '${ar(m)} دقيقة' : '${ar(m ~/ 60)} س ${ar(m % 60)} د');
}

/// How many times to hear: 1 to 99, written in Arabic or Latin figures.
int timesOf(Object? v) {
  final n = int.tryParse(RegExp(r'^\s*[+-]?\d+').stringMatch('$v'.replaceAllMapped(RegExp('[٠-٩]'), (m) => '${'٠١٢٣٤٥٦٧٨٩'.indexOf(m[0]!)}')) ?? '') ?? 0;
  return n >= 1 ? math.min(n, 99) : 1;
}

/// Hearing the first ayah of a surah starts at the start of its file, so the basmalah before it is heard with it;
/// al-Fatihah's basmalah is its first ayah, and at-Tawbah has none.
bool withBasmala(int surah, int ayah) => ayah == 1 && surah != 1 && surah != 9;

/// The units of a session (whole ayat, or the reciter's own stops) and the steps the method makes of them.
class SessionPlan {
  SessionPlan(Hz c, Track t, Fine? fine) : _fine = fine, phrases = c.unit == 0 && fine != null {
    final at = t.at!;
    if (phrases) {
      final all = fine!.groups.where((g) => g.from >= c.from && g.to <= c.to).toList();
      for (final (i, g) in all.indexed) {
        _units.add(_Unit(g.from, g.to, withBasmala(c.surah, g.from) && !all.take(i).any((h) => h.from == g.from) ? 0 : g.start, g.end, g.place));
      }
    } else {
      for (var a = c.from, n = math.max(1, c.unit); a <= c.to; a += n) {
        final b = math.min(c.to, a + n - 1);
        _units.add(_Unit(a, b, withBasmala(c.surah, a) ? 0 : at[a]!.$1, at[b]!.$2));
      }
    }
  }
  final Fine? _fine;
  final bool phrases;
  final _units = <_Unit>[];

  List<TikrarUnit> get units => [for (final u in _units) TikrarUnit(u.st, u.en)];

  String _label(_Unit u, _Unit v) {
    if (!phrases) return rangeLabel(u.a, v.b);
    if (identical(u, v)) return 'الآية ${ar(u.a)} · الجملة ${ar(u.k)} من ${ar(_fine!.count[u.a] ?? 0)}';
    return u.a == v.b ? 'الآية ${ar(u.a)} · الجمل ${ar(u.k)}–${ar(v.k)}' : 'من الآية ${ar(u.a)} إلى الآية ${ar(v.b)}';
  }

  PlayStep step(TikrarStep s) => PlayStep(kind: s.kind, a: _units[s.from].a, b: _units[s.to].b, st: s.start, en: s.end, reps: s.reps, label: _label(_units[s.from], _units[s.to]));

  List<PlayStep> steps(TikrarOptions o) => [for (final s in tikrarPlan(units, o)) step(s)];
}

/// What the page lights while a recitation goes: the ayah being recited, the passage being memorised (whole ayat, or
/// the words of a stop), hidden or not while the learner recites, the words of the reciter's breath, and the word
/// being said.
@immutable
class Following {
  const Following({this.now, this.seg = const {}, this.segWords = const {}, this.hide = false, this.breath = const {}, this.word});
  static const none = Following();
  final String? now, word;
  final Set<String> seg, segWords, breath;
  final bool hide;

  bool get isEmpty => now == null && word == null && seg.isEmpty && segWords.isEmpty && breath.isEmpty;

  @override
  bool operator ==(Object other) =>
      other is Following && other.now == now && other.word == word && other.hide == hide && setEquals(other.seg, seg) && setEquals(other.segWords, segWords) && setEquals(other.breath, breath);

  @override
  int get hashCode => Object.hash(now, word, hide, seg.length, segWords.length, breath.length);
}

/// What the player's bar says at this moment.
@immutable
class PlayerView {
  const PlayerView({
    required this.step,
    required this.reciter,
    required this.phase,
    required this.say,
    required this.rep,
    required this.left,
    required this.button,
    required this.sign,
    required this.reciting,
    required this.first,
    required this.last,
    required this.busy,
  });

  /// «تلقين · الآية ٣», the reciter's name (empty until the list is read), the word of the moment and whether it
  /// speaks to the learner, «المرة ٢ من ٥» (or nothing), and what is left.
  final String step, reciter, phase, rep, left;
  final bool say;

  /// The middle button: what it does in words, and its sign ("pause", "play", or "go" while the learner is waited for).
  final String button, sign;

  /// The learner's turn (the bar's line is in the learner's colour); the first and the last step (no step before,
  /// none after); the reciter's button waits for a recitation being fetched.
  final bool reciting, first, last, busy;
}

class _Session {
  _Session(this.c, this.t, this.fine, this.steps, this.tk);
  Hz c;
  final Track t;
  final Fine? fine;
  final List<PlayStep> steps;
  TikrarSession tk;
  int i = 0, rep = 0, now = 0;
  String phase = 'play', wd = '', phKey = '';
  List<String> ph = const [];
  bool paused = false, last = false;
  num gapLeft = 0, gapAll = 0;
  int stamp = 0;
  int? leftMin;
  String? leftNow;

  // what was really heard of the file, for the listening khatma
  final heard = <(int, int)>[];
  int? heardFrom;
  final counted = <int>{};
}

class Recital extends ChangeNotifier {
  Recital({
    required this.recitations,
    required this.store,
    required this.meta,
    required this.out,
    required this.mine,
    this.say,
    this.onAyah,
    this.onPage,
    this.awake,
    int Function()? clock,
    this.ticking = true,
  }) : _clock = clock ?? _stopwatch() {
    out
      ..onEnded = _ended
      ..onError = _failed
      ..onPlay = (() {
        // (while the learner is waited for, the phone's own button is «التالي»: a headset's button is at hand when
        // the phone is not)
        if (_s != null && (_s!.paused || _s!.phase == 'wait')) toggle();
      })
      ..onStop = stop
      ..onPause = () {
        if (_s != null && !_s!.paused && _s!.phase != 'wait') toggle();
      };
  }

  static int Function() _stopwatch() {
    final w = Stopwatch()..start();
    return () => w.elapsedMilliseconds;
  }

  final Recitations recitations;
  final Store store;
  final Meta meta;
  final AudioOut out;
  final Mine mine;

  /// A short word to the reader.
  final void Function(String words)? say;

  /// The ayah now recited (the page turns to it), and a page to show (the start of a surah heard without moments).
  final void Function(int surah, int ayah)? onAyah;
  final void Function(int page)? onPage;

  /// Asks that the screen stay lit while a recitation lasts, and lets it go after.
  final void Function(bool hold)? awake;

  final int Function() _clock;

  /// Whether the session keeps its own time (the tests move it themselves, by [tick]).
  final bool ticking;

  _Session? _s;
  Timer? _ticker;
  bool _held = false, _busy = false;
  int _starts = 0, _turn = 0;
  Future<void>? _opening;
  String? _openingUrl;
  List<Reciter>? _list;

  /// The settings kept for the next listening and the next memorising.
  late Hz hz = Hz.read(store);
  void keep(Hz c) {
    hz = c;
    c.save(store);
  }

  /// How far the bar's line is filled (0 to 1).
  final fill = ValueNotifier<double>(0);

  /// What the page lights.
  final following = ValueNotifier<Following>(Following.none);

  bool get on => _s != null;
  Hz? get asked => _s?.c;
  List<PlayStep> get steps => _s?.steps ?? const [];
  int get stepIndex => _s?.i ?? 0;
  String get phase => _s?.phase ?? '';
  bool get paused => _s?.paused ?? false;

  static const untimedHere = 'تلاوة غير مزمّنة: لا تتابع الصفحةُ القارئَ.';

  int _ayahs(int surah) => meta.surahs[surah]!.ayahs;

  TikrarSession _listenTk(Hz c, PlayStep s) => TikrarSession([TikrarUnit(s.st, s.en)], TikrarOptions(talqin: 1, wasl: 0, sard: 0, listen: true, speed: num.tryParse(c.speed) ?? 1));

  /// Starts a session: plain listening ([Hz.listen]) or memorising.
  Future<void> start(Hz c) => _start(c);

  // [follows]: the surah after the one just heard to its end. The phone's own controls stay while it is fetched: a
  // phone whose screen is locked does not let an app that put them away bring them back.
  Future<void> _start(Hz c, {bool follows = false}) async {
    _stop(rest: !follows);
    try {
      await _begin(c);
    } finally {
      if (follows && _s == null) out.shows(null);
    }
  }

  Future<void> _begin(Hz c) async {
    final mine = ++_starts; // (of two asked for one after the other, the later is the one heard)
    if (c.listen) c = c.copyWith(speed: store.get('lspeed', '1')); // listening keeps its own speed, apart from memorising
    final Track t;
    final Fine? fine;
    try {
      (t, fine) = await (recitations.track(c.reciter, c.surah), recitations.fine(c.reciter, c.surah)).wait;
    } catch (_) {
      say?.call('تعذّر بدء التلاوة. تحقق من الاتصال.');
      return;
    }
    if (mine != _starts) return;
    final at = t.at;
    if (at == null) {
      // a recitation without moments: the whole surah, start to finish, with nothing to follow on the page
      if (!c.listen) {
        say?.call(Recitations.untimed);
        return;
      }
      final step = PlayStep(kind: 'listen', a: 1, b: _ayahs(c.surah), st: 0, en: t.duration, reps: 1, label: '${meta.surahName(c.surah)} كاملة');
      final s = _s = _Session(c, t, null, [step], _listenTk(c, step));
      _hold(true);
      onPage?.call(meta.surahs[c.surah]!.page);
      say?.call(untimedHere);
      _act(s.tk.start());
      return;
    }
    for (var a = c.from; a <= c.to; a++) {
      if (at[a] == null) {
        say?.call('توقيت بعض هذه الآيات غير متوفر لهذا القارئ.');
        return;
      }
    }
    final List<PlayStep> steps;
    final TikrarSession tk;
    if (c.listen) {
      final step = PlayStep(kind: 'listen', a: c.from, b: c.to, st: withBasmala(c.surah, c.from) ? 0 : at[c.from]!.$1, en: at[c.to]!.$2, reps: 1, label: rangeLabel(c.from, c.to));
      steps = [step];
      tk = _listenTk(c, step);
    } else {
      final plan = SessionPlan(c, t, fine);
      tk = TikrarSession(plan.units, c.tikrar);
      steps = [for (final s in tk.steps) plan.step(s)];
    }
    if (steps.isEmpty) {
      say?.call('لا توجد خطوات في هذه الجلسة.');
      return;
    }
    final s = _s = _Session(c, t, fine, steps, tk);
    _hold(true);
    _act(s.tk.start());
  }

  void _hold(bool on) {
    if (on == _held) return;
    _held = on;
    awake?.call(on);
  }

  // Does what the method says comes next.
  void _act(TikrarAction? a) {
    final s = _s;
    if (s == null || a == null) return;
    s.i = s.tk.step;
    s.rep = s.tk.rep;
    if (a.type == TikrarDo.play) {
      _play();
      return;
    }
    if (a.type == TikrarDo.done) {
      final c = s.c, whole = s.steps[0].b >= _ayahs(c.surah);
      if (c.listen && c.run < c.times) {
        // heard again from its start, the same file
        _close(s);
        s.c = c.copyWith(run: c.run + 1);
        s.tk = _listenTk(s.c, s.steps[0]);
        _act(s.tk.start());
        return;
      }
      final goesOn = c.listen && whole && meta.surahs.containsKey(c.surah + 1) && store.get('lnext', '0') == '1';
      _stop(rest: !goesOn);
      if (goesOn) {
        say?.call('التالية: ${meta.surahName(c.surah + 1)}');
        _start(c.copyWith(surah: c.surah + 1, from: 1, to: _ayahs(c.surah + 1), run: 1), follows: true);
        return;
      }
      say?.call(c.listen ? 'انتهت التلاوة.' : 'تمّت الجلسة. بارك الله في حفظك.');
      return;
    }
    final lastOne = s.i == s.steps.length - 1 && s.rep == s.steps[s.i].reps - 1; // the plan's very last hearing
    if (a.type == TikrarDo.await) {
      // the learner recites, then presses «التالي» («تم» at the very last)
      s.phase = 'wait';
      if (lastOne) s.last = true;
      _ticker?.cancel();
      _ticker = null;
      fill.value = 1;
    } else {
      // the pause in which the learner recites
      s
        ..phase = 'gap'
        ..last = lastOne
        ..gapAll = a.ms
        ..gapLeft = a.ms
        ..stamp = _clock();
    }
    s
      ..now = 0
      ..ph = const []
      ..wd = ''
      ..phKey = '';
    _paint();
  }

  void _tickOn() {
    _ticker?.cancel();
    _ticker = ticking ? Timer.periodic(const Duration(milliseconds: 40), (_) => tick()) : null;
  }

  // The file is opened once, however many steps ask for it while it opens.
  Future<void> _open(String url) {
    if (_openingUrl == url) return _opening!;
    if (out.url == url && _opening == null) return Future.value();
    _openingUrl = url;
    return _opening = out.open(url).whenComplete(() {
      if (_openingUrl == url) {
        _opening = null;
        _openingUrl = null;
      }
    });
  }

  Future<void> _play() async {
    final me = _s!, step = me.steps[me.i], turn = ++_turn;
    bool mine() => identical(_s, me) && turn == _turn; // (a step asked for after this one takes over)
    _ticker?.cancel();
    _ticker = null;
    _close(me);
    me
      ..phase = 'play'
      ..last = false
      ..paused = false
      ..now = 0
      ..ph = const []
      ..wd = ''
      ..phKey = ''
      ..leftMin = null
      ..leftNow = null;
    _paint();
    try {
      await _open(me.t.url);
      if (!mine()) return;
      if (step.en == 0 && out.length != null) step.en = out.length!;
      await out.rate(double.tryParse(me.c.speed) ?? 1);
      await out.seek(step.st.round()); // Fanar's files and moments as they are
      if (!mine()) return;
      await out.play();
    } catch (_) {
      if (!mine()) return;
      say?.call('تعذّر تشغيل ملف التلاوة.');
      stop();
      return;
    }
    if (!mine() || me.phase != 'play') return;
    if (me.paused) {
      unawaited(out.pause()); // (paused while the file was being opened)
      return;
    }
    me.heardFrom = step.st.round();
    _tickOn();
    out.says(meta.surahName(me.c.surah), step.label);
    tick();
  }

  /// One look at where the recitation is: the ayah and the word being recited, the bar's line, the end of the
  /// passage, the end of the learner's pause. (Every 40 thousandths of a second while a session goes.)
  void tick() {
    final s = _s;
    if (s == null || s.paused) return;
    final step = s.steps[s.i];
    if (s.phase == 'play') {
      final ms = out.at, st = step.st, en = step.en == 0 ? double.infinity : step.en, at = s.t.at;
      if (at == null) {
        if (step.en > 0) {
          fill.value = math.min(1, ms / step.en);
          final left = ((step.en - ms) / 60000).ceil();
          if (left != s.leftMin) {
            s.leftMin = left;
            s.leftNow = 'تلاوة غير مزمّنة · الباقي ${clockWords(step.en - ms)}';
            notifyListeners();
          }
        }
        if (out.ended || (step.en > 0 && ms >= step.en - 30)) _passed(s);
        return;
      }
      var now = step.a;
      for (var a = step.a; a <= step.b; a++) {
        if (ms >= at[a]!.$1) now = a;
      }
      var changed = false;
      if (now != s.now) {
        s.now = now;
        changed = true;
        onAyah?.call(s.c.surah, now);
        if (s.c.listen) _count(s);
      }
      final fine = s.fine;
      if (fine != null) {
        // three layers while listening: the ayah, the reciter's breath in it, and the word being said
        Breath? g;
        for (final x in fine.groups) {
          if (ms >= x.start && ms < x.end) {
            g = x;
            break;
          }
        }
        final gk = g == null ? '' : '${g.start}';
        var wd = '';
        for (final (word, from) in fine.words[now] ?? const <(int, int)>[]) {
          if (ms >= from) wd = '${s.c.surah}:$now:$word';
        }
        if (gk != s.phKey || wd != s.wd) {
          if (gk != s.phKey) {
            s.phKey = gk;
            s.ph = g == null ? const [] : fine.wordsIn(s.c.surah, g.from, g.to, g.start, g.end);
          }
          s.wd = wd;
          changed = true;
        }
      }
      if (changed) _follow();
      fill.value = en.isInfinite ? 0 : ((ms - st) / (en - st)).clamp(0, 1).toDouble();
      if (ms >= en - 30 || out.ended) _passed(s);
    } else if (s.phase == 'gap') {
      final t = _clock();
      s.gapLeft -= t - s.stamp;
      s.stamp = t;
      fill.value = math.max(0, s.gapLeft / s.gapAll).toDouble();
      if (s.gapLeft <= 0) _act(s.tk.resume());
    }
  }

  // The passage has been heard to its end.
  void _passed(_Session s) {
    _close(s);
    unawaited(out.pause().catchError((_) {}));
    _act(s.tk.ended());
  }

  void _ended() {
    final s = _s;
    if (s == null || s.phase != 'play' || s.paused) return;
    _ticker?.cancel();
    _ticker = null;
    _close(s);
    _act(s.tk.ended());
  }

  void _failed() {
    if (_s?.phase != 'play') return;
    say?.call('انقطع تحميل التلاوة.');
    stop();
  }

  /// The middle button: stops for a while and goes on; while the learner is waited for, goes on to what is next.
  void toggle() {
    final s = _s;
    if (s == null) return;
    if (s.phase == 'wait') return _act(s.tk.resume());
    s.paused = !s.paused;
    if (s.phase == 'play') {
      if (s.paused) {
        _close(s);
        unawaited(out.pause().catchError((_) {}));
      } else {
        out
            .play()
            .then((_) {
              if (!identical(_s, s) || s.paused || s.phase != 'play') return;
              s.heardFrom = out.at;
              if (_ticker == null) _tickOn();
            })
            .catchError((_) {
              if (!identical(_s, s)) return;
              s.paused = true;
              _paint();
            });
      }
    } else {
      s.stamp = _clock();
    }
    _paint();
  }

  /// To the step after (1), the one before (-1), or this one again (0).
  void jump(int d) {
    final s = _s;
    if (s == null) return;
    _close(s);
    unawaited(out.pause().catchError((_) {}));
    _act(d > 0 ? s.tk.next() : (d < 0 ? s.tk.previous() : s.tk.restart()));
  }

  void stop() => _stop();

  void _stop({bool rest = true}) {
    final s = _s;
    if (s != null) {
      _close(s);
      _count(s);
    }
    _ticker?.cancel();
    _ticker = null;
    unawaited(out.pause().catchError((_) {}));
    if (rest) out.shows(null);
    _hold(false);
    if (s == null) return;
    _s = null;
    _turn++;
    fill.value = 0;
    following.value = Following.none;
    notifyListeners();
  }

  /// Another reciter, chosen in the player: he goes on from the start of the ayah being heard (in memorising, of the
  /// passage being worked on), at the same speed and with the rest of the session as it was set.
  Future<void> changeReciter(String id) async {
    final me = _s;
    if (me == null || id == me.c.reciter) return;
    final c = me.c, step = me.steps[me.i];
    final from = c.listen ? (me.t.at != null ? (me.now > 0 ? me.now : step.a) : c.from) : step.a; // a recitation without moments does not say where it is: from where it began
    _busy = true;
    notifyListeners();
    Track? t;
    try {
      t = await recitations.track(id, c.surah);
    } catch (_) {}
    _busy = false;
    if (!identical(_s, me)) return notifyListeners();
    String? no;
    if (t == null) {
      no = 'تعذّر جلب تلاوة هذا القارئ. تحقق من الاتصال أو اختر قارئًا آخر.';
    } else if (!c.listen && t.at == null) {
      no = Recitations.untimed; // memorising needs the moments: the session stays as it was
    } else if (c.listen && t.at != null && t.at![from] == null) {
      no = 'توقيت هذه الآية غير متوفر لهذا القارئ.';
    }
    if (no != null) {
      notifyListeners();
      say?.call(no);
      return;
    }
    keep(hz.copyWith(reciter: id)); // the choice is kept, as in the listening settings
    final bare = c.listen && t!.at == null;
    await start(c.copyWith(reciter: id, swap: true, from: bare ? 1 : from, to: bare ? _ayahs(c.surah) : c.to));
    final r = _reciter(id);
    if (_s != null && r != null && !bare) say?.call('القارئ الآن: ${r.short}، من الآية ${ar(from)}'); // (one without moments says so itself, from the surah's start)
  }

  Reciter? _reciter(String id) {
    for (final r in _list ?? const <Reciter>[]) {
      if (r.id == id) return r;
    }
    return null;
  }

  void _paint() {
    _follow();
    out.shows(_s == null ? null : !_s!.paused && _s!.phase != 'wait');
    if (_list == null) {
      recitations
          .reciters()
          .then((l) {
            _list = l;
            notifyListeners();
          })
          .catchError((_) {});
    }
    notifyListeners();
  }

  /// What the bar says now (nothing: no session).
  PlayerView? get view {
    final s = _s;
    if (s == null) return null;
    final step = s.steps[s.i], c = s.c, reciting = s.phase != 'play';
    final left = clockWords(
      remainingMs([for (final x in s.steps) TikrarStep(x.kind, 0, 0, x.reps, x.st, x.en)], c.listen ? TikrarOptions(listen: true, speed: num.tryParse(c.speed) ?? 1) : c.tikrar, s.i, s.rep),
    );
    return PlayerView(
      step: '${PlayStep.kinds[step.kind]} · ${step.label}',
      reciter: _reciter(c.reciter)?.short ?? '',
      phase: s.paused
          ? 'متوقف مؤقتًا'
          : switch (s.phase) {
              'play' => 'استمع',
              'gap' => s.last ? 'ردّد الآن، وهي الأخيرة' : 'ردّد الآن',
              _ => s.last ? 'ردّد ثم اضغط «تم»' : 'ردّد ثم اضغط «التالي»',
            },
      say: reciting && !s.paused,
      rep: c.listen && c.times > 1 ? 'المرة ${ar(c.run)} من ${ar(c.times)}' : (step.reps > 1 ? 'المرة ${ar(s.rep + 1)} من ${ar(step.reps)}' : ''),
      left: s.t.at == null ? (s.leftNow ?? 'تلاوة غير مزمّنة') : (c.listen ? 'الباقي $left' : 'الخطوة ${ar(s.i + 1)} من ${ar(s.steps.length)} · الباقي $left'),
      button: s.phase == 'wait' ? (s.last ? 'تم' : 'التالي') : (s.paused ? 'متابعة' : 'إيقاف مؤقت'),
      sign: s.phase == 'wait' ? 'go' : (s.paused ? 'play' : 'pause'),
      reciting: reciting,
      first: s.i == 0,
      last: s.i >= s.steps.length - 1,
      busy: _busy,
    );
  }

  // The passage being worked on and, more strongly, the ayah being recited.
  void _follow() {
    final s = _s;
    if (s == null) {
      following.value = Following.none;
      return;
    }
    final step = s.steps[s.i], c = s.c, su = c.surah, playing = s.phase == 'play';
    final now = s.now >= step.a && s.now <= step.b ? '$su:${s.now}' : null;
    var seg = const <String>{}, words = const <String>{};
    if (!c.listen) {
      // (plain listening has no passage to set apart: only the ayah being recited is lit)
      if (s.fine != null) {
        // the step may be part of an ayah: its own words, not the whole ayah
        words = (step.keys ??= s.fine!.wordsIn(su, step.a, step.b, step.st, step.en)).toSet();
      } else {
        seg = {for (var a = step.a; a <= step.b; a++) '$su:$a'};
      }
    }
    final next = Following(now: now, seg: seg, segWords: words, hide: c.hide && !playing && !c.listen, breath: playing ? s.ph.toSet() : const {}, word: playing && s.wd.isNotEmpty ? s.wd : null);
    if (next != following.value) following.value = next;
  }

  // ---------- the listening khatma ----------
  // An ayah counts as heard when it played in «استماع» to (nearly) its end: nine tenths of it. What was really
  // played is kept here as stretches of the file, from where each hearing began to where it stopped.

  void _close(_Session s) {
    final from = s.heardFrom;
    if (from == null) return;
    s.heardFrom = null;
    if (out.at > from) s.heard.add((from, out.at));
  }

  void _count(_Session s) {
    if (!s.c.listen) return;
    final spans = [...s.heard, if (s.heardFrom != null && out.at > s.heardFrom!) (s.heardFrom!, out.at)];
    if (spans.isEmpty) return;
    spans.sort((x, y) => x.$1 - y.$1);
    final merged = <(int, int)>[];
    for (final x in spans) {
      if (merged.isNotEmpty && x.$1 <= merged.last.$2) {
        merged[merged.length - 1] = (merged.last.$1, math.max(merged.last.$2, x.$2));
      } else {
        merged.add(x);
      }
    }
    num cover(num a, num b) {
      num c = 0;
      for (final (x, y) in merged) {
        c += math.max(0, math.min(b, y) - math.max(a, x));
      }
      return c;
    }

    final step = s.steps[0], at = s.t.at, fresh = <int>[];
    if (at != null) {
      for (var a = step.a; a <= step.b; a++) {
        final m = at[a];
        if (m != null && m.$2 > m.$1 && cover(m.$1, m.$2) >= .9 * (m.$2 - m.$1) && s.counted.add(a)) fresh.add(a);
      }
    } else if (step.en > 0 && cover(0, step.en) >= .95 * step.en) {
      for (var a = step.a; a <= step.b; a++) {
        if (s.counted.add(a)) fresh.add(a);
      }
    }
    if (fresh.isEmpty) return;
    var first = 0, total = 0;
    for (final n in meta.surahs.keys.toList()..sort()) {
      if (n == s.c.surah) first = total;
      total += meta.surahs[n]!.ayahs;
    }
    mine.listened([for (final a in fresh) first + a - 1], total, now: DateTime.now().millisecondsSinceEpoch);
  }

  /// The app is leaving the screen: what was heard so far is counted.
  void leaving() {
    if (_s != null) _count(_s!);
  }

  @override
  void dispose() {
    stop();
    fill.dispose();
    following.dispose();
    super.dispose();
  }
}
