// One sitting of «تسميع»: the microphone until the reader ends it, as a run of takes. This is the web app's own
// (public/index.html: qlReady, folStart, folTake, micTap, takeEnd, folCut, folJudge, folPaint, folPageOn, folStop),
// step for step and word for word, over the following of follow.dart.
//
// The model hears and the following finds the place; the page shows the words as they are read. Nothing here judges a
// recitation. The places to look at again come only from the documented engine (engine.dart), run on a whole take
// after it has ended, with the loaded model's own thresholds: never from what was heard while the take ran.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../media/sounds.dart';
import '../data/stats.dart';
import '../data/ayat.dart';
import '../data/mine.dart';
import '../data/plans.dart' show stretchesOf;
import '../data/store.dart';
import '../ui/colors.dart' show ar;
import 'ear.dart';
import 'engine.dart';
import 'follow.dart';
import 'mic_feed.dart';

/// What the recitation asks of the screen it runs on.
abstract class TasmeeScreen {
  /// The page the mushaf is open at, and the last page there is.
  int get page;
  int get lastPage;

  /// The words drawn on the page in sight ("2:7:3"), line by line as printed (a line of a surah's title has none);
  /// null while the page is not read yet.
  List<List<String>>? get lines;

  /// Brings a page with no turning.
  Future<void> show(int page);

  /// Whatever window is open is put away: the page is the reader's.
  void closeWindows();

  String surahName(int surah);

  /// The alert a reader feels.
  void shake();
}

/// A place the engine gave to look at again, as the review list says it.
@immutable
class Flag {
  const Flag(this.cls, this.text, this.where, this.has, this.heard);

  /// The engine's class of the site (`vowel_sub`, `cons_del` …), or `word`.
  final String cls;

  /// The word as written, and its ayah by name.
  final String text, where;

  /// What the ayah has there and what was heard, in words; null for a whole word.
  final String? has, heard;
}

/// What the page wears while a recitation is on: the words read, the word reached, the places to look at again; and,
/// when the reader hides the ayat, which words are in sight (the web app's folPaint and its `body.ts-on` rules).
@immutable
class ReciteLit {
  const ReciteLit({
    required this.hide,
    required this.noMark,
    required this.done,
    required this.skipped,
    required this.full,
    required this.flagged,
    required this.hints,
    required this.now,
    required this.order,
    required this.from,
    required this.fromWord,
  });

  /// The words are hidden until they are read, and the ayat's numbers with them.
  final bool hide, noMark;

  /// The stretch read of each ayah: its first and last word.
  final Map<String, List<int>> done;
  final Set<String> skipped, full, flagged, hints;

  /// The word reached ("2:7:3"), or empty.
  final String now;

  /// The place of every ayah in the mushaf, and where the reading began: the ayah and its first word read.
  final Map<String, int> order;
  final int? from;
  final int fromWord;

  String get nowAyah => now.isEmpty ? '' : now.substring(0, now.lastIndexOf(':'));

  /// Has this word been read?
  bool read(String ayah, int n) {
    final r = done[ayah];
    return r != null && n >= r[0] && n <= r[1] && !skipped.contains('$ayah:$n');
  }

  /// Does it lie before where the reading began? (It is no part of this reading: it stays in sight.)
  bool before(String ayah, num n) {
    final f = from, g = order[ayah];
    return f != null && g != null && (g < f || (g == f && n < fromWord));
  }

  /// Is the word ("2:7:3") written on the page now?
  bool wordShown(String word) {
    final i = word.lastIndexOf(':');
    if (!hide || i < 0) return true;
    final ayah = word.substring(0, i), n = int.parse(word.substring(i + 1));
    return read(ayah, n) || hints.contains(word) || before(ayah, n);
  }

  /// Is the number of this ayah drawn now?
  bool markShown(String ayah) => !(hide && noMark) || full.contains(ayah) && done.containsKey(ayah) || before(ayah, double.infinity);
}

/// «السكوت قبل التلقين بالصوت»: the seconds of silence before Fateh's prompt in a reciter's voice (store tsvoicew).
String tsVoiceWait(Store store) {
  final v = store.get('tsvoicew', '5');
  return const ['3', '5', '8'].contains(v) ? v : '5';
}

