import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/audio/kept.dart';
import 'package:mobin/data/offline.dart';
import 'package:mobin/app.dart';
import 'package:mobin/audio/player.dart';
import 'package:mobin/data/reminders.dart';
import 'package:mobin/sync/drive.dart';
import 'package:mobin/share/share_window.dart' show Sender;
import 'package:mobin/sync/files.dart';
import 'package:mobin/sync/quran_id.dart';
import 'package:mobin/data/ayat.dart';
import 'package:mobin/data/content.dart';
import 'package:mobin/data/projects.dart';
import 'package:mobin/data/meta.dart';
import 'package:mobin/data/store.dart';
import 'package:mobin/data/update.dart';
import 'package:mobin/media/sounds.dart';
import 'package:mobin/mushaf/page_data.dart';
import 'package:mobin/mushaf/page_source.dart';
import 'package:mobin/recite/ear.dart';
import 'package:mobin/recite/engine.dart' show EngineResult;
import 'package:mobin/recite/tasmee.dart' show EngineJob;
import 'package:shared_preferences/shared_preferences.dart';

/// The app's own typefaces, so a golden shows the writing the phone shows.
Future<void> loadFonts() async {
  Future<void> family(String name, List<String> files) async {
    final l = FontLoader(name);
    for (final f in files) {
      l.addFont(Future.value(ByteData.sublistView(File('assets/fonts/$f').readAsBytesSync())));
    }
    await l.load();
  }

  await family('IBM Plex Sans Arabic', ['IBMPlexSansArabic-Regular.ttf', 'IBMPlexSansArabic-Medium.ttf', 'IBMPlexSansArabic-SemiBold.ttf']);
  await family('Amiri', ['Amiri-Regular.ttf', 'Amiri-Bold.ttf']);
  await family('Amiri Quran', ['AmiriQuran-Regular.ttf']);
}

Meta fixtureMeta() => Meta.parse(File('test/fixtures/meta.json').readAsStringSync());

/// The pages kept with the tests (001, 002, 003, 004, 176, 186, 293, 443, 567, 604), read as the app reads its own.
PageSource fixturePages() => PageSource((n) async => ByteData.sublistView(File('test/fixtures/${n.toString().padLeft(3, '0')}.mbn').readAsBytesSync()));

/// The opening words of the juz, hizb and quarters (the first six of each ayah), cut from the web app's data/search.json.
AyatSource fixtureAyat() => AyatSource(() async => File('test/fixtures/search.json').readAsStringSync(), () async => File('../public/data/letters.json').readAsStringSync());

/// The words of every ayah of the mushaf: the web app's own data/search.json, whole.
AyatSource wholeAyat() => AyatSource(() async => File('../public/data/search.json').readAsStringSync(), () async => File('../public/data/letters.json').readAsStringSync());

/// The services of the place window: the web app's own list.
Projects fixtureProjects() => Projects.parse(File('../public/data/projects.json').readAsStringSync());

/// Fanar's answer for one surah of a recitation, in Fanar's shape (the host is not reached from the tests): the
/// answers kept in test/fixtures/fanar, and for another surah the app's own moments has (test/fixtures/site/timings)
/// an answer made up from them. Nothing for an address that is not such a question.
String? fanarAnswer(String path) {
  final m = RegExp(r'^https://[^/]+/recitations/(\d+)/\?page=(\d+)&page_size=1$').firstMatch(path);
  if (m == null) return null;
  final surah = int.parse(m[2]!), name = m[2]!.padLeft(3, '0'), kept = File('test/fixtures/fanar/${m[1]}-$name.json');
  if (kept.existsSync()) return kept.readAsStringSync();
  final own = File('test/fixtures/site/timings/${m[1]}/$name.json');
  if (!own.existsSync()) throw const FileSystemException('no such recitation');
  final at = (jsonDecode(own.readAsStringSync()) as Map<String, dynamic>)['at'] as Map<String, dynamic>;
  return jsonEncode({
    'results': [
      {
        'surah_number': surah,
        'audio_url': 'https://example.invalid/recitations/${m[1]}/$name.mp3',
        'duration_ms': ((at.values.last as List)[1] as num) + 1000,
        'ayahs_timings': [
          for (final e in at.entries) {'ayah_key': '$surah:${e.key}', 'start_ms': (e.value as List)[0], 'end_ms': e.value[1]},
        ],
      },
    ],
  });
}

