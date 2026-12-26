// Quran Lab's TajweedFormer SDK behind the app's own interface (ear.dart). The SDK runs the model on the phone: audio
// in, what the model heard out. The key comes from the build (mobile/quranlab.json, git-ignored, given to the build as
// --dart-define-from-file=quranlab.json); it is never written in the source.
import 'dart:async';
import 'dart:typed_data';

import 'package:quranlab_tajweedformer/quranlab_tajweedformer.dart';

import '../data/ayat.dart';
import 'ear.dart';
import 'engine.dart';
import 'follow.dart';

const quranLabKey = String.fromEnvironment('QURANLAB_KEY');

/// The five heads the documented engine reads, asked of every take.
const engineHeads = ['log_probs', 'inter1_log_probs', 'timing_log_probs', 'attr_qalqalah', 'gem'];

Future<T> _guard<T>(Future<T> Function() run) async {
  try {
    return await run();
  } on TajweedError catch (e) {
    throw EarError(e.code, e.message);
  }
}

class QuranLabEar implements Ear {
  QuranLabEar([this.key = quranLabKey]);
  final String key;
  TajweedClient? _client;
  TajweedModel? _model;

  @override
  bool get hasKey => key.isNotEmpty;
  @override
  bool get ready => _model != null;

  @override
  Future<void> prepare(void Function(int done, int total) onProgress, {void Function()? onOpening}) => _guard(() async {
    if (_model != null) return;
    if (!hasKey) throw const EarError('invalid_key');
    final client = _client ??= await TajweedClient.create(key);
    onProgress(0, 0);
    await client.prefetch(onProgress: onProgress);
    onOpening?.call();
    _model = await client.model();
  });

  TajweedModel get _m => _model ?? (throw const EarError('model_missing'));

  @override
  int get blank => _m.tokens.blank;
  @override
  int get wordBar => _m.tokens.wordBar ?? 1;
  @override
  String tokenName(int id) => _m.tokens.name(id);
  @override
  String? get calibration => _m.calibration?.json;

  @override
  Future<List<AyahUnits>> units(List<AyahRow> rows) => _guard(() async {
    final ref = _m.reference;
    if (ref == null) throw const EarError('reference_missing');
    if (!await ref.isDownloaded()) await ref.fetch();
    final out = <AyahUnits>[];
    for (var i = 0; i < rows.length; i += 400) {
      final part = await Future.wait([for (final r in rows.skip(i).take(400)) ref.units(r.surah, r.ayah)]);
      out.addAll(part.map((u) => wordsOfUnits(u.units, u.wordStarts)));
    }
    return out;
  });

  @override
  Future<String> context() => _guard(() async => (await _client!.diagnose()).context ?? _m.defaultContext);

  @override
  Future<EarTake> take({required int sampleRate, required String context}) => _guard(
    () async => _Take(
      await _m.session(
        options: TajweedSessionOptions(sampleRate: sampleRate, context: context, heads: engineHeads),
      ),
    ),
  );

  @override
  Future<EarTake> sample({required String context}) => _guard(
    () async => _Take(
      await _m.listenFrom(
        _m.sampleClips.first,
        options: TajweedSessionOptions(context: context, heads: engineHeads),
      ),
    ),
  );

  @override
  Future<void> openSharing() => _guard(() async {
    final client = _client ??= await TajweedClient.create(key);
    await client.sharing.openSettings();
  });

  @override
  Future<String> diagnose() => _guard(() async => (await (_client ??= await TajweedClient.create(key)).diagnose()).json);
}

/// The SDK names where each word starts among an ayah's units; the following wants the word of every unit (a word bar
/// goes with the word it ends).
AyahUnits wordsOfUnits(List<int> units, List<int> wordStarts) {
  final words = List<int>.filled(units.length, 0);
  var w = -1;
  for (var i = 0; i < units.length; i++) {
    while (w + 1 < wordStarts.length && wordStarts[w + 1] <= i) {
      w += 1;
    }
    words[i] = w < 0 ? 0 : w;
  }
  return AyahUnits(units, words, wordStarts.length);
}

class _Take implements EarTake {
  _Take(this._s);
  final TajweedSession _s;

  @override
  late final Stream<Heard> chunks = _s.chunks.map((c) => Heard([for (final t in c.decoded.tokens) t.id], c.decoded.settled, c.decoded.isFinal, c.decoded.text));

  @override
  void push(Int16List samples) {
    // (a block that comes after the take has ended is dropped: the next take has its own)
    unawaited(_s.pushInt16(samples).catchError((Object _) {}));
  }

  @override
  Future<Map<String, Head>?> finish() => _guard(() async {
    final heads = await _s.finish(), out = <String, Head>{};
    for (final name in engineHeads) {
      final h = heads[name];
      if (h == null) return null;
      out[name] = Head(h.frames, h.classes, h.values);
    }
    return out;
  });

  @override
  Future<void> cancel() => _s.cancel().catchError((Object _) {});

  @override
  void recited(int surah, int from, int to) {
    unawaited(_s.reportRecited(surah: surah, ayahFrom: from, ayahTo: to).catchError((Object _) {}));
  }
}