/// A take's heads and what the ayat have, for the engine.
class EngineJob {
  const EngineJob(this.heads, this.calibration, this.context, this.units, this.words);
  final Map<String, Head> heads;
  final Map<String, dynamic> calibration;
  final String context;
  final List<int> units, words;
}

EngineResult _engine(EngineJob j) => runEngine(heads: j.heads, calibration: j.calibration, context: j.context, units: j.units, words: j.words, sets: const ['strict']);

/// The documented engine away from the screen's own thread, so that the page stays responsive.
Future<EngineResult> engineAside(EngineJob job) => Isolate.run(() => _engine(job));

/// The engine's classes in the reader's words. They describe what was heard beside what the ayah has, and say nothing
/// more.
const flagNames = {
  'vowel_sub': 'حركة مكان حركة',
  'vowel_del': 'حركة لم تُسمع',
  'vowel_ins': 'حركة زائدة',
  'short_to_long': 'حركة قصيرة سُمعت ممدودة',
  'long_to_short': 'حرف مد سُمع قصيرًا',
  'cons_sub': 'حرف مكان حرف',
  'cons_del': 'حرف لم يُسمع',
  'word': 'الكلمة',
};

String flagWhy(Flag f) => f.cls == 'word' ? 'قد تحتاج هذه الكلمة مراجعة: ما سُمع لا يوافقها تمامًا.' : 'قد يحتاج مراجعة · ${flagNames[f.cls] ?? f.cls}: سُمع «${f.heard}» وفي الآية «${f.has}».';

const _errorWords = {
  'needs_connection': 'اتصل بالإنترنت ثم حاول مرة أخرى.',
  'download_failed': 'تعذّر التنزيل الآن؛ حاول لاحقًا.',
  'microphone_denied': 'لم يُسمح باستعمال الميكروفون. اسمح به من إعدادات الجهاز ثم حاول.',
  'microphone_unavailable': 'لا يوجد ميكروفون متاح على هذا الجهاز.',
  'storage_full': 'لا توجد مساحة كافية لتنزيل النموذج.',
  'runtime_unsupported': 'هذا الجهاز لا يدعم تشغيل النموذج.',
  'interrupted': 'انقطعت التلاوة؛ ابدأ من جديد.',
  'invalid_key': 'التسميع غير مفعّل في هذه النسخة.',
  'server_rejected': 'التسميع غير متاح في الوقت الحالي.',
};

/// What is said of a failure (the SDK's code in brackets when it has no words of its own here).
String errorWords(Object? e) => e is EarError ? (_errorWords[e.code] ?? 'تعذّر تشغيل التسميع${e.code.isEmpty ? '' : ' (${e.code})'}.') : 'تعذّر تشغيل التسميع.';

class _Session {
  _Session(this.t0);
  final int t0;
  int ended = 0, judged = 0;
  String kind = 'r';
  final flags = <String, List<Flag>>{};
  final jobs = <Future<void>>[];
}

class Tasmee extends ChangeNotifier implements FollowHost {
  Tasmee({
    required this.ear,
    required this.mic,
    required this.store,
    required this.ayat,
    required this.screen,
    this.mine,
    this.awake,
    this.judge = engineAside,
    this.clock,
    this.today,
    this.ticking = true,
    this.sample = false,
    this.planned,
    this.sounds,
    this.soundFiles,
    this.told,
    this.voice,
  });

  /// Fateh's prompt in a reciter's voice (store tsvoice): the phrase that begins with a word ("2:7:3" as surah, ayah
  /// and word), from that word to the phrase's end, played once. [ready] is asked just before the sound starts (false:
  /// nothing is played; true: the microphone is silent from then), and [still] while it plays.
  final Future<void> Function(int surah, int ayah, int word, {required bool Function() ready, required bool Function() still})? voice;
  int? _fvPos;
  bool _fvBusy = false;

  /// A sitting kept moved the wird of the recorded khatma or of revision (the web app's planAuto): the words to say.
  final void Function(List<String> said)? planned;

