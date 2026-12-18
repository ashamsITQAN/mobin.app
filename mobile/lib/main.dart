import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'app.dart';
import 'audio/phone_audio.dart';
import 'audio/player.dart';
import 'data/awake.dart';
import 'data/ayat.dart';
import 'data/content.dart';
import 'data/meta.dart';
import 'data/projects.dart';
import 'data/reminders.dart';
import 'data/store.dart';
import 'mushaf/page_source.dart';
import 'recite/phone_mic.dart';
import 'recite/quranlab_ear.dart';
import 'sync/drive.dart';
import 'share/share_window.dart' show PhoneSender;
import 'sync/files.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final meta = Meta.parse(await rootBundle.loadString('assets/data/meta.json'));
  final projects = Projects.parse(await rootBundle.loadString('assets/data/projects.json'));
  // what is read of the site's content stays on the device, for the next time and for a time with no connection
  Directory? kept;
  try {
    kept = Directory('${(await getApplicationSupportDirectory()).path}/site');
  } catch (_) {
    // (nowhere to keep it: it is read from the site each time)
  }
  final content = ContentSource(SiteFiles(kept).read)..ayahCounts = [for (var s = 1; meta.surahs.containsKey(s); s++) meta.surahs[s]!.ayahs];
  final store = await Store.open();
  store.set('lang', 'ar'); // the app is in Arabic (as the web app sets it when it starts)
  AudioOut audio;
  try {
    audio = PhoneAudio();
  } catch (_) {
    audio = NoAudio(); // (a device with no way to play: the app says so when a recitation is asked for)
  }
  runApp(
    MobinApp(
      meta: meta,
      source: PageSource(),
      ayat: AyatSource(),
      projects: projects,
      content: content,
      store: store,
      keepAwake: keepScreenAwake,
      audio: audio,
      // the recitation: Quran Lab's SDK on the phone, and the app's own microphone
      ear: QuranLabEar(),
      mic: PhoneMic(),
      reciteSample: const bool.fromEnvironment('QURANLAB_SAMPLE'),
      // the plans' reminders: the phone's own notifications
      reminders: PhoneReminders(),
      // «بياناتي»: files where the reader chooses, Quran.com's sign-in in the phone's browser, the phone's Google account
      files: PhoneFiles(),
      // «مشاركة»: the phone's own sheet of sharing
      sender: PhoneSender(),
      signIn: (page, scheme) async => Uri.parse(await FlutterWebAuth2.authenticate(url: page.toString(), callbackUrlScheme: scheme)),
      google: PhoneGoogle(),
      // the welcome round on a first visit, what is new on a later one; the site's pages in the phone's browser
      greet: true,
      openLink: (u) => unawaited(launchUrl(u, mode: LaunchMode.externalApplication)),
    ),
  );
}
