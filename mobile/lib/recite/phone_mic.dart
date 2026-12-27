// The phone's microphone for the recitation (the `record` plugin): mono, 16 bits, 16 kHz, the model's own rate, with
// no echo cancelling and no noise suppression, as the web app asks of the browser's microphone.
import 'dart:async';
import 'dart:typed_data';

import 'package:record/record.dart';

import 'ear.dart';

class PhoneMic implements Mic {
  @override
  Future<MicLine> open() async {
    final rec = AudioRecorder();
    try {
      if (!await rec.hasPermission()) throw const EarError('microphone_denied');
      // (audioInterruption none: by default the plugin takes the phone's audio focus and pauses the microphone, for
      // good, when it loses it; in taking turns with the sheikh the microphone is opened first and the sheikh's voice
      // then takes the focus, so the learner's turn heard nothing while its sign stood lit — Ahmad, 21 Dec 2026)
      final bytes = await rec.startStream(
        const RecordConfig(encoder: AudioEncoder.pcm16bits, sampleRate: 16000, numChannels: 1, autoGain: false, echoCancel: false, noiseSuppress: false, audioInterruption: AudioInterruptionMode.none, audioRouteChange: AudioRouteChangeMode.follow),
      );
      return _Line(rec, bytes);
    } on EarError {
      await rec.dispose();
      rethrow;
    } catch (e) {
      await rec.dispose();
      throw EarError('microphone_unavailable', '$e');
    }
  }
}

class _Line implements MicLine {
  _Line(this._rec, Stream<Uint8List> bytes) {
    _sub = bytes.listen(_take, onError: (Object _) {}, onDone: _out.close);
  }
  final AudioRecorder _rec;
  final _out = StreamController<Int16List>();
  late final StreamSubscription<Uint8List> _sub;
  int? _carry; // a piece with an odd count of bytes keeps its last one for the next

  @override
  int get rate => 16000;
  @override
  Stream<Int16List> get blocks => _out.stream;

  void _take(Uint8List piece) {
    if (piece.isEmpty) return;
    final b = _carry == null
        ? piece
        : (Uint8List(piece.length + 1)
            ..[0] = _carry!
            ..setRange(1, piece.length + 1, piece));
    final even = b.length & ~1;
    _carry = b.length.isOdd ? b[b.length - 1] : null;
    if (even == 0) return;
    final data = ByteData.sublistView(b, 0, even), samples = Int16List(even ~/ 2);
    for (var i = 0; i < samples.length; i++) {
      samples[i] = data.getInt16(i * 2, Endian.little);
    }
    if (!_out.isClosed) _out.add(samples);
  }

  @override
  Future<void> close() async {
    await _sub.cancel();
    try {
      await _rec.stop();
    } catch (_) {}
    await _rec.dispose();
    if (!_out.isClosed) await _out.close();
  }
}