  /// «تسجيل جلساتي على هذا الجهاز» (store tsrec): the session is written as it is heard, and kept with it.
  final Sounds? sounds;
  final SoundFiles? soundFiles;

  /// What became of the recording, said for a while (the web app's toast(recSaid, 9000)).
  final void Function(String words)? told;
  SoundWriter? _rec;
  String? _recPath;
  bool _recFailed = false;

  static const recSaid = {
    'saved': 'حُفظ تسجيل الجلسة على هذا الجهاز. تجده في «مساحتي» ← «الجلسات».',
    'nosession': 'لم يُحفظ التسجيل: يُحفظ مع الجلسة، ولا تُحفظ الجلسة إلا إذا تعرّف التطبيق على آية كاملة قرأتها من أولها إلى آخرها.',
    'empty': 'لم يُحفظ التسجيل: لم يصل من الميكروفون صوت يُسجَّل.',
    'norec': 'لم يُحفظ التسجيل: لم يبدأ التسجيل الصوتي على هذا الجهاز.',
    'failed': 'لم يُحفظ التسجيل: تعذّر حفظه في ذاكرة هذا الجهاز.',
  };

  final Ear ear;
  final Mic mic;
  final Store store;
  final AyatSource ayat;
  final TasmeeScreen screen;
  final Mine? mine;

  /// Keeps the screen lit while a sitting lasts.
  final void Function(bool hold)? awake;
  final Future<EngineResult> Function(EngineJob job) judge;

  /// A clock in milliseconds, and the date in milliseconds (the device's own when none is given).
  final double Function()? clock;
  final int Function()? today;

  /// Whether the sitting keeps its own time (the prompt after six seconds, the imam's page); the tests call [tick].
  final bool ticking;

  /// A sample recitation of the model's own in place of the microphone (checks only).
  final bool sample;

  late final Follow follow = Follow(this);
  final _watch = Stopwatch()..start();

  // ---------- what the bar shows ----------
  /// The recitation is on (its bar stands at the foot of the screen).
  bool get on => follow.on;

  /// The record button: "wait" while the model is made ready (shown, not yet to be pressed), "go", or "" for hidden.
  String begin = '';
  String status = '';

  /// The microphone is open: the red dot beside the status.
  bool live = false;

  /// The model's first download, 0 to 1; null: no line of progress.
  double? progress;

  /// The places to look at again, by word (of the sitting the bar shows).
  Map<String, List<Flag>> get flags => _session?.flags ?? const {};
  _Session? _session;

  /// The alert on the bar, and its «انتقل إليه».
  bool get astray => follow.awayBar;
  bool get canJump => !follow.jumpHidden && !follow.imam;
  bool get imam => follow.imam;

  /// The ayat are hidden until read (the imam's are always in sight; the setting kept is not changed by him).
  bool get hide => follow.hide;

  /// What the page wears now; null while no recitation is on.
  ReciteLit? lit;

  final _hints = <String>{};
  final _hintTimers = <Timer>[];
  bool _turning = false, _held = false;
  ({int pos, String k})? _pageNext;
  Timer? _ticker;
  String _kind = 'r';

  // ---------- the microphone ----------
  MicFeed? _feed;
  EarTake? _take;
  Future<Map<String, Head>?>? _ending;
  double? _loudAt;
  bool _sitting = false, _left = false;

  /// How long the microphone has been quiet, in milliseconds (for the tests).
  double get quietMs => _feed?.quietMs ?? 0;

  /// The reader's choices, as the settings keep them. (Called when a recitation begins and when the settings change.)
  void choices() {
    final f = follow;
    final hide = store.get('tshide', '1') == '1';
    if (f.imam) {
      f.keptHide = hide;
    } else {
      f.hide = hide;
    }
    f
      ..strict = store.get('tsstrict', '0') == '1'
      ..hints = store.get('tshint', '1') == '1'
      ..feedback = store.get('tsfb', '1') == '1';
    if (f.strict) f.jumpHidden = true; // (strict recitation: no going on past what is not read)
    if (on) {
      _kind = f.hide ? 'h' : 'r';
      paint(false);
    }
  }

