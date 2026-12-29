// A small app for a check only (never shipped): the app's own PhoneAudio plays a recitation as a session asks it to, so
// that an emulator can be asked what the phone shows of it outside the app (.github/workflows/mobile-sound.yml).
import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/widgets.dart';

import 'package:mobin/audio/phone_audio.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ColoredBox(color: Color(0xFFFFFFFF)));
  AudioService.asyncError.listen((e) => debugPrint('SOUNDCHECK refused: $e'));
  final out = PhoneAudio();
  // (the order of Recital: the bar is painted, the file opened, the sound started, then what it is is said)
  out.shows(true);
  try {
    await out.open(const String.fromEnvironment('SOUND'));
    await out.rate(1);
    await out.seek(0);
    await out.play();
    out.says('سورة يس', 'محمود خليل الحصري');
    debugPrint('SOUNDCHECK playing');
  } catch (e) {
    debugPrint('SOUNDCHECK failed: $e');
  }
  Timer.periodic(const Duration(seconds: 5), (_) => debugPrint('SOUNDCHECK at ${out.at} ms'));
}
