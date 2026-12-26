// What the tests of the recitation stand on: a model that hears what the test tells it to, a microphone the test
// speaks into, and the screen's side of a sitting. The units are the made-up ones of follow_support.dart (not the
// model's own).
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show PlatformException;
import 'package:mobin/media/sounds.dart';
import 'package:mobin/data/ayat.dart';
import 'package:mobin/recite/ear.dart';
import 'package:mobin/recite/engine.dart';
import 'package:mobin/recite/follow.dart';
import 'package:mobin/recite/tasmee.dart';

import 'follow_support.dart';
import 'mp3_support.dart';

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
/// Waits, in real time, until [done] (what is written to or read from real files), however slow the machine.
Future<void> until(bool Function() done) async {
  for (var i = 0; i < 200 && !done(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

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

/// The device's sound: a voice "recorded" is a few bytes in its file; PCM written is kept as it comes.
class FakeSounds implements Sounds {
  bool denied = false;
  final written = <String, List<int>>{};

  /// What the phone's encoder answers instead of making a video.
  String? videoFails;

  /// The videos made: what was asked, and each picture (null: the one before again).
  final videos = <({String path, int w, int h, int fps, String audio, int from, int to, List<Uint8List?> frames})>[];

  /// The recitations' files: each an MP3 of an hour (test/mp3_support.dart); what was read of them, and the sound each
  /// video was given.
  final read = <(String url, int from, int to)>[];
  final heard = <Uint8List>[];
  late final Uint8List hour = madeMp3(frames: 137813);

  @override
  Future<Uint8List> bytes(String url, int from, int to) async {
    read.add((url, from, to));
    return Uint8List.sublistView(hour, from, to);
  }

  @override
  Future<VideoJob> video(String path, {required int w, required int h, required int fps, required int bitRate, required String audio, required int from, required int to}) async {
    if (videoFails != null) throw PlatformException(code: 'media', message: videoFails);
    final v = (path: path, w: w, h: h, fps: fps, audio: audio, from: from, to: to, frames: <Uint8List?>[]);
    videos.add(v);
    if (audio.endsWith('.mp3')) heard.add(File(audio).readAsBytesSync());
    return _FakeVideo(v.frames, path);
  }

  @override
  Future<VoiceTake> record(String path) async {
    if (denied) throw const SoundError('microphone_denied');
    await File(path).parent.create(recursive: true);
    return _FakeTake(path);
  }

  @override
  Future<SoundWriter> writer(String path, int rate) async {
    File(path).parent.createSync(recursive: true); // (at once: the microphone's first sound is not lost to a slow disk)
    return _FakeWriter(this, path);
  }

  @override
  SoundPlay player() {
    players.add(FakePlay());
    return players.last;
  }

  /// The players handed out, the last one the newest.
  final players = <FakePlay>[];
}

class _FakeTake implements VoiceTake {
  _FakeTake(this.path);
  final String path;
  @override
  Future<bool> stop() async {
    File(path).writeAsBytesSync([1, 2, 3]);
    return true;
  }
}

class _FakeVideo implements VideoJob {
  _FakeVideo(this.frames, this.path);
  final List<Uint8List?> frames;
  final String path;
  @override
  Future<void> frame(Uint8List? rgba) async => frames.add(rgba);
  @override
  Future<bool> close({bool keep = true}) async {
    if (!keep) return false;
    File(path)
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync([0, 0, 0, 24, ...'ftypmp42'.codeUnits]);
    return true;
  }
}

class _FakeWriter implements SoundWriter {
  _FakeWriter(this.s, this.path);
  final FakeSounds s;
  final String path;
  final bytes = <int>[];
  @override
  void add(Int16List block) => bytes.addAll(block.buffer.asUint8List(block.offsetInBytes, block.lengthInBytes));
  @override
  Future<bool> close() async {
    if (bytes.isEmpty) return false;
    File(path).writeAsBytesSync(bytes);
    s.written[path] = bytes;
    return true;
  }
}

class FakePlay implements SoundPlay {
  final _at = StreamController<Duration>.broadcast(), _on = StreamController<bool>.broadcast(), _end = StreamController<void>.broadcast();

  /// The sound is heard to its end.
  void finish() {
    _on.add(false);
    _end.add(null);
  }

  @override
  Stream<void> get ended => _end.stream;
  @override
  Future<Duration?> load(String path) async => const Duration(seconds: 12);
  @override
  Stream<Duration> get position => _at.stream;
  @override
  Stream<bool> get playing => _on.stream;
  @override
  Future<void> play() async => _on.add(true);
  @override
  Future<void> pause() async => _on.add(false);
  @override
  Future<void> seek(Duration to) async => _at.add(to);
  @override
  Future<void> dispose() async {
    await _at.close();
    await _on.close();
    await _end.close();
  }
}
