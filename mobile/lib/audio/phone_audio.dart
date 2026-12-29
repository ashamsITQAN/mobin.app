// The phone's own player (just_audio) behind the session's [AudioOut], and what the phone shows of the recitation
// outside the app (audio_service): the notice with its buttons, the locked screen, a headset's button. The session
// knows nothing of either: it asks for a file, a place in it and a speed, and is told when the phone's own controls
// were pressed.
import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';

import 'player.dart';

class PhoneAudio implements AudioOut {
  PhoneAudio() {
    _subs = [
      // The file played to its end.
      _player.processingStateStream.listen((s) {
        if (s == ProcessingState.completed && _want) onEnded?.call();
      }),
      // The phone stopped the sound by itself (a call, another app's sound, the headset pulled out) or let it go on
      // after: the session is told, as if its own button had been pressed. (What is looked at is the player as it
      // is now, not the news as it arrives: a stop and a start asked one after the other are old news by then.)
      _player.playingStream.listen((_) {
        final playing = _player.playing;
        if (playing == _want) return;
        _want = playing;
        (playing ? onPlay : onPause)?.call();
      }),
      _player.errorStream.listen((_) => onError?.call()),
      _player.durationStream.listen((d) {
        if (url != null && d != null) length = d.inMilliseconds;
      }),
    ];
  }

  final _player = AudioPlayer();
  late final List<StreamSubscription<void>> _subs;
  bool _want = false; // what the session last asked for: sound, or none

  // What the phone shows outside the app is set up when the first recitation is asked for, not when the app starts:
  // a reader who only reads never wakes it.
  _Controls? _controls;
  Future<void>? _setUp;
  (String, String)? _said;
  bool? _shown;

  // Music; or, while the microphone is open beside it (taking turns), play-and-record: on an iPhone a player set up
  // for music alone takes the microphone's way in, and the learner's turn heard nothing (Ahmad, 21 Dec 2026).
  bool _rec = false;
  AudioSessionConfiguration get _session => _rec
      ? const AudioSessionConfiguration(
          avAudioSessionCategory: AVAudioSessionCategory.playAndRecord,
          avAudioSessionCategoryOptions: AVAudioSessionCategoryOptions(0x4 | 0x8 | 0x20), // allowBluetooth, defaultToSpeaker, allowBluetoothA2dp (as the microphone sets them)
          avAudioSessionMode: AVAudioSessionMode.defaultMode,
          androidAudioAttributes: AndroidAudioAttributes(contentType: AndroidAudioContentType.music, usage: AndroidAudioUsage.media),
          androidAudioFocusGainType: AndroidAudioFocusGainType.gain,
        )
      : const AudioSessionConfiguration.music();

  @override
  Future<void> listening(bool on) async {
    if (on == _rec) return;
    _rec = on;
    if (_setUp == null) return; // (set up as it should be when the first sound is asked for)
    try {
      await (await AudioSession.instance).configure(_session);
    } catch (_) {}
  }

  // Mobin's sign, beside the recitation's name on the locked screen (Ahmad, 29 Dec 2026). The phone takes it from a file.
  static Future<Uri?> _sign() async {
    try {
      final f = File('${(await getTemporaryDirectory()).path}/mobin-sign.png');
      await f.writeAsBytes(Uint8List.sublistView(await rootBundle.load('assets/mobin-sign.png')));
      return f.uri;
    } catch (_) {
      return null; // (the card is shown without it)
    }
  }

  Future<void> _prepare() => _setUp ??= () async {
    try {
      await (await AudioSession.instance).configure(_session);
    } catch (_) {
      // (the phone's own way with sound, then)
    }
    try {
      final sign = await _sign();
      final c = await AudioService.init(
        builder: () => _Controls(sign),
        config: const AudioServiceConfig(
          androidNotificationChannelId: 'app.mobin.recitation',
          androidNotificationChannelName: 'التلاوة',
          androidNotificationChannelDescription: 'التلاوة الجارية وأزرار التحكم بها',
          androidNotificationIcon: 'drawable/ic_recitation',
          // (a memorising session is silent while the learner recites: the phone must not take that silence for
          // the end and put the app to sleep)
          androidStopForegroundOnPause: false,
        ),
      );
      c
        ..onPlay = (() => onPlay?.call())
        ..onPause = (() => onPause?.call())
        ..onStop = (() => onStop?.call());
      _controls = c;
      // (what the session said while this was being set up)
      if (_said case (final title, final part)?) c.says(title, part);
      if (_shown != null) c.shows(_shown);
    } catch (_) {
      // (the recitation still plays; the phone shows nothing of it outside the app)
    }
  }();

  @override
  VoidCallback? onEnded, onError, onPlay, onPause, onStop;
  @override
  String? url;
  @override
  int? length;

  @override
  int get at => _player.position.inMilliseconds;
  @override
  bool get ended => _player.processingState == ProcessingState.completed;

  @override
  Future<void> open(String url) async {
    this.url = null;
    length = null;
    _want = false;
    await _prepare();
    await _player.pause(); // (a player left going at a file's end would start the new file by itself)
    final d = await _player.setUrl(url);
    this.url = url;
    length = d?.inMilliseconds;
  }

  @override
  Future<void> play() async {
    _want = true;
    // (the player's own answer comes when the playing stops, not when it starts; if the phone refuses the sound,
    // the player goes back to stopped and the session is told as for any stop the phone makes)
    if (!_player.playing) unawaited(_player.play().catchError((Object _) {}));
  }

  @override
  Future<void> pause() {
    _want = false;
    return _player.pause();
  }

  @override
  Future<void> seek(int ms) => _player.seek(Duration(milliseconds: ms));
  @override
  Future<void> rate(double speed) async {
    if (_player.speed != speed) await _player.setSpeed(speed);
  }

  @override
  void says(String title, String part) {
    _said = (title, part);
    _controls?.says(title, part);
  }

  @override
  void shows(bool? going) {
    if (going == _shown) return;
    _shown = going;
    _controls?.shows(going);
    // (with the recitation over, the sound is another app's again)
    if (going == null && _setUp != null) unawaited(AudioSession.instance.then((s) => s.setActive(false)).catchError((Object _) => false));
  }

  @override
  Future<void> close() async {
    for (final s in _subs) {
      unawaited(s.cancel());
    }
    _controls?.shows(null);
    await _player.dispose();
  }
}

// What the phone shows of the recitation, and its buttons: each only tells the session, which is the one that plays
// and stops.
class _Controls extends BaseAudioHandler {
  _Controls(this.sign);
  final Uri? sign;
  VoidCallback? onPlay, onPause, onStop;

  void says(String title, String part) {
    final now = mediaItem.value;
    if (now != null && now.title == title && now.artist == part) return;
    mediaItem.add(MediaItem(id: 'mobin-recitation', title: title, artist: part, album: 'مبين – القرآن الكريم', artUri: sign));
  }

  void shows(bool? going) {
    if (going == null) {
      playbackState.add(PlaybackState()); // (nothing playing: the phone puts the notice away)
      return;
    }
    playbackState.add(
      PlaybackState(
        processingState: AudioProcessingState.ready,
        playing: going,
        controls: [going ? MediaControl.pause : MediaControl.play, MediaControl.stop],
        androidCompactActionIndices: const [0, 1],
      ),
    );
  }

  @override
  Future<void> play() async => onPlay?.call();
  @override
  Future<void> pause() async => onPause?.call();
  @override
  Future<void> stop() async => onStop?.call();

  // The app was swiped away: the recitation ends with it.
  @override
  Future<void> onTaskRemoved() async => onStop?.call();
}
