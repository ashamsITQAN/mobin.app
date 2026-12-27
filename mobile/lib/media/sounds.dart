// The reader's own sound on the device: a voice comment recorded (the web app's MediaRecorder, an m4a file at 96 kbit/s),
// a recitation session kept as it is heard (tsrec: the recitation's own microphone written as AAC), and a file played.
// Each is kept in the app's own folder: voice/<id>.m4a, recordings/<session>.m4a (the web app's IndexedDB stores).
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart' as ja;
import 'package:record/record.dart';

/// A voice being recorded into its file.
abstract class VoiceTake {
  /// Ends it; whether anything was written.
  Future<bool> stop();
}

/// PCM written into an m4a file as it comes.
abstract class SoundWriter {
  void add(Int16List block);

  /// Closes the file; whether it holds any sound.
  Future<bool> close();
}

/// A file being played (the web app's <audio controls>).
abstract class SoundPlay {
  Future<Duration?> load(String path);
  Stream<Duration> get position;
  Stream<bool> get playing;

  /// Each time the sound is heard to its end.
  Stream<void> get ended;
  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration to);
  Future<void> dispose();
}

abstract class Sounds {
  /// Starts a voice from the microphone into [path]: `microphone_denied` when the reader does not allow it.
  Future<VoiceTake> record(String path);
  Future<SoundWriter> writer(String path, int rate);
  SoundPlay player();

  /// The bytes of the file at the address [url] from [from] up to [to] (not included).
  Future<Uint8List> bytes(String url, int from, int to);

  /// Starts an MP4 at [path]: [w] by [h] pictures, [fps] a second, and as its sound [audio] (a file or an address)
  /// from [from] to [to] thousandths of a second.
  Future<VideoJob> video(String path, {required int w, required int h, required int fps, required int bitRate, required String audio, required int from, required int to});
}

/// A video being made: its pictures one by one, then the file.
abstract class VideoJob {
  /// The next picture (RGBA, the video's size); none: the same as the one before.
  Future<void> frame(Uint8List? rgba);

  /// Ends it; with [keep] false nothing is written. Whether the file was written.
  Future<bool> close({bool keep = true});
}

/// Where the sounds are kept.
class SoundFiles {
  SoundFiles(this.dir);
  final Directory? dir;

  File? voice(String id) => dir == null ? null : File('${dir!.path}/voice/$id.m4a');
  File? recording(String t) => dir == null ? null : File('${dir!.path}/recordings/$t.m4a');

  /// The sessions kept with a recording.
  Future<Set<String>> recordings() async {
    final d = dir == null ? null : Directory('${dir!.path}/recordings');
    if (d == null || !await d.exists()) return {};
    return {
      await for (final f in d.list())
        if (f is File && f.path.endsWith('.m4a')) f.uri.pathSegments.last.replaceAll('.m4a', ''),
    };
  }
}

/// The phone's own: the `record` package for a voice, the app's channel for AAC, just_audio to play.
class PhoneSounds implements Sounds {
  static const _channel = MethodChannel('mobin.app/media');