/// The site's content kept with the tests (test/fixtures/site: page 003 of every service, as mobin.app served it on
/// 18 Dec 2026; the longest files hold ayat 2:6 to 2:8 only, the surahs' files surahs 1 to 3). What the repository
/// itself holds of the site's data is read from it. [asked] collects what was read; a path in [down] fails, and one
/// in [empty] holds nothing.
ContentSource fixtureContent({List<String>? asked, Set<String> down = const {}, Set<String> empty = const {}}) => ContentSource((path) async {
  asked?.add(path);
  if (down.contains(path)) throw const FileSystemException('down');
  if (empty.contains(path)) return '{}';
  // (a file the app itself carries, not the site's)
  if (path == 'data/mark-gaps.json') return File('assets/data/mark-gaps.json').readAsStringSync();
  if (fanarAnswer(path) case final answer?) return answer;
  final own = File('../public/$path');
  return (path.startsWith('data/') && own.existsSync() ? own : File('test/fixtures/site/$path')).readAsStringSync();
})..ayahCounts = [for (final s in fixtureMeta().surahs.values) s.ayahs];

/// The app on a phone of 390 x 844 points, at [page], as the web screens in docs/native/screens were taken.
Future<void> pumpApp(
  WidgetTester tester, {
  int page = 1,
  Brightness brightness = Brightness.light,
  Size size = const Size(390, 844),
  double pixelRatio = 2,
  Map<String, Object> more = const {},
  Future<void> Function(bool on)? keepAwake,
  ContentSource? content,
  AyatSource? ayat,
  AudioOut? audio,
  int Function()? clock,
  Ear? ear,
  Mic? mic,
  Future<EngineResult> Function(EngineJob job)? engine,
  Reminders? reminders,
  Files? files,
  Sender? sender,
  OpenSignIn? signIn,
  GoogleAuth? google,
  http.Client? web,
  bool greet = false,
  void Function(Uri)? openLink,
  Meta? meta,
  PageSource? source,
  VoidCallback? reboot,
  Sounds? sounds,
  SoundFiles? soundFiles,
  Offline? offline,
  KeptRecitations? kept,
  Future<MushafPage> Function()? opening,
  bool settle = true,
  String? version,
  Future<AppUpdate?> Function()? update,
}) async {
  tester.view.devicePixelRatio = pixelRatio;
  tester.view.physicalSize = size * pixelRatio;
  tester.platformDispatcher.platformBrightnessTestValue = brightness;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
  SharedPreferences.setMockInitialValues({'iqra-page': '$page', ...more});
  final store = await Store.open();
  await tester.pumpWidget(
    MobinApp(
      meta: meta ?? fixtureMeta(),
      source: source ?? fixturePages(),
      ayat: ayat ?? fixtureAyat(),
      projects: fixtureProjects(),
      content: content ?? fixtureContent(),
      store: store,
      keepAwake: keepAwake,
      audio: audio,
      clock: clock,
      ticking: audio == null && ear == null,
      ear: ear,
      mic: mic,
      engine: engine,
      reminders: reminders,
      files: files,
      sender: sender,
      signIn: signIn,
      google: google,
      web: web,
      greet: greet,
      openLink: openLink,
      reboot: reboot,
      sounds: sounds,
      soundFiles: soundFiles,
      offline: offline,
      kept: kept,
      opening: opening,
      version: version,
      update: update,
    ),
  );
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200))); // the icons are read off the frame
  if (settle) await tester.pumpAndSettle(); // (not under the opening screen, which moves for as long as it stands)
}