  void _say(String t) {
    status = t;
    notifyListeners();
  }

  void _fSay(String t) {
    if (!follow.imam) _say(t); // what the following says to a reader: nothing of it to the imam in his prayer
  }

  void _beginIs(String st) {
    begin = st;
    if (st.isNotEmpty) live = false;
    notifyListeners();
  }

  // ---------- FollowHost ----------
  @override
  int get page => screen.page;
  @override
  List<int> get pages => [screen.page];

  @override
  bool inSight(String word) => screen.lines?.any((l) => l.contains(word)) ?? false;

  @override
  String? lineStart(String word, int up) {
    final lines = screen.lines;
    if (lines == null) return null;
    final i = lines.indexWhere((l) => l.contains(word));
    if (i < 0) return null;
    for (var j = math.max(0, i - up); j <= i; j++) {
      if (lines[j].isNotEmpty) return lines[j].first; // (a line of a surah's title has no words)
    }
    return null;
  }

  @override
  String surahName(int surah) => screen.surahName(surah);
  @override
  void say(String text) => _say(text);
  @override
  void bar() => notifyListeners();
  @override
  void shake() => screen.shake();
  @override
  double get now => clock?.call() ?? _watch.elapsedMicroseconds / 1000;

  @override
  void hint(List<String> words, int ms) {
    _hints.addAll(words);
    paint(false);
    late final Timer t;
    t = Timer(Duration(milliseconds: ms), () {
      _hintTimers.remove(t);
      _hints.removeAll(words);
      if (on) paint(false);
    });
    _hintTimers.add(t);
  }

  @override
  void recited(int surah, int from, int to) => _take?.recited(surah, from, to);

  /// The words shown have changed; [move]: the word reached is brought into sight, the page coming when it is on
  /// another.
  @override
  void paint(bool move) {
    if (!on) return;
    final f = follow, g1 = f.g1;
    // (Fateh, after the page was brought for him at its last word: the first word of the new page is the one lit)
    final next = _pageNext, nowK = f.imam && next != null && next.pos == f.pos ? next.k : f.now;
    lit = ReciteLit(
      hide: f.hide,
      noMark: f.hide && store.get('tsmark', '0') == '1',
      done: Map.of(f.done),
      skipped: Set.of(f.skipW),
      full: Set.of(f.full),
      flagged: flags.keys.toSet(),
      hints: Set.of(_hints),
      now: nowK,
      order: f.ix,
      // Where the reading began (the first ayah reached, from its first word read): what comes before it on the page
      // is not part of this reading, so with the words hidden it stays in sight rather than leaving the page blank.
      from: g1,
      fromWord: g1 == null ? 0 : (f.done['${f.rows[g1].surah}:${f.rows[g1].ayah}'] ?? const [1])[0],
    );
    notifyListeners();
    if (!move || nowK.isEmpty || _turning || inSight(nowK)) return;
    // the reading is on another page: it comes (an ayah may run on to the page after the one it starts on)
    final g = f.ix[nowK.substring(0, nowK.lastIndexOf(':'))], row = g == null ? null : f.rows[g];
    _bring(row != null && row.page != screen.page ? row.page : math.min(screen.lastPage, screen.page + 1));
  }

  void _bring(int page) {
    _turning = true;
    screen.show(page).whenComplete(() {
      _turning = false;
      paint(false);
    });
  }

  // ---------- the model made ready ----------
  Future<void> _ready() async {
    if (ear.ready) return;
    if (!ear.hasKey) throw const EarError('invalid_key');
    _say('جارٍ تجهيز النموذج…');
    await ear.prepare(
      (done, total) {
        // (the line of progress comes with the download's first word, empty until its size is known: as on the web)
        if (total <= 0) {
          progress ??= 0;
          notifyListeners();
          return;
        }
        progress = done / total;
        _say('تنزيل نموذج التسميع لأول مرة (مرة واحدة فقط): ${ar((done / total * 100).round())}٪ — انتظر حتى يكتمل.');
      },
      onOpening: () {
        progress = null;
        _say('جارٍ فتح النموذج…');
      },
    );
    progress = null;
  }

