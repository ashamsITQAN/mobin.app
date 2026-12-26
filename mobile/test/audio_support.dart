// A player that makes no sound, for the tests: it is where a clock says it is.
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:mobin/audio/player.dart';

class FakeClock {
  int ms = 0;
}

class FakeOut implements AudioOut {
  FakeOut(this.clock);
  final FakeClock clock;

  /// What was asked of the player, in order.
  final log = <String>[];

  /// The length of each file (60 seconds when not said), and the files that cannot be opened.
  final lengths = <String, int>{};
  final broken = <String>{};
  (String, String)? said;
  bool playing = false, refusesPlay = false;
  double speed = 1;
  int _pos = 0, _since = 0;

  @override
  String? url;
  @override
  int? length;
  @override
  VoidCallback? onEnded, onError, onPlay, onPause, onStop;

  @override
  int get at => playing ? math.min(length ?? 1 << 40, _pos + ((clock.ms - _since) * speed).round()) : _pos;
  @override
  bool get ended => length != null && at >= length!;

  /// The file has played to its end, and stays there: the phone says so.
  void finish() {
    _pos = at;
    playing = false;
    onEnded?.call();
  }

  @override
  Future<void> open(String url) async {
    log.add('open $url');
    await null;
    if (broken.contains(url)) throw StateError('cannot open');
    this.url = url;
    length = lengths[url] ?? 60000;
    _pos = 0;
    playing = false;
  }

  @override
  Future<void> play() async {
    log.add('play');
    if (refusesPlay) throw StateError('cannot play');
    _since = clock.ms;
    playing = true;
  }

  @override
  Future<void> pause() async {
    if (playing) log.add('pause@$at');
    _pos = at;
    playing = false;
  }

  @override
  Future<void> seek(int ms) async {
    log.add('seek $ms');
    _pos = ms;
    _since = clock.ms;
  }

  @override
  Future<void> rate(double speed) async {
    _pos = at;
    _since = clock.ms;
    this.speed = speed;
  }

  @override
  void says(String title, String part) => said = (title, part);

  /// What the phone's own controls were told, each change in its turn (none: put away).
  final shown = <bool?>[];
  @override
  void shows(bool? going) {
    if (shown.isEmpty ? going != null : shown.last != going) shown.add(going);
  }

  @override
  Future<void> listening(bool on) async => listens.add(on);
  final listens = <bool>[];
  @override
  Future<void> close() async {}
}
