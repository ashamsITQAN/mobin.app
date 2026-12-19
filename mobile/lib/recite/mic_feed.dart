// The microphone as the web app's micTap hears it: one stream for a whole sitting, cut into blocks as long as the
// web's (2048 samples of a browser's 48,000 a second: 43 ms) so that the level falls and the quiet is counted at the
// same pace; each block goes to the take that is open (the sink), or waits for the next one.
import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'ear.dart';

class MicFeed {
  MicFeed(this.line, {this.onLoud}) {
    _sub = line.blocks.listen(_pieces, onError: (Object _) {});
  }
  final MicLine line;

  /// Told at every block that is not quiet.
  final void Function()? onLoud;

  /// Given every block as it comes (the session's recording).
  void Function(Int16List block)? tap;

  /// The take the sound goes to; with none, it waits in [queue] (the last 400 blocks at most).
  EarTake? sink;
  final queue = <Int16List>[];

  /// The loudness of the last block, the level the quiet is measured against (it falls slowly), how long it has been
  /// quiet, in milliseconds, and whether anything was said since [fresh].
  double rms = 0, level = 0, quietMs = 0;
  bool spoke = false;

  StreamSubscription<Int16List>? _sub;
  Int16List? _block;
  int _filled = 0;

  int get rate => line.rate;

  /// A new take begins: what was heard before it is forgotten.
  /// With [keepQueue] false nothing of before is kept: not the waiting blocks, not the block half filled, and not the
  /// loudness learnt from them (the sheikh through the loudspeaker, far louder than the learner who comes next).
  void fresh({bool keepQueue = true}) {
    if (!keepQueue) {
      queue.clear();
      _block = null;
      _filled = 0;
      level = 0;
    }
    quietMs = 0;
    spoke = false;
  }

  /// What waited for a take goes to it, and what comes after too.
  void to(EarTake take) {
    for (final b in queue) {
      take.push(b);
    }
    queue.clear();
    sink = take;
  }

  /// Fateh's prompt in a reciter's voice is playing: the microphone is heard as silence (never the reciter taken for
  /// the imam), and nothing of it is loud.
  bool mute = false;

  void _heard(Int16List b) {
    if (mute) {
      b = Int16List(b.length);
      final s = sink;
      if (s != null) {
        s.push(b);
      } else if (queue.length < 400) {
        queue.add(b);
      }
      return;
    }
    var sum = 0.0;
    for (final v in b) {
      final x = v / 32768;
      sum += x * x;
    }
    rms = math.sqrt(sum / b.length);
    level = math.max(level * 0.997, rms);
    if (rms < math.max(0.004, level * 0.1)) {
      quietMs += b.length / line.rate * 1000;
    } else {
      quietMs = 0;
      spoke = true;
      onLoud?.call();
    }
    final s = sink;
    if (s != null) {
      s.push(b);
    } else if (queue.length < 400) {
      queue.add(b);
    }
  }

  void _pieces(Int16List piece) {
    tap?.call(piece);
    final n = math.max(1, (line.rate * 2048 / 48000).round());
    var at = 0;
    while (at < piece.length) {
      final b = _block ??= Int16List(n), take = math.min(n - _filled, piece.length - at);
      b.setRange(_filled, _filled + take, piece, at);
      _filled += take;
      at += take;
      if (_filled == n) {
        _block = null;
        _filled = 0;
        _heard(b);
      }
    }
  }

  /// The microphone is let go.
  Future<void> close() async {
    final sub = _sub;
    _sub = null;
    sink = null;
    queue.clear();
    unawaited(sub?.cancel()); // (not waited for: the line's own closing ends it)
    try {
      await line.close();
    } catch (_) {
      // (a microphone that has gone already)
    }
  }
}
