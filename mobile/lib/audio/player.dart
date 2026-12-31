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

import '../data/ayat.dart';
import '../data/meta.dart';
import '../data/mine.dart';
import '../data/stats.dart';
import '../data/store.dart';
import '../recite/ear.dart';
import '../recite/mic_feed.dart';
import '../recite/tasmee.dart' show errorWords;
import '../ui/colors.dart' show ar;
import 'recitations.dart';
import 'span.dart';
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

  /// What the phone shows of the recitation on its locked screen: the surah, and under it the reciter (with the ayat
  /// being heard, when they are not the whole surah).
  void says(String title, String part);

  /// What the phone's own controls offer: a session that is going (the reciter, or the learner's timed pause) can
  /// be stopped for a while, one that waits (stopped for a while, or for the learner's «التالي») can go on; with no
  /// session ([going] is null) they are put away.
  void shows(bool? going);

  /// Whether the microphone is open beside the sound (taking turns with the sheikh): on an iPhone the sound must then
  /// leave the microphone its way in, which a player set up for music alone takes away.
  Future<void> listening(bool on);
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
  Future<void> listening(bool on) async {}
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
    this.wird,
    this.next,
    this.span,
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

  /// A wird of the listening or the memorising plan this session plays: the plan's [id], the wird's index [i] and its
  /// last ayah ([end], counted from 0 in the mushaf). The session plays one surah of it at a time (not kept).
  final ({String id, int i, int end})? wird;

  /// Whether a surah heard to its end goes on to the one after it (none: as «استمرار التلاوة» is set).
  final bool? next;

  /// The stretch of the mushaf this session plays one surah of (not kept).
  final Span? span;

  /// The same, playing a wird of a plan; a part of a stretch, or none of any.
  Hz forWird(({String id, int i, int end}) w) => _with(w, next, null);
  Hz forSpan(Span? span) => _with(null, next, span);
  Hz goingOn(bool? next) => _with(wird, next, span);

  Hz _with(({String id, int i, int end})? wird, bool? next, Span? span) => Hz(
    surah: surah,
    from: from,
    to: to,
    reciter: reciter,
    unit: unit,
    r1: r1,
    r2: r2,
    r3: r3,
    link: link,
    mode: mode,
    gap: gap,
    speed: speed,
    hide: hide,
    listen: listen,
    times: times,
    run: run,
    swap: swap,
    wird: wird,
    next: next,
    span: span,
  );

  static TikrarKind kindOf(Object? v) => switch (v) {
    'plain' || 'none' => TikrarKind.plain,
    'cumulative' => TikrarKind.cumulative,
    'deep' => TikrarKind.deep,
    'chained' => TikrarKind.chained,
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
    wird: wird,
    next: next,
    span: span,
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
  if (m < 1) return 'أقل من دقيقة';
  if (m == 1) return 'دقيقة واحدة';
  return m < 60 ? '${ar(m)} ${m >= 3 && m <= 10 ? 'دقائق' : 'دقيقة'}' : '${ar(m ~/ 60)} س ${ar(m % 60)} د';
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
  const Following({this.now, this.seg = const {}, this.segWords = const {}, this.hide = false, this.breath = const {}, this.word, this.turn = false});
  static const none = Following();
  final String? now, word;
  final Set<String> seg, segWords, breath;
  final bool hide;

  /// Taking turns: [breath] and [word] are the learner's own reading, and a hidden word of them shows once read.
  final bool turn;

  bool get isEmpty => now == null && word == null && seg.isEmpty && segWords.isEmpty && breath.isEmpty;

  @override
  bool operator ==(Object other) =>
      other is Following &&
      other.now == now &&
      other.word == word &&
      other.hide == hide &&
      other.turn == turn &&
      setEquals(other.seg, seg) &&
      setEquals(other.segWords, segWords) &&
      setEquals(other.breath, breath);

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
    this.turns = false,
    this.mic = '',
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

  /// A session of taking turns (the bar's line is thicker all through it), and the microphone's sign: none (''),
  /// being made ready ('prep': «يُجهَّز») or listening to the learner ('live': «أستمع», and the bar's line in the
  /// learner's colour).
  final bool turns;
  final String mic;
}