  // The whole mushaf as one run of the model's sound units, from the SDK's reference.
  Future<void> _index() async {
    if (follow.indexed) return;
    _say('جارٍ تجهيز فهرس المواضع…');
    final rows = (await ayat.load()).rows, got = await ear.units(rows);
    await Future<void>.delayed(Duration.zero); // (the words above are drawn before the table is made)
    follow.index(rows, got, blank: ear.blank, wordBar: ear.wordBar);
  }

  /// «تسميع» in the top bar: the recitation begins; pressed again, it ends.
  Future<void> toggle() => on ? stop() : start();

  Future<void> start() async {
    if (on) return;
    screen.closeWindows();
    choices();
    follow.begin();
    if (!_held) {
      _held = true;
      awake?.call(true);
    }
    _session = null;
    status = '';
    _pageNext = null;
    _beginIs('wait');
    paint(false);
    if (ticking) _ticker ??= Timer.periodic(const Duration(milliseconds: 500), (_) => tick());
    final ready = ear.ready && follow.indexed;
    try {
      await _ready();
      await _index();
      if (!on) return;
      // the microphone starts from the reader's own press: when the model had to be made ready first, they press once more
      if (ready) {
        unawaited(_sit());
      } else {
        _say('جاهز. اضغط الزر الأحمر «ابدأ التلاوة» واسمح بالميكروفون.');
        _beginIs('go');
      }
    } catch (e) {
      progress = null;
      _beginIs('');
      _say(errorWords(e));
    }
  }

  /// The red button «ابدأ التلاوة».
  void pressBegin() {
    if (!on || !ear.ready || !follow.indexed || _sitting || begin != 'go') return;
    follow.again();
    unawaited(_sit());
  }

  /// The eye: the ayat hidden until read, or in sight.
  void setHide(bool v) {
    if (follow.imam) {
      // (in Fateh, for this sitting only: the setting kept is not changed)
      follow.hide = v;
      paint(false);
    } else {
      store.set('tshide', v ? '1' : '0');
      choices();
    }
    notifyListeners();
  }

  void setImam(bool v) {
    if (v == follow.imam) return;
    _fvPos = null;
    follow.setImam(v);
    choices();
    paint(false);
    notifyListeners();
  }

  /// «انتقل إليه»: on to the other place the reading matches.
  void jump() => follow.jump();

  // End the running take here; it is looked over only when it holds whole ayat from a start to a stop.
  void _takeEnd(bool judge) {
    final tk = follow.take, ses = _take;
    if (tk == null || tk.ended || ses == null) return;
    follow.endTake(judge);
    _feed
      ?..sink = null
      ..fresh();
    _ending = ses.finish();
  }

  void _cut() {
    final feed = _feed;
    if (feed == null) return;
    final j = follow.cutNow(feed.quietMs, feed.spoke);
    if (j != null) _takeEnd(j);
  }

