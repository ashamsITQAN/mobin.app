// What the tests of the recitation stand on: a model that hears what the test tells it to, a microphone the test
// speaks into, and the screen's side of a sitting. The units are the made-up ones of follow_support.dart (not the
// model's own).
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:mobin/data/ayat.dart';
import 'package:mobin/recite/ear.dart';
import 'package:mobin/recite/engine.dart';
import 'package:mobin/recite/follow.dart';
import 'package:mobin/recite/tasmee.dart';

import 'follow_support.dart';

class FakeTake implements EarTake {
  FakeTake(this.rate, this.context);
  final int rate;
  final String context;
  final _out = StreamController<Heard>();
  final pushed = <Int16List>[];
  final recitedSaid = <String>[];
  bool finished = false, cancelled = false;

  /// The heads the take gives when it ends (none: nothing to look over).
  Map<String, Head>? heads;

  @override
  Stream<Heard> get chunks => _out.stream;

  /// The model has heard these tokens so far, the first [settled] of them for good.
  void hear(List<int> tokens, [int? settled, bool isFinal = false]) => _out.add(Heard(tokens, settled ?? tokens.length, isFinal));

  /// The take ends by itself (its time limit).
  Future<void> endByItself() => _out.close();

  @override
  void push(Int16List samples) => pushed.add(samples);

  @override
  Future<Map<String, Head>?> finish() async {
    finished = true;
    if (!_out.isClosed) await _out.close();
    return heads;
  }

  @override
  Future<void> cancel() async {
    cancelled = true;
    if (!_out.isClosed) await _out.close();
  }

  @override
  void recited(int surah, int from, int to) => recitedSaid.add('$surah:$from-$to');
}

class FakeEar implements Ear {
  FakeEar({this.hasKey = true, this.ready = false, this.calibration = '{"contexts":{},"classes":[]}'});
  @override
  bool hasKey;
  @override
  bool ready;
  @override
  String? calibration;

  /// The steps of the first download, each (done, total); and a failure to give instead.
  List<(int, int)> download = const [(0, 100), (50, 100), (100, 100)];
  EarError? fails;

  /// The preparation waits for this before its first step, and for [held] after its last (tests that look at the bar
  /// while the model is made ready).
  Completer<void>? hold, held;
  final takes = <FakeTake>[];
  int sharingOpened = 0;
  Map<String, Head>? headsOfNext;

  /// Called for every take as it opens.
  void Function(FakeTake take)? onTake;

  @override
  Future<void> prepare(void Function(int done, int total) onProgress, {void Function()? onOpening}) async {
    if (fails != null) throw fails!;
    if (hold != null) await hold!.future;
    onProgress(0, 0);
    for (final (d, t) in download) {
      onProgress(d, t);
      await Future<void>.delayed(Duration.zero);
    }
    if (held != null) await held!.future;
    onOpening?.call();
    await Future<void>.delayed(Duration.zero);
    ready = true;
  }

  @override
  int get blank => 0;
  @override
  int get wordBar => 1;
  @override
  String tokenName(int id) => const {31: 'a', 32: 'i', 33: 'u', 34: 'aa', 35: 'ii', 36: 'uu'}[id] ?? 't$id';

  @override
  Future<List<AyahUnits>> units(List<AyahRow> rows) async => [for (final r in rows) unitsOf(r.words)];

  @override
  Future<String> context() async => 'c16_l64';

  @override
  Future<EarTake> take({required int sampleRate, required String context}) async {
    final t = FakeTake(sampleRate, context)..heads = headsOfNext;
    takes.add(t);
    onTake?.call(t);
    return t;
  }

  @override
  Future<EarTake> sample({required String context}) => take(sampleRate: 16000, context: context);

  @override
  Future<void> openSharing() async => sharingOpened++;

  @override
  Future<String> diagnose() async => '{}';
}

class FakeLine implements MicLine {
  final _out = StreamController<Int16List>();
  bool closed = false;
  @override
  int get rate => 16000;
  @override
  Stream<Int16List> get blocks => _out.stream;

  /// [ms] of speech (as loud as [amp] of 32768), or of silence.
  void speak(int ms, {bool loud = true, int amp = 6000}) => _out.add(Int16List(rate * ms ~/ 1000)..fillRange(0, rate * ms ~/ 1000, loud ? amp : 0));

  @override
  Future<void> close() async {
    closed = true;
    unawaited(_out.close());
  }
}

class FakeMic implements Mic {
  EarError? fails;
  final lines = <FakeLine>[];
  FakeLine get line => lines.last;
  @override
  Future<MicLine> open() async {
    if (fails != null) throw fails!;
    final l = FakeLine();
    lines.add(l);
    return l;
  }
}

/// The screen: the pages of the fixture, nine words to a line.
class FakeScreen implements TasmeeScreen {
  FakeScreen(this.data);
  final FollowData data;
  @override
  int page = 1;
  @override
  int get lastPage => 604;
  final shownPages = <int>[];
  int closed = 0, shakes = 0;

  @override
  List<List<String>>? get lines {
    final ws = data.pageWords[page] ?? const <String>[];
    return [for (var i = 0; i < ws.length; i += 9) ws.sublist(i, i + 9 > ws.length ? ws.length : i + 9)];
  }

  @override
  Future<void> show(int p) async {
    shownPages.add(p);
    page = p;
  }

  @override
  void closeWindows() => closed++;
  @override
  String surahName(int surah) => 'سورة ${data.names[surah]}';
  @override
  void shake() => shakes++;
}

/// The units a reader of this ayah would be heard to say (the word bars are not heard).
List<int> said(AyahUnits u) => [
  for (final x in u.units)
    if (x != 1) x,
];

/// Lets everything that is waiting run.
Future<void> settle([int turns = 12]) async {
  for (var i = 0; i < turns; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

/// An engine's answer with one site of class [cls] at word [word] (the word's place among the take's words).
EngineResult engineSays({int? word, String cls = 'vowel_sub', List<int> has = const [31], List<int> heard = const [32], int? wholeWord}) => EngineResult(
  path: const [],
  pathWord: const [],
  sites: [
    if (word != null)
      Site(
        0,
        has,
        word,
        {cls: ClassRead(heard, const [], 0, 0, 0)},
        {
          'strict': (classes: [cls], siteClass: cls),
        },
      ),
  ],
  words: [
    if (wholeWord != null) WordRead(wholeWord, const {'strict': true}),
  ],
  spans: const [],
  shortVowelMedian: null,
  madd: const [],
  qalqalah: const [],
  gemination: const [],
  ll: (logProbs: 0, inter1: 0),
);

Map<String, Head> someHeads() => {
  for (final n in const ['log_probs', 'inter1_log_probs', 'timing_log_probs', 'attr_qalqalah', 'gem']) n: Head(4, 2, Float32List(8)),
};

/// An ayah of the tests' own words (test/fixtures/search.json).
AyahRow fixtureRow(int surah, int ayah) {
  _rows ??= Ayat.parse(File('test/fixtures/search.json').readAsStringSync());
  return _rows!.row('$surah:$ayah')!;
}

Ayat? _rows;