/// Taking turns with the sheikh (the web's QT): the microphone and the take of the learner's turn.
class _Turns {
  MicFeed? feed;
  EarTake? take;
  Future<void>? prep;
  String? ctx, download;
  double prog = 0;
  String say = '';
  bool prepping = false;
  Timer? timer;
  void Function()? beat;
  int run = 0;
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

  // the basmala before the surah's first ayah has been heard (it is heard once in a session), and where the step playing began
  bool basm = false;
  num from = 0;

  // the room it is played with, before its voice and after it (padRound)
  (int, int) pad = (0, 0);

  // what was really heard of the file, for the listening khatma
  final heard = <(int, int)>[];
  int? heardFrom;

  // when that began by the clock, and the ayat counted as heard (for the usage counts: lib/data/stats.dart)
  int soundFrom = 0;
  final said = <int>{};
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
    Ear? ear,
    Mic? mic,
    this.ayat,
    int Function()? clock,
    this.ticking = true,
  }) : _clock = clock ?? _stopwatch(),
       ear = ear ?? NoEar(),
       mic = mic ?? NoMic() {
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

  /// A session that played a part of a plan's wird ([Hz.wird]) came to its end.
  void Function(Hz c)? wirdEnded;

  /// The ayah now recited (the page turns to it), and a page to show (the start of a surah heard without moments).
  final void Function(int surah, int ayah)? onAyah;
  final void Function(int page)? onPage;

  /// Asks that the screen stay lit while a recitation lasts, and lets it go after.
  final void Function(bool hold)? awake;

  /// Taking turns: the model that hears the learner, the microphone, and the mushaf's words. (One listener at a time:
  /// the reader ends «تسميع» when a recitation begins.)
  final Ear ear;
  final Mic mic;
  final AyatSource? ayat;

  /// A passing word above the bar, so that its own lines keep their length: the words, and a count that grows with
  /// each one said (the same words said again show again).
  final tip = ValueNotifier<(String, int)>(('', 0));
  void _tip(String words) => tip.value = (words, tip.value.$2 + 1);

  final int Function() _clock;

  /// Whether the session keeps its own time (the tests move it themselves, by [tick] and [turnBeat]).
  final bool ticking;

  final _qt = _Turns();

  /// What the microphone hears in the learner's turn, as five bars (their heights, 2 to 10).
  final levels = ValueNotifier<List<double>>(const [2, 2, 2, 2, 2]);

  _Session? _s;
  Timer? _ticker;
  bool _held = false, _busy = false;
  int _starts = 0, _turn = 0;
  Future<void>? _opening;
  String? _openingUrl;
  List<Reciter>? _list;

  /// The settings kept for the next listening and the next memorising.
  late Hz hz = _favoured(Hz.read(store));

  // «القارئ المفضل» of the settings ('' for the last one heard): each opening of the app begins with him; another one
  // chosen on the way stays till the app is closed (Ahmad, 30 Dec 2026).
  late String _favourite = store.get('favrec', '');
  Hz _favoured(Hz h) => _favourite.isEmpty ? h : h.copyWith(reciter: _favourite);

  /// The star of the list of reciters: [id] is the favourite ('' for none). It does not change who is heard now.
  void star(String id) {
    _favourite = id;
    store.set('favrec', id);
  }

  /// The settings changed: a favourite just chosen is the reciter from now on.
  void favour() {
    final f = store.get('favrec', '');
    if (f == _favourite) return;
    _favourite = f;
    if (f.isNotEmpty) keep(_favoured(hz));
  }

  void keep(Hz c) {
    hz = c;
    c.save(store);
  }

  /// How far the bar's line is filled (0 to 1).
  final fill = ValueNotifier<double>(0);

  /// What the page lights.
  final following = ValueNotifier<Following>(Following.none);

  // The bar as it stood when one session gave way to the next (another reciter, the surah after this one): it stands so
  // while the next is fetched, and the page over it keeps its size (Ahmad, 28 Dec 2026: «يتغير والمشغل مفتوح والصفحة لا تتحرك»).
  PlayerView? _stay;

  bool get on => _s != null || _stay != null;

  /// A session plays to be listened to: every one but taking turns, where the app hears the learner.
  bool get heard => _s != null && !_qtOn(_s);
  Hz? get asked => _s?.c;
  List<PlayStep> get steps => _s?.steps ?? const [];
  int get stepIndex => _s?.i ?? 0;
  String get phase => _s?.phase ?? '';
  bool get paused => _s?.paused ?? false;

  int _ayahs(int surah) => meta.surahs[surah]!.ayahs;

  TikrarSession _listenTk(Hz c, PlayStep s) => TikrarSession([TikrarUnit(s.st, s.en)], TikrarOptions(talqin: 1, wasl: 0, sard: 0, listen: true, speed: num.tryParse(c.speed) ?? 1));

  /// Starts a session: plain listening ([Hz.listen]) or memorising.
  Future<void> start(Hz c) {
    if (!c.listen) stats?.ev('rp');
    return _start(c);
  }

  // One session after another ([_stay]: another reciter, or the surah after the one just heard to its end). The bar and
  // the phone's own controls stay while it is fetched: a phone whose screen is locked does not let an app that put
  // them away bring them back.
  Future<void> _start(Hz c) async {
    if (on) _stop(stay: true);
    final mine = ++_starts; // (of two asked for one after the other, the later is the one heard; none after a stop)
    try {
      await _begin(c, mine);
    } finally {
      if (mine == _starts) {
        if (_s == null) {
          _stop();
        } else {
          _stay = null;
        }
      }
    }
  }

  Future<void> _begin(Hz c, int mine) async {
    if (c.listen) c = c.copyWith(speed: store.get('lspeed', '1')); // listening keeps its own speed, apart from memorising
    final Track t;
    final Fine? fine;
    try {
      (t, fine) = await (recitations.track(c.reciter, c.surah), recitations.fine(c.reciter, c.surah)).wait;
    } catch (_) {
      if (mine != _starts) return;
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
      onPage?.call(meta.surahs[c.surah]!.page); // (the player says «تلاوة غير مزمّنة»)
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
      final step = PlayStep(kind: 'listen', a: c.from, b: c.to, st: withBasmala(c.surah, c.from) ? 0 : at[c.from]!.$1, en: at[c.to]!.$2, reps: 1, label: _heardName(c));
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
    if (_qtOn(s)) unawaited(_qtPrep().then((_) {}, onError: (_) {})); // (a reciter changed in the player goes on with the same session)
    _hold(true);
    _act(s.tk.start());
  }

  // What the player calls what is heard: the stretch (and the surah of it now playing), the whole surah, or its ayat.
  String _heardName(Hz c) {
    final span = c.span;
    if (span != null) return span.many(meta) ? '${span.name} · ${meta.surahs[c.surah]!.name}' : span.name;
    return c.from == 1 && c.to == _ayahs(c.surah) ? meta.surahName(c.surah) : rangeLabel(c.from, c.to);
  }

  // ---------- listening to a stretch of the mushaf ----------

  /// Listens to a whole surah, [times] over; with [next], then to the surahs after it.
  Future<void> listenSurah(int surah, {int times = 1, bool? next}) =>
      start(hz.copyWith(surah: surah, from: 1, to: _ayahs(surah), mode: 'listen', hide: false, listen: true, times: times, run: 1).forSpan(null).goingOn(next));

  /// Listens to a stretch, or to what is left of it from the ayah at [from] on.
  Future<void> listenSpan(Span span, [int? from]) {
    final (surah, a) = meta.ayahAt(from ?? span.a);
    final (last, b) = meta.ayahAt(span.b);
    return start(
      hz
          .copyWith(surah: surah, from: a, to: surah == last ? b : _ayahs(surah), mode: 'listen', hide: false, listen: true, times: span.many(meta) ? 1 : span.times, run: 1)
          .goingOn(false)
          .forSpan(span),
    );
  }

  // What follows the part of a stretch just heard: its next part, the whole of it again, or what comes after it.
  Future<void> Function()? _afterSpan(Hz c) {
    final span = c.span!, at = meta.placeOf('${c.surah}:${c.to}') + 1;
    if (at <= span.b) return () => listenSpan(span, at);
    if (span.many(meta) && span.run < span.times) return () => listenSpan(span.asked(run: span.run + 1));
    if (!span.next) return null;
    final page = span.page;
    if (page != null) return page >= meta.last ? null : () => listenSpan(Span.page(meta, page + 1).asked(times: span.times, next: true));
    if (span.ayat && c.to < _ayahs(c.surah)) {
      // the rest of its surah, then the surahs after it
      return () => start(hz.copyWith(surah: c.surah, from: c.to + 1, to: _ayahs(c.surah), mode: 'listen', hide: false, listen: true, times: 1, run: 1).forSpan(null).goingOn(true));
    }
    return meta.surahs.containsKey(c.surah + 1) ? () => listenSurah(c.surah + 1, times: span.ayat ? 1 : span.times, next: true) : null;
  }

  void _hold(bool on) {
    if (on == _held) return;
    _held = on;
    awake?.call(on);
  }

  // Does what the method says comes next.
  void _act(TikrarAction? a) {
    _qtStop();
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
      if (c.wird != null && wirdEnded != null) {
        // a wird of the listening or the memorising plan: the reader goes on to its next surah, or marks it done
        _stop();
        wirdEnded!(c);
        return;
      }
      Future<void> Function()? after;
      if (c.listen && c.span != null) {
        after = _afterSpan(c);
      } else if (c.listen && whole && meta.surahs.containsKey(c.surah + 1) && (c.next ?? store.get('lnext', '0') == '1')) {
        after = () => start(c.copyWith(surah: c.surah + 1, from: 1, to: _ayahs(c.surah + 1), run: 1));
      }
      s.i = s.steps.length - 1; // (what the bar goes on saying: the step just heard)
      _stop(stay: after != null);
      // (listening says nothing over the page when it starts, goes on or ends: the player shows it, and goes away at
      // the end; Ahmad, 28 Dec 2026)
      if (after != null) {
        unawaited(after());
      } else if (!c.listen) {
        say?.call('تمّت الجلسة. بارك الله في حفظك.');
      }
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
    if (a.type == TikrarDo.await && _qtOn(s)) unawaited(_qtTurn(s)); // taking turns: the app listens, and goes on when the learner has recited
  }

  // ---------- taking turns with the sheikh (the web's qtPrep, qtUnits, qtTurn, qtStop, qtClose) ----------
  // After each hearing the microphone goes to the model: the learner recites the passage, and when it was said and
  // the learner fell quiet the sheikh goes on. Only the place is shown; nothing is judged from it.

  bool _qtOn(_Session? s) => s != null && !s.c.listen && s.c.mode == 'turns';

  // From the tap on «ابدأ الحفظ»: the model (downloaded once) and the microphone, ready for the first turn.
  Future<void> _qtPrep() {
    final q = _qt, had = q.prep;
    if (had != null) return had;
    final done = Completer<void>(), me = q.prep = done.future;
    () async {
      try {
        if (!ear.ready) {
          if (!ear.hasKey) throw const EarError('invalid_key');
          await ear.prepare((got, total) {
            if (total <= 0) return;
            q.download = 'تنزيل نموذج التسميع لأول مرة (مرة واحدة فقط): ${ar((got / total * 100).round())}٪ — انتظر حتى يكتمل.';
            if (identical(q.prep, me) && q.prepping) notifyListeners();
          }, onOpening: () => q.download = null);
        }
        q.ctx ??= await ear.context();
        if (q.feed == null) {
          await out.listening(true);
          final line = await mic.open();
          if (!identical(q.prep, me)) {
            // the session ended meanwhile
            try {
              await line.close();
            } catch (_) {}
            throw const EarError('cancelled');
          }
          q.feed = MicFeed(line); // (no recording is kept of these turns)
        }
        done.complete();
      } catch (e) {
        if (identical(q.prep, me)) q.prep = null;
        if (e is! EarError || e.code != 'cancelled') say?.call('${errorWords(e)} ستعمل المهلة يدويًا: ردّد ثم اضغط «التالي».');
        done.completeError(e);
      }
    }();
    return me;
  }

  // The model's sounds the passage holds (its words only, when it is part of an ayah), each with its word.
  Future<List<(int, String)>> _qtUnits(_Session s, PlayStep step) async {
    final all = await ayat!.load(), su = s.c.surah, bar = ear.wordBar, keys = step.keys?.toSet();
    final rows = [for (var a = step.a; a <= step.b; a++) ?all.row('$su:$a')];
    final got = await ear.units(rows), out = <(int, String)>[];
    for (final (g, u) in got.indexed) {
      final extra = math.max(0, u.wordCount - rows[g].words.length);
      for (final (k, id) in u.units.indexed) {
        if (id == bar) continue;
        final key = '$su:${rows[g].ayah}:${math.max(0, u.words[k] - extra) + 1}';
        if (keys != null && !keys.contains(key)) continue;
        out.add((id, key));
      }
    }
    return out;
  }

  Future<void> _qtTurn(_Session me) async {
    final q = _qt, run = ++q.run, step = me.steps[me.i];
    bool live() => identical(_s, me) && q.run == run && me.phase == 'wait';
    q
      ..prog = 0
      ..prepping = true
      ..say = 'انتظر قليلًا…';
    notifyListeners();
    if (q.feed == null) _tip('يُجهَّز الاستماع إليك…');
    try {
      await _qtPrep();
    } catch (_) {
      q.prepping = false;
      if (live()) {
        q.say = '';
        notifyListeners();
      }
      return;
    }
    q
      ..prepping = false
      ..download = null;
    if (!live()) return;
    var exp = const <(int, String)>[];
    try {
      if (me.fine != null) step.keys ??= me.fine!.wordsIn(me.c.surah, step.a, step.b, step.st, step.en);
      exp = await _qtUnits(me, step);
    } catch (_) {
      // (without them the turn still ends when the learner falls quiet for long)
    }
    final need = exp.length;
    if (!live()) return;
    final feed = q.feed!;
    final EarTake take;
    try {
      take = await ear.take(sampleRate: feed.rate, context: q.ctx!);
    } catch (e) {
      if (live()) {
        q.say = '';
        notifyListeners();
        say?.call('${errorWords(e)} ستعمل المهلة يدويًا: ردّد ثم اضغط «التالي».');
      }
      return;
    }
    if (!live()) {
      unawaited(take.cancel().catchError((_) {}));
      return;
    }
    q.take = take;
    // (what the microphone heard while the sheikh recited is dropped, and so is the loudness it learnt from him: on a
    // phone the loudspeaker beside the microphone is far louder than the learner, whose voice was then taken for quiet,
    // so the turn never ended — Ahmad, 19 Dec 2026)
    feed
      ..fresh(keepQueue: false)
      ..sink = take;
    final t0 = _clock();
    var heard = 0, waited = false;
    q.say = 'دورك';
    fill.value = 0;
    _paint();
    _tip(me.last ? 'دورك، وهي الأخيرة: اقرأ وأنا أستمع' : 'دورك: اقرأ وأنا أستمع');
    const shape = [0.5, 0.8, 1.0, 0.8, 0.5];
    void beat() {
      if (!live() || !identical(q.take, take)) return;
      final v = math.min(1.0, feed.rms / math.max(0.02, feed.level)); // what the microphone hears, as it hears it
      levels.value = [for (final k in shape) math.max(2, (10 * v * k).round()).toDouble()];
      q.prog = need > 0 ? heard / need : 0;
      fill.value = math.min(100, (q.prog * 100).round()) / 100;
      final quiet = feed.quietMs;
      if (feed.spoke && ((need > 0 && heard >= 0.8 * need && quiet >= 700) || quiet >= 6000)) {
        _act(me.tk.resume()); // recited and fell quiet: the sheikh goes on
        return;
      }
      if (!feed.spoke && !waited && _clock() - t0 > math.max(15000, 3 * (step.en - step.st))) {
        waited = true;
        _tip('لم أسمعك بعد: اقرأ، أو اضغط «التالي»');
      }
    }

    q.beat = beat;
    if (ticking) q.timer = Timer.periodic(const Duration(milliseconds: 120), (_) => beat());
    try {
      await for (final h in take.chunks) {
        final sounds = [
          for (final id in h.tokens)
            if (id != ear.blank && id != ear.wordBar && id < 37) id,
        ];
        heard = sounds.length;
        if (!identical(q.take, take)) break;
        // where the learner has got to, as in «تسميع»: each sound heard moves the place on when it is one of the next
        // few of the passage (a sound missed or added does not stop it)
        var p = 0;
        for (final x in sounds) {
          for (var j = p; j < math.min(exp.length, p + 4); j++) {
            if (exp[j].$1 == x) {
              p = j + 1;
              break;
            }
          }
        }
        if (live()) {
          final keys = <String>{for (final e in exp.take(p)) e.$2}.toList(), wd = keys.isEmpty ? '' : keys.last;
          if (wd != me.wd || keys.length != me.ph.length) {
            me
              ..ph = keys
              ..wd = wd;
            _follow();
          }
        }
      }
    } catch (_) {
      // (a take that was cancelled)
    }
    if (identical(q.take, take) && live()) {
      // the model's take ended by itself (its time limit): the learner goes on by hand
      _qtStop();
      fill.value = 1;
      _paint();
    }
  }

  /// One beat of the learner's turn (the tests move the time themselves).
  @visibleForTesting
  void turnBeat() => _qt.beat?.call();

  // Ends the learner's turn, if one is running.
  void _qtStop() {
    final q = _qt, take = q.take;
    q.timer?.cancel();
    q
      ..timer = null
      ..beat = null
      ..say = ''
      ..prog = 0
      ..prepping = false
      ..take = null
      ..run += 1;
    q.feed
      ?..sink = null
      ..queue.clear();
    levels.value = const [2, 2, 2, 2, 2];
    if (take != null) unawaited(take.cancel().catchError((_) {}));
  }

  // The session is over: the microphone is let go.
  void _qtClose() {
    final feed = _qt.feed;
    _qt
      ..feed = null
      ..prep = null;
    if (feed != null) unawaited(feed.close().whenComplete(() => out.listening(false)));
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
      // the basmala before a surah's first ayah is heard once in a session, the first time the ayah comes; after that the
      // ayah starts at its own beginning (Ahmad, 22 Dec: «يفترض أن تقال البسملة مرة واحدة في المرة الأولى فقط»)
      final at = me.t.at, basm = step.st == 0 && at != null && at[step.a] != null && withBasmala(me.c.surah, step.a);
      me.from = basm && me.basm ? at[step.a]!.$1 : step.st;
      me.pad = padRound(at, me.fine, me.from, step.en);
      await out.seek(me.from.round() - me.pad.$1); // Fanar's files and moments as they are, with a little room round the passage
      if (!mine()) return;
      await out.play();
      if (basm) me.basm = true;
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
    me.heardFrom = me.from.round() - me.pad.$1;
    me.soundFrom = _clock();
    _tickOn();
    _saying();
    tick();
  }

  /// One look at where the recitation is: the ayah and the word being recited, the bar's line, the end of the
  /// passage, the end of the learner's pause. (Every 40 thousandths of a second while a session goes.)
  void tick() {
    final s = _s;
    if (s == null || s.paused) return;
    final step = s.steps[s.i];
    if (s.phase == 'play') {
      if (s.heardFrom == null) return; // (the next hearing is being made ready: the player still stands where the last one ended)
      final real = out.at, st = s.from, en = step.en == 0 ? double.infinity : step.en, at = s.t.at;
      // in the room round the passage, the page still shows the passage and not its neighbour
      final ms = at == null ? real : math.max(st, math.min(en - 1, real));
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
        if (s.said.add(now)) stats?.ev('ah');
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
      if (real >= en + s.pad.$2 - 30 || out.ended) _passed(s);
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
    // (when [tick] has already gone on to the next hearing, its sound has not begun, or the file is no longer at its end)
    if (s == null || s.heardFrom == null || !out.ended || s.phase != 'play' || s.paused) return;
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
              s.soundFrom = _clock();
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

  /// Fateh's prompt in a reciter's voice (the recitation's following asks it; the web app's fvPrompt): the phrase
  /// («جملة», the reciter's own breath group) that begins with word [word] of ayah [ayah], from that word to the
  /// phrase's end, played once. The reciter is the one chosen for listening when his recitation is timed word by word
  /// in that surah, else the first that is. [ready] is asked just before the sound starts (false: nothing is played),
  /// and [still] while it plays. Nothing is played while a listening or a memorising goes.
  Future<void> phrase(int surah, int ayah, int word, {required bool Function() ready, required bool Function() still}) async {
    if (_s != null) return;
    final have = await recitations.fineSurahs();
    final id = [hz.reciter, ...have.keys].where((id) => id.isNotEmpty && (have[id] ?? const []).contains(surah)).firstOrNull;
    if (id == null) return;
    final (t, f) = await (recitations.track(id, surah), recitations.fine(id, surah)).wait;
    final ws = f?.words[ayah] ?? const <(int, int)>[], i = ws.indexWhere((x) => x.$1 == word);
    if (f == null || i < 0 || t.url.isEmpty) return;
    final st = ws[i].$2, ends = f.ends[ayah] ?? const <int>[];
    final grp = f.groups.where((g) => st >= g.start && st < g.end).firstOrNull;
    final en = grp?.end ?? (ends.isNotEmpty && ends.last >= 0 ? ends.last : (i < ends.length && ends[i] >= 0 ? ends[i] : st));
    // (a prompt from the middle of a phrase starts on its word: the word before is right against it)
    final pad = padRound(t.at, f, st, en), from = grp?.start == st ? st - pad.$1 : st;
    if (_s != null) return;
    await _open(t.url);
    if (_s != null || !ready()) return;
    try {
      await out.rate(1);
      await out.seek(from);
      await out.play();
      while (_s == null && still() && !out.ended && out.at < en + pad.$2) {
        await Future<void>.delayed(const Duration(milliseconds: 40));
      }
    } finally {
      if (_s == null) await out.pause().catchError((_) {});
    }
  }

  // [stay]: another session follows at once, and the bar waits for it as it stands.
  void _stop({bool stay = false}) {
    final s = _s, waited = _stay != null;
    if (!stay) {
      _starts++;
      _stay = null;
    } else {
      _stay = view;
    }
    if (s != null) {
      _close(s);
      _count(s);
    }
    _qtStop();
    _qtClose();
    _ticker?.cancel();
    _ticker = null;
    unawaited(out.pause().catchError((_) {}));
    if (!stay) {
      out.shows(null);
      _hold(false);
    }
    if (s == null) {
      if (waited && !stay) notifyListeners();
      return;
    }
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
      (t, _) = await (recitations.track(id, c.surah), recitations.fine(id, c.surah).then<void>((_) {}, onError: (_) {})).wait; // (all of it before the voice changes)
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
    final then = c.copyWith(reciter: id, swap: true, from: bare ? 1 : from, to: bare ? _ayahs(c.surah) : c.to);
    await start(bare && c.span != null ? then.forSpan(null) : then); // (one without moments cannot play a stretch: the whole surah)
  }

  Reciter? _reciter(String id) {
    for (final r in _list ?? const <Reciter>[]) {
      if (r.id == id) return r;
    }
    return null;
  }

  // The surah and its reciter, for the phone's locked screen. (Ahmad, 29 Dec 2026: the card had no reciter's name.)
  void _saying() {
    final s = _s;
    if (s == null) return;
    final surah = meta.surahName(s.c.surah), part = s.steps[s.i].label, who = _reciter(s.c.reciter)?.short ?? '';
    out.says(surah, [if (who.isNotEmpty) who, if (!part.startsWith(surah)) part].join(' · '));
  }

  void _paint() {
    _follow();
    out.shows(_s == null ? null : !_s!.paused && _s!.phase != 'wait');
    if (_list == null) {
      recitations
          .reciters()
          .then((l) {
            _list = l;
            if (_s?.heardFrom != null) _saying(); // (the reciters' names came after the sound had begun)
            notifyListeners();
          })
          .catchError((_) {});
    }
    notifyListeners();
  }

  /// What the bar says now (nothing: no session).
  PlayerView? get view {
    final s = _s;
    if (s == null) return _stay;
    final step = s.steps[s.i], c = s.c, reciting = s.phase != 'play', q = _qt;
    final span = c.span, many = span != null && span.many(meta);
    final micOn = s.phase == 'wait' && q.say.isNotEmpty && (q.take != null || q.prepping);
    final left = clockWords(
      remainingMs([for (final x in s.steps) TikrarStep(x.kind, 0, 0, x.reps, x.st, x.en)], c.listen ? TikrarOptions(listen: true, speed: num.tryParse(c.speed) ?? 1) : c.tikrar, s.i, s.rep),
    );
    return PlayerView(
      step: span == null ? '${PlayStep.kinds[step.kind]} · ${step.label}' : step.label, // (a stretch's own name needs the line's whole room)
      reciter: _reciter(c.reciter)?.short ?? '',
      phase: s.paused
          ? 'متوقف مؤقتًا'
          : switch (s.phase) {
              'play' => 'استمع',
              'gap' => s.last ? 'ردّد الآن، وهي الأخيرة' : 'ردّد الآن',
              _ when q.say.isNotEmpty => q.take != null ? 'دورك' : 'انتظر',
              _ => s.last ? 'ردّد ثم اضغط «تم»' : 'ردّد ثم اضغط «التالي»',
            },
      say: reciting && !s.paused,
      rep: many && span.times > 1
          ? 'المرة ${ar(span.run)} من ${ar(span.times)}'
          : c.listen && c.times > 1
          ? 'المرة ${ar(c.run)} من ${ar(c.times)}'
          : (step.reps > 1 ? 'المرة ${ar(s.rep + 1)} من ${ar(step.reps)}' : ''),
      // (the first download's progress stands in this line while the turn waits for the model)
      left: micOn && q.take == null && q.download != null
          ? q.download!
          : s.t.at == null
          ? (s.leftNow ?? 'تلاوة غير مزمّنة')
          : (c.listen ? 'الباقي${many ? ' من السورة' : ''} $left' : 'الخطوة ${ar(s.i + 1)} من ${ar(s.steps.length)} · الباقي $left'),
      button: s.phase == 'wait' ? (s.last ? 'تم' : 'التالي') : (s.paused ? 'متابعة' : 'إيقاف مؤقت'),
      sign: s.phase == 'wait' ? 'go' : (s.paused ? 'play' : 'pause'),
      reciting: reciting,
      first: s.i == 0,
      last: s.i >= s.steps.length - 1,
      busy: _busy,
      turns: _qtOn(s),
      mic: !micOn ? '' : (q.take != null ? 'live' : 'prep'),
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
    final turn = s.phase == 'wait' && _qt.take != null, lit = playing || turn; // taking turns: the learner's own reading is followed the same way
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
    final next = Following(now: now, seg: seg, segWords: words, hide: c.hide && !playing && !c.listen, breath: lit ? s.ph.toSet() : const {}, word: lit && s.wd.isNotEmpty ? s.wd : null, turn: turn);
    if (next != following.value) following.value = next;
  }

  // ---------- the listening khatma ----------
  // An ayah counts as heard when it played in «استماع» to (nearly) its end: nine tenths of it. What was really
  // played is kept here as stretches of the file, from where each hearing began to where it stopped.

  void _close(_Session s) {
    final from = s.heardFrom;
    if (from == null) return;
    s.heardFrom = null;
    stats?.heard(math.max(0, _clock() - s.soundFrom));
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
      if (fresh.isNotEmpty) stats?.ev('ah', fresh.length); // (a surah with no moments: its ayat are counted at its end)
    }
    if (fresh.isEmpty) return;
    var first = 0, total = 0;
    for (final n in meta.surahs.keys.toList()..sort()) {
      if (n == s.c.surah) first = total;
      total += meta.surahs[n]!.ayahs;
    }
    mine.listened(
      [for (final a in fresh) first + a - 1],
      total,
      now: DateTime.now().millisecondsSinceEpoch,
      from: first + step.a - 1,
      to: first + step.b - 1,
      begun: s.counted.length == fresh.length,
      surahEnd: meta.surahEndOf,
    );
  }

  /// The app is leaving the screen: what was heard so far is counted.
  void leaving() {
    if (_s != null) _count(_s!);
  }

  @override
  void dispose() {
    stop();
    fill.dispose();
    levels.dispose();
    tip.dispose();
    following.dispose();
    super.dispose();
  }
}
