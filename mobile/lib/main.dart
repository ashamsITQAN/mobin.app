import 'dart:ui' as ui;
import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'app.dart';
import 'audio/phone_audio.dart';
import 'audio/player.dart';
import 'data/awake.dart';
import 'data/ayat.dart';
import 'data/content.dart';
import 'data/edition.dart';
import 'data/meta.dart';
import 'audio/kept.dart';
import 'data/offline.dart';
import 'data/projects.dart';
import 'data/reminders.dart';
import 'data/stats.dart';
import 'data/store.dart';
import 'data/update.dart';
import 'media/sounds.dart';
import 'mushaf/page_source.dart';
import 'recite/phone_mic.dart';
import 'recite/quranlab_ear.dart';
import 'sync/drive.dart';
import 'share/share_window.dart' show PhoneSender;
import 'sync/files.dart';
import 'ui/news_window.dart' show versionWords;
import 'ui/ornament.dart' show oldMark;
import 'ui/themes.dart' show wear, wearing;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // the app has the whole screen, under the phone's clock and its buttons, on every Android from 10 on (15 does so itself)
  if (Platform.isAndroid) unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
  final store = await Store.open();
  store.set('lang', 'ar'); // the app is in Arabic (as the web app sets it when it starts)
  final printed = Meta.parse(await rootBundle.loadString('assets/data/meta.json'));
  final projects = Projects.parse(await rootBundle.loadString('assets/data/projects.json'));
  // what is read of the site's content stays on the device, for the next time and for a time with no connection
  Directory? kept, own;
  try {
    own = await getApplicationSupportDirectory();
    kept = Directory('${own.path}/site');
  } catch (_) {
    // (nowhere to keep it: it is read from the site each time)
  }
  final site = SiteFiles(kept, seed: SiteFiles.carried);
  // «دون اتصال»: what the reader chose to keep, brought up to date with its sources after each start
  final offline = Offline(kept, site.fetchNow);
  // and the recitations brought to the phone to be heard with no connection
  final keptSound = KeptRecitations(own == null ? null : Directory('${own.path}/recitations'));
  AudioOut audio;
  try {
    audio = PhoneAudio();
  } catch (_) {
    audio = NoAudio(); // (a device with no way to play: the app says so when a recitation is asked for)
  }
  // the reader's own sound: voice comments and recorded sessions, kept in the app's folder
  final sounds = PhoneSounds(), soundFiles = SoundFiles(own);
  final ear = QuranLabEar(), mic = PhoneMic(), reminders = PhoneReminders(), files = PhoneFiles(), sender = PhoneSender(), google = PhoneGoogle(lastEmail: () => store.get('gmail', ''));

  // Started again when the mushaf chosen is another print (the web app reloads its page).
  // the app's own number, as the phone reports it (for «حول التطبيق»)
  String? version;
  Future<AppUpdate?> Function()? update;
  try {
    final info = await PackageInfo.fromPlatform();
    version = versionWords(info.version, info.buildNumber, info.packageName);
    // a newer one in the store (a trial build is not the store's app, and is told of none)
    if (!info.packageName.endsWith('.preview')) {
      // the usage counts, as the site has them (nor is a trial build counted)
      stats = Stats(store, http.Client(), letters: AyatSource().letters, system: Platform.isIOS ? 'ios' : 'andr');
      update = () async => updateIn(await site.fetchNow('app-version.json'), Platform.isIOS ? 'ios' : 'android', info.version);
    }
  } catch (_) {
    // (not said, then)
  }
  var opened = false;
  Future<void> start() async {
    // the 1405 print: its own index, read from the site (without it, the current print, as the web app does)
    var meta = printed;
    Edition? edition;
    if (store.get('mushaf', '1439') == '1405') {
      try {
        meta = Meta.parse(await site.read('data/meta-1405.json'));
        edition = Edition('1405', meta, printed);
      } catch (_) {
        store.set('mushaf', '1439');
      }
    }
    oldMark = edition != null;
    await wear(store);
    if (store.get('diag', '') != '') {
      Future<void> tryIt(String name, int w, int h, void Function(ui.Canvas c) ink) async {
        final r = ui.PictureRecorder();
        ink(ui.Canvas(r));
        debugPrint('DIAG $name start');
        final im = await r.endRecording().toImage(w, h);
        await Future<void>.delayed(const Duration(milliseconds: 1500));
        debugPrint('DIAG $name done ${im.width}');
        await Future<void>.delayed(const Duration(milliseconds: 1500));
      }

      final star = ui.Path()
        ..moveTo(10, 10)
        ..cubicTo(90, 0, 0, 90, 90, 90)
        ..lineTo(20, 60)
        ..close();
      await tryIt('rect 100', 100, 100, (c) => c.drawRect(const ui.Rect.fromLTWH(0, 0, 50, 50), ui.Paint()));
      await tryIt('rect page', 1080, 1900, (c) => c.drawRect(const ui.Rect.fromLTWH(0, 0, 50, 50), ui.Paint()));
      await tryIt('path 100', 100, 100, (c) => c.drawPath(star, ui.Paint()));
      await tryIt('path strip', 200, 300, (c) => c.drawPath(star, ui.Paint()));
      await tryIt('mark', 200, 300, (c) => c.drawPicture(wearing!.ink(dark: false).mark));
    }
    // the page that holds the ayah the reader was at, in the print just chosen
    final at = store.get('mushaf-at', '');
    if (at.isNotEmpty) {
      store.set('mushaf-at', '');
      store.set('page', '${(edition ?? Edition('1439', printed, printed)).pageOf(at)}');
    }
    final content = ContentSource(site.read)
      ..ayahCounts = [for (var s = 1; printed.surahs.containsKey(s); s++) printed.surahs[s]!.ayahs]
      ..edition = edition;
    runApp(
      MobinApp(
        key: UniqueKey(),
        meta: meta,
        // (the head of every page carries the surah's name as the mushaf draws it, in either print)
        source: PageSource(edition == null ? null : PageSource.site('pages-1405', kept, site.fetchNow), PageSource.bundledName, PageSource.bundledJuz),
        ayat: AyatSource(null, null, edition?.pageOf),
        projects: projects,
        content: content,
        store: store,
        keepAwake: keepScreenAwake,
        audio: audio,
        // the recitation: Quran Lab's SDK on the phone, and the app's own microphone
        ear: ear,
        mic: mic,
        sounds: sounds,
        soundFiles: soundFiles,
        offline: offline,
        kept: keptSound,
        reciteSample: const bool.fromEnvironment('QURANLAB_SAMPLE'),
        // the plans' reminders: the phone's own notifications
        reminders: reminders,
        // «بياناتي»: files where the reader chooses, Quran.com's sign-in in the phone's browser, the phone's Google account
        files: files,
        // «مشاركة»: the phone's own sheet of sharing
        sender: sender,
        signIn: (page, scheme) async => Uri.parse(await FlutterWebAuth2.authenticate(url: page.toString(), callbackUrlScheme: scheme)),
        google: google,
        // the welcome round on a first visit, what is new on a later one; the site's pages in the phone's browser
        greet: true,
        // the opening screen, once: not again when the app starts over for another print of the mushaf
        opening: opened ? null : () => PageSource().page(110),
        version: version,
        update: update,
        openLink: (u) => unawaited(launchUrl(u, mode: LaunchMode.externalApplication)),
        reboot: () => unawaited(start()),
      ),
    );
    opened = true;
    Timer(const Duration(seconds: 6), () async {
      final have = await content.surahHave();
      await offline.sync(projects, have: (s) => have[s]);
    });
  }

  await start();
}