  @override
  Future<VoiceTake> record(String path) async {
    final rec = AudioRecorder();
    if (!await rec.hasPermission()) {
      await rec.dispose();
      throw const SoundError('microphone_denied');
    }
    await File(path).parent.create(recursive: true);
    await rec.start(const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 96000, numChannels: 1, echoCancel: true, noiseSuppress: true), path: path);
    return _PhoneTake(rec);
  }

  @override
  Future<SoundWriter> writer(String path, int rate) async {
    await File(path).parent.create(recursive: true);
    final id = await _channel.invokeMethod<int>('aacOpen', {'path': path, 'rate': rate, 'bitRate': 96000});
    return _PhoneWriter(_channel, id!);
  }

  @override
  SoundPlay player() => _PhonePlay();

  @override
  Future<Uint8List> bytes(String url, int from, int to) async {
    if (url.startsWith('file:')) {
      // (a surah kept on the phone: read from its file)
      final f = File.fromUri(Uri.parse(url)), n = await f.length();
      if (from >= n) return Uint8List(0);
      final out = BytesBuilder(copy: false);
      await for (final part in f.openRead(from, to > n ? n : to)) {
        out.add(part);
      }
      return out.takeBytes();
    }
    final web = HttpClient()..connectionTimeout = const Duration(seconds: 12);
    try {
      final rq = await web.getUrl(Uri.parse(url));
      rq.headers.set(HttpHeaders.rangeHeader, 'bytes=$from-${to - 1}');
      final r = await rq.close();
      if (r.statusCode == HttpStatus.requestedRangeNotSatisfiable) return Uint8List(0);
      // (a server that gives the whole file instead is not read through: a surah may be 120 MB)
      if (r.statusCode != HttpStatus.partialContent) throw HttpException('${r.statusCode}', uri: Uri.parse(url));
      final out = BytesBuilder(copy: false);
      await for (final part in r.timeout(const Duration(seconds: 30))) {
        out.add(part);
      }
      return out.takeBytes();
    } finally {
      web.close(force: true);
    }
  }

  @override
  Future<VideoJob> video(String path, {required int w, required int h, required int fps, required int bitRate, required String audio, required int from, required int to}) async {
    await File(path).parent.create(recursive: true);
    final id = await _channel.invokeMethod<int>('mp4Open', {'path': path, 'w': w, 'h': h, 'fps': fps, 'bitRate': bitRate, 'audio': audio, 'from': from, 'to': to});
    return _PhoneVideo(_channel, id!);
  }
}

class _PhoneVideo implements VideoJob {
  _PhoneVideo(this._channel, this._id);
  final MethodChannel _channel;
  final int _id;

  @override
  Future<void> frame(Uint8List? rgba) => _channel.invokeMethod<void>('mp4Frame', {'id': _id, 'rgba': rgba});

  @override
  Future<bool> close({bool keep = true}) async => await _channel.invokeMethod<bool>('mp4Close', {'id': _id, 'keep': keep}) ?? false;
}

class SoundError implements Exception {
  const SoundError(this.code);
  final String code;
  @override
  String toString() => code;
}

class _PhoneTake implements VoiceTake {
  _PhoneTake(this._rec);
  final AudioRecorder _rec;

  @override
  Future<bool> stop() async {
    try {
      final path = await _rec.stop();
      return path != null && await File(path).exists() && await File(path).length() > 0;
    } finally {
      await _rec.dispose();
    }
  }
}

class _PhoneWriter implements SoundWriter {
  _PhoneWriter(this._channel, this._id);
  final MethodChannel _channel;
  final int _id;
  var _sent = Future<void>.value();
  var _any = false;

  @override
  void add(Int16List block) {
    _any = true;
    final bytes = block.buffer.asUint8List(block.offsetInBytes, block.lengthInBytes);
    _sent = _sent.then((_) => _channel.invokeMethod<void>('aacWrite', {'id': _id, 'pcm': bytes})).catchError((Object _) {});
  }

  @override
  Future<bool> close() async {
    await _sent;
    final ok = await _channel.invokeMethod<bool>('aacClose', {'id': _id}).catchError((Object _) => false);
    return _any && (ok ?? false);
  }
}

class _PhonePlay implements SoundPlay {
  final _p = ja.AudioPlayer();

  @override
  Future<Duration?> load(String path) => _p.setFilePath(path);
  @override
  Stream<Duration> get position => _p.positionStream;
  @override
  Stream<bool> get playing => _p.playerStateStream.map((s) => s.playing && s.processingState != ja.ProcessingState.completed);
  @override
  Stream<void> get ended => _p.processingStateStream.where((s) => s == ja.ProcessingState.completed).map((_) {});
  @override
  Future<void> play() async {
    if (_p.processingState == ja.ProcessingState.completed) await _p.seek(Duration.zero);
    unawaited(_p.play());
  }

  @override
  Future<void> pause() => _p.pause();
  @override
  Future<void> seek(Duration to) => _p.seek(to);
  @override
  Future<void> dispose() => _p.dispose();
}

/// «٢:٠٥»: minutes and seconds (the web app's clockMs()).
String clockMs(int ms) {
  final s = (ms / 1000).round();
  const d = '٠١٢٣٤٥٦٧٨٩';
  String ar(String x) => x.replaceAllMapped(RegExp(r'\d'), (m) => d[int.parse(m[0]!)]);
  return '${ar('${s ~/ 60}')}:${ar('${s % 60}'.padLeft(2, '0'))}';
}