  // One sitting: the microphone until the reader ends it, as a run of takes.
  Future<void> _sit() async {
    if (_sitting) return;
    _sitting = true;
    final f = follow;
    _left = false;
    begin = '';
    f.sitting();
    final sitting = _session = _Session(today?.call() ?? DateTime.now().millisecondsSinceEpoch);
    _kind = f.hide ? 'h' : 'r';
    _pageNext = null;
    paint(false);
    try {
      final context = await ear.context();
      if (!sample) {
        _loudAt = null;
        _feed = MicFeed(await mic.open(), onLoud: () => _loudAt = now);
        await _recStart(sitting.t0, _feed!);
      }
      _fSay('أسمعك… اقرأ من أي موضع في المصحف.');
      live = true;
      notifyListeners();
      var said = false;
      while (on) {
        final ses = sample ? await ear.sample(context: context) : await ear.take(sampleRate: _feed!.rate, context: context);
        _take = ses;
        _ending = null;
        final tk = f.newTake(context);
        _feed?.to(ses);
        await for (final h in ses.chunks) {
          f.heard(h.tokens, h.settled, h.isFinal);
          if (!said && f.pos != null) {
            said = true;
            _fSay('أتابعك. تظهر الكلمات كلما قرأتها.');
          }
          _cut();
        }
        _feed?.sink = null;
        if (sample && _ending == null) {
          tk.endPos = f.pos;
          tk.judge = f.feedback && tk.startPos != null;
          _ending = ses.finish();
        }
        final ending = _ending;
        if (ending == null) break; // the take ended by itself: its time limit, or the app was put away
        final heads = await ending;
        if (tk.judge && heads != null) {
          final job = _judge(sitting, tk, heads);
          sitting.jobs.add(job);
          if (sample) await job;
        }
        if (sample || _left) break;
      }
      if (on) {
        _say(f.g1 != null ? 'انتهت التلاوة.' : 'انتهت التلاوة ولم أتعرّف على موضع.');
        _beginIs('go');
      }
    } catch (e) {
      if (e is! EarError || e.code != 'cancelled') {
        _say(errorWords(e));
        _beginIs(ear.ready ? 'go' : '');
        live = false;
      }
    }
    _take = null;
    f.take = null;
    final rec = await _micClose();
    sitting
      ..ended = today?.call() ?? DateTime.now().millisecondsSinceEpoch
      ..kind = _kind;
    final read = f.gs, notes = f.notes, hints = f.hinted;
    f.gs = {};
    _sitting = false;
    notifyListeners();
    // (what the last take gave to look at again is kept with the session: it is waited for, but never for long)
    await Future.wait(sitting.jobs).timeout(const Duration(seconds: 20), onTimeout: () => const []);
    _keep(sitting, read, notes, hints);
    final kept = await _recKeep(rec, read.isEmpty ? null : sitting.t0);
    if (Tasmee.recSaid[kept] case final words?) told?.call(words);
  }

  // The recording begins with the microphone, when the reader keeps them (the web app's recStart).
  Future<void> _recStart(int t0, MicFeed feed) async {
    _rec = null;
    _recFailed = false;
    final files = soundFiles, s = sounds;
    if (store.get('tsrec', '0') != '1' || s == null || files?.dir == null) return;
    final path = _recPath = '${files!.dir!.path}/recordings/.taking-$t0.m4a';
    try {
      final w = _rec = await s.writer(path, feed.rate);
      feed.tap = w.add;
    } catch (_) {
      _recFailed = true;
    }
  }

  // says what became of the recording: "" (none was asked for), "saved", "nosession", "empty", "norec" or "failed"
  Future<String> _recKeep(Future<bool>? closing, int? t0) async {
    final path = _recPath, failed = _recFailed;
    _recPath = null;
    _recFailed = false;
    if (closing == null) return failed ? (t0 == null ? '' : 'norec') : '';
    var any = false;
    try {
      any = await closing;
    } catch (_) {}
    final f = path == null ? null : File(path);
    if (t0 == null) {
      if (f != null && await f.exists()) await f.delete();
      return any ? 'nosession' : '';
    }
    if (!any) {
      if (f != null && await f.exists()) await f.delete();
      return 'empty';
    }
    try {
      await f!.rename(soundFiles!.recording('$t0')!.path);
      return 'saved';
    } catch (_) {
      return 'failed';
    }
  }

  Future<Future<bool>?> _micClose() async {
    final feed = _feed, rec = _rec;
    _feed = null;
    _rec = null;
    await feed?.close();
    return rec?.close();
  }

  // One session of the reader's activity, if at least one whole ayah was read (the web app's actSave).
  void _keep(_Session s, Set<int> read, int notes, int hints) {
    if (read.isEmpty) return;
    unawaited(stats?.session(math.max(1, ((s.ended - s.t0) / 1000).round()), {...read}));
    mine?.session(
      t0: s.t0,
      seconds: math.max(1, ((s.ended - s.t0) / 1000).round()),
      kind: s.kind,
      ayat: read,
      total: follow.rows.length,
      notes: notes,
      judged: s.judged,
      hints: hints,
      flagged: s.flags.keys.toList(),
      flags: [
        for (final e in s.flags.entries)
          for (final x in e.value) [e.key, x.cls, x.has ?? '', x.heard ?? '', x.text],
      ],
      now: s.ended,
    );
    // the recorded khatma's wird (words shown) or revision's (hidden), as far as this sitting read it
    final said = mine?.planAuto(s.kind, stretchesOf(read), now: s.ended);
    if (said != null) planned?.call(said);
  }

