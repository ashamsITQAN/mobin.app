// What the recitation needs of a model that hears: its units, its takes, and the microphone. The screens and the
// following know only these; Quran Lab's SDK stands behind them on a phone (quranlab_ear.dart, phone_mic.dart), and a
// stand-in in the tests.
//
// The model hears and reports what it heard. Nothing here judges a recitation: the following (follow.dart) finds the
// place with what was heard, and the places to look at again come only from the documented engine (engine.dart), run
// on a whole take after it has ended.
import 'dart:typed_data';

import '../data/ayat.dart';
import 'engine.dart';
import 'follow.dart';

/// A failure with the SDK's own code (`needs_connection`, `microphone_denied`, `invalid_key` …).
class EarError implements Exception {
  const EarError(this.code, [this.message = '']);
  final String code, message;
  @override
  String toString() => 'EarError($code${message.isEmpty ? '' : ': $message'})';
}

/// What the model heard of a take so far: the ids of its tokens, how many of them will not change any more, and
/// whether this is the take's last word.
class Heard {
  const Heard(this.tokens, this.settled, this.isFinal, [this.text = '']);
  final List<int> tokens;
  final int settled;
  final bool isFinal;
  final String text;
}

/// One take of the model.
abstract class EarTake {
  Stream<Heard> get chunks;

  /// Audio of the app's own microphone: mono, 16 bits, at the rate the take was opened with.
  void push(Int16List samples);

  /// Ends the take: its whole heads, for the engine (null when the take gave none).
  Future<Map<String, Head>?> finish();
  Future<void> cancel();

  /// The ayat this take recited (the app follows the place, so it tells the SDK rather than have it search).
  void recited(int surah, int from, int to);
}

abstract class Ear {
  /// False when this build carries no key: the recitation is not set up in it.
  bool get hasKey;

  /// The model is open.
  bool get ready;

  /// Makes the client and opens the model; the first time downloads it (about 56 MB), telling [onProgress], and
  /// [onOpening] once it is all on the phone and is being opened.
  Future<void> prepare(void Function(int done, int total) onProgress, {void Function()? onOpening});

  int get blank;
  int get wordBar;
  String tokenName(int id);

  /// The expected units of every ayah of [rows], in order.
  Future<List<AyahUnits>> units(List<AyahRow> rows);

  /// The context (the response time) takes run in now.
  Future<String> context();

  /// The loaded model's own thresholds, as text; null: nothing may be looked over.
  String? get calibration;

  Future<EarTake> take({required int sampleRate, required String context});

  /// A sample recitation of the model's own in place of the microphone (checks only).
  Future<EarTake> sample({required String context});

  /// The SDK's own settings of sharing recitations with Quran Lab.
  Future<void> openSharing();

  /// One report of what works and what does not, as the SDK gives it.
  Future<String> diagnose();
}

/// The app's microphone: mono blocks of 16-bit sound, as long as it is open.
abstract class Mic {
  /// Opens it (asking the reader's leave the first time). `microphone_denied`, `microphone_unavailable`.
  Future<MicLine> open();
}

abstract class MicLine {
  int get rate;
  Stream<Int16List> get blocks;
  Future<void> close();
}

/// No model in this build (a test, or a device the SDK does not run on): the recitation says it is not set up.
class NoEar implements Ear {
  @override
  bool get hasKey => false;
  @override
  bool get ready => false;
  @override
  Future<void> prepare(void Function(int done, int total) onProgress, {void Function()? onOpening}) async => throw const EarError('invalid_key');
  @override
  int get blank => 0;
  @override
  int get wordBar => 1;
  @override
  String tokenName(int id) => '$id';
  @override
  Future<List<AyahUnits>> units(List<AyahRow> rows) async => throw const EarError('invalid_key');
  @override
  Future<String> context() async => throw const EarError('invalid_key');
  @override
  String? get calibration => null;
  @override
  Future<EarTake> take({required int sampleRate, required String context}) async => throw const EarError('invalid_key');
  @override
  Future<EarTake> sample({required String context}) async => throw const EarError('invalid_key');
  @override
  Future<void> openSharing() async => throw const EarError('invalid_key');
  @override
  Future<String> diagnose() async => '{}';
}

class NoMic implements Mic {
  @override
  Future<MicLine> open() async => throw const EarError('microphone_unavailable');
}