  String _token(int id) {
    final name = ear.tokenName(id);
    return const {'a': 'فتحة', 'i': 'كسرة', 'u': 'ضمة', 'aa': 'ألف مد', 'ii': 'ياء مد', 'uu': 'واو مد'}[name] ?? name;
  }

  static final _stopMark = RegExp('[\u06d6-\u06dc]');

  // A take that ended is looked over by the documented engine, with the loaded model's own thresholds.
  Future<void> _judge(_Session into, Take tk, Map<String, Head> heads) async {
    try {
      final f = follow, cal = ear.calibration;
      if (cal == null) return; // without the model's own thresholds nothing is looked over
      final g1 = f.ug[tk.startPos!], g2 = f.ug[tk.endPos! - 1];
      if (g2 - g1 > 7 || tk.endPos! - tk.startPos! > 520) return;
      final got = await ear.units(f.rows.sublist(g1, g2 + 1));
      final units = <int>[], words = <int>[], owner = <({int g, String key, String text, bool joined})>[];
      var base = 0; // the units of each ayah in turn, as the reference gives them
      for (var g = g1; g <= g2; g++) {
        final u = got[g - g1], row = f.rows[g], extra = math.max(0, u.wordCount - row.words.length);
        if (units.isNotEmpty) {
          units.add(ear.wordBar);
          words.add(base - 1);
        }
        for (var k = 0; k < u.units.length; k++) {
          units.add(u.units[k]);
          words.add(base + u.words[k]);
        }
        // (a word that carries a stop mark may be read with its stop, its ending changed: a correct reading, as at the
        //  end of an ayah joined to the next, so nothing is shown inside it)
        for (var w = 0; w < u.wordCount; w++) {
          final at = math.max(0, w - extra), text = at < row.words.length ? row.words[at] : '';
          owner.add((g: g, key: '${row.surah}:${row.ayah}:${at + 1}', text: text, joined: (g < g2 && w == u.wordCount - 1) || _stopMark.hasMatch(text)));
        }
        base += u.wordCount;
      }
      if (heads['log_probs']!.frames == 0) return;
      final r = await judge(EngineJob(heads, jsonDecode(cal) as Map<String, dynamic>, tk.context, units, words));
      final found = <({({int g, String key, String text, bool joined}) o, String cls, List<int>? has, List<int>? heard})>[];
      for (final st in r.sites) {
        final c = st.flagged['strict']?.siteClass, o = st.word >= 0 && st.word < owner.length ? owner[st.word] : null;
        if (c != null && o != null && !o.joined) found.add((o: o, cls: c, has: st.window, heard: st.classes[c]!.alternative)); // the last word of an ayah joined to the next is left alone
      }
      for (final w in r.words) {
        final o = w.word >= 0 && w.word < owner.length ? owner[w.word] : null;
        if (w.flagged['strict'] == true && o != null && !o.joined && !found.any((x) => x.o == o)) found.add((o: o, cls: 'word', has: null, heard: null));
      }
      into.judged += g2 - g1 + 1;
      for (final x in found) {
        (into.flags[x.o.key] ??= []).add(Flag(x.cls, x.o.text, f.name(x.o.g), x.has?.map(_token).join(' '), x.heard == null ? null : (x.heard!.isEmpty ? 'لا شيء' : x.heard!.map(_token).join(' '))));
      }
      if (!identical(into, _session)) return;
      f.judged = into.judged;
      paint(false);
      notifyListeners();
    } catch (e) {
      debugPrint('[engine] $e');
    }
  }

  /// Every half second while a recitation is on: the prompt after six seconds of silence (time to think before the
  /// next word is shown), and the imam's next page once he has stopped on the last word of a page.
  void tick() {
    final f = follow;
    if (!on || _feed == null) return;
    final loud = _loudAt, t = now;
    if (f.pos != null && (f.away == null || f.away!.hold) && loud != null && t - loud >= 6000) f.hint();
    _pageOn();
    _voiceOn();
  }

  // Fateh's prompt in a reciter's voice (Ahmad, 19 Dec 2026; the web app's FV): when the imam has fallen quiet for the
  // time chosen while reading (not after a takbir: the place is then held until he reads on, so no sound comes in the
  // bowing or the prostration), the phrase that begins with the next word is played once, from that word to the
  // phrase's end: at the end of an ayah, the first phrase of the next. While it plays the microphone gives silence, so
  // the reciter is never followed as the imam.
  void _voiceOn() {
    final f = follow, p = f.pos, loud = _loudAt, feed = _feed, v = voice;
    if (v == null || !f.imam || store.get('tsvoice', '0') != '1' || feed == null || _fvBusy || p == null || p >= f.n || f.away != null || f.tbHold || loud == null) return;
    if (_fvPos == p || now - loud < int.parse(tsVoiceWait(store)) * 1000) return;
    _fvPos = p; // (once at a place)
    _fvBusy = true;
    final r = f.rows[f.ug[p]];
    var muted = false;
    v(
      r.surah,
      r.ayah,
      f.uw[p] + 1,
      ready: () {
        // (the reading went on while the files were read)
        if (!on || !f.imam || f.pos != p || !identical(_feed, feed)) return false;
        feed.mute = muted = true;
        return true;
      },
      still: () => on && identical(_feed, feed),
    ).catchError((Object e) => debugPrint('[fateh voice] $e')).whenComplete(() {
      _fvBusy = false;
      if (!muted) return;
      feed.mute = false;
      if (identical(_feed, feed)) _loudAt = now;
    });
  }

  // Fateh only: an imam who reads a page in each rak'ah and stops on the last word of a page cannot turn it in prayer,
  // and may not hold the next page in memory: once he has stopped (two seconds without a sound), the next page comes
  // and its first word is lit, where he will go on from.
  void _pageOn() {
    final f = follow, p = f.pos, loud = _loudAt;
    if (!f.imam || _turning || p == null || p <= 0 || p >= f.n || loud == null || now - loud < 2000) return;
    if (f.ug[p] == f.ug[p - 1] && f.uw[p] == f.uw[p - 1]) return; // (in the middle of a word)
    final r = f.rows[f.ug[p]], k = '${r.surah}:${r.ayah}:${f.uw[p] + 1}';
    if (_pageNext?.pos == p) return; // brought already
    if (inSight(k) || f.now.isEmpty || !inSight(f.now)) return; // the next word is in sight already, or the reading is not on the page shown
    _pageNext = (pos: p, k: k);
    _bring(f.uw[p] == 0 ? r.page : math.min(screen.lastPage, screen.page + 1));
  }

  /// The square button, or «تسميع» pressed again: the sitting ends.
  Future<void> stop() async {
    if (!on) return;
    final f = follow, ses = _take, tk = f.take;
    f.on = false;
    if (_held) {
      _held = false;
      awake?.call(false);
    }
    if (ses != null && tk != null && !tk.ended) {
      if (sample) {
        unawaited(ses.cancel());
      } else {
        _takeEnd(true);
      }
    }
    f.stop();
    live = false;
    begin = '';
    progress = null;
    lit = null;
    _ticker?.cancel();
    _ticker = null;
    for (final t in _hintTimers) {
      t.cancel();
    }
    _hintTimers.clear();
    _hints.clear();
    notifyListeners();
  }

  /// The app was put away while the microphone was open: the take ends there and the microphone is let go, as a
  /// take ends by itself when a web page is hidden; the bar stays, with «ابدأ التلاوة» to go on.
  void leaving() {
    if (!on || !_sitting || sample) return;
    _left = true;
    if (follow.take == null || follow.take!.ended) return;
    _takeEnd(true);
  }

  bool _gone = false;

  @override
  void notifyListeners() {
    if (!_gone) super.notifyListeners(); // (a sitting may still be closing after the screen has gone)
  }

  @override
  void dispose() {
    _gone = true;
    follow.on = false;
    _ticker?.cancel();
    for (final t in _hintTimers) {
      t.cancel();
    }
    unawaited(_micClose());
    super.dispose();
  }
}
