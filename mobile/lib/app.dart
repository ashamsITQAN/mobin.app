import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'audio/player.dart';
import 'recite/ear.dart';
import 'recite/engine.dart' show EngineResult;
import 'recite/tasmee.dart' show EngineJob;
import 'media/sounds.dart';
import 'data/ayat.dart';
import 'audio/kept.dart';
import 'data/offline.dart';
import 'data/content.dart';
import 'data/projects.dart';
import 'data/meta.dart';
import 'data/reminders.dart';
import 'sync/drive.dart';
import 'share/share_window.dart' show Sender;
import 'sync/files.dart';
import 'sync/quran_id.dart';
import 'data/store.dart';
import 'data/update.dart';
import 'mushaf/page_source.dart';
import 'mushaf/reader_screen.dart';
import 'mushaf/page_data.dart';
import 'ui/colors.dart';
import 'ui/splash.dart';

class MobinApp extends StatefulWidget {
  const MobinApp({
    super.key,
    required this.meta,
    required this.source,
    required this.ayat,
    required this.projects,
    required this.content,
    required this.store,
    this.keepAwake,
    this.audio,
    this.clock,
    this.ticking = true,
    this.ear,
    this.mic,
    this.sounds,
    this.soundFiles,
    this.offline,
    this.kept,
    this.reciteSample = false,
    this.engine,
    this.reminders,
    this.files,
    this.sender,
    this.signIn,
    this.google,
    this.web,
    this.greet = false,
    this.openLink,
    this.reboot,
    this.opening,
    this.version,
    this.update,
  });

  /// The app's own number for «حول التطبيق» («١.٠.٠ (١٠٣)», and «نسخة تجريبية» after it in a trial build), as the phone
  /// reports it; the tests give none.
  final String? version;

  /// Asks whether the phone's store has a newer app (none in the tests but those of it, and in a trial build).
  final Future<AppUpdate?> Function()? update;

  /// The opening screen (the logo and the line «قد جاءكم من الله نور وكتاب مبين») when the app opens: what reads page 110
  /// of the app's own mushaf for its line. The phone's own app gives it once; the tests give none, and see none.
  final Future<MushafPage> Function()? opening;

  /// Starts the app again from its entry (the mushaf chosen is another print: its index and pages are read anew); the
  /// tests give none, and the app then starts again over what it has.
  final VoidCallback? reboot;

  /// The welcome round and what is new, at the start (the phone's own app; not the tests).
  final bool greet;
  final void Function(Uri)? openLink;
  final Meta meta;
  final PageSource source;
  final AyatSource ayat;
  final Projects projects;
  final ContentSource content;
  final Store store;

  /// Keeps the device's screen lit or lets it go dark (the app's entry gives the device's own way; a test gives none).
  final Future<void> Function(bool on)? keepAwake;

  /// What plays the recitations (the app's entry gives the device's player), and, for the tests, the session's
  /// clock and whether it keeps its own time.
  final AudioOut? audio;
  final int Function()? clock;
  final bool ticking;

  /// The model that hears a recitation, the microphone, and (for checks) a sample recitation in the microphone's place.
  final Ear? ear;
  final Mic? mic;

  /// The reader's own sound (a voice comment, a session kept as it is heard) and where it is kept.
  final Sounds? sounds;
  final SoundFiles? soundFiles;

  /// What is kept on the phone for use without a connection («دون اتصال» in the settings).
  final Offline? offline;

  /// The recitations kept on the phone («دون اتصال» ← «التلاوات»).
  final KeptRecitations? kept;
  final bool reciteSample;
  final Future<EngineResult> Function(EngineJob job)? engine;

  /// Where the plans' reminders go (the phone's notifications; none in a test).
  final Reminders? reminders;

  /// «بياناتي»: a backup file, the sign-in to Quran.com, the Google account of the Drive copy, the way to their servers.
  final Files? files;
  final OpenSignIn? signIn;

  /// «مشاركة»: the phone's sheet of sharing.
  final Sender? sender;
  final GoogleAuth? google;
  final http.Client? web;

  @override
  State<MobinApp> createState() => _MobinAppState();
}

class _MobinAppState extends State<MobinApp> {
  /// "auto" follows the device; the bar's button chooses the other of what is shown, as in the web app.
  late String _theme = widget.store.get('theme', 'auto');

  /// The opening screen stands over the app until it ends.
  late bool _opening = widget.opening != null;

  /// Counts the starts again (a backup brought back settings: the web app reloads its page).
  int _start = 0;
  void _restart() {
    if (widget.reboot != null && widget.store.get('mushaf', '1439') != (widget.content.edition?.id ?? '1439')) return widget.reboot!();
    setState(() {
      _theme = widget.store.get('theme', 'auto');
      _start += 1;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'مبين – القرآن الكريم',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      // (the web app spaces no letters: the framework's own styles would add a quarter of a point after every Latin
      // letter, figure and bracket, though not after an Arabic one)
      theme: ThemeData(
        fontFamily: 'IBM Plex Sans Arabic',
        useMaterial3: true,
        typography: Typography.material2021(
          englishLike: Typography.englishLike2021.apply(letterSpacingFactor: 0),
          dense: Typography.dense2021.apply(letterSpacingFactor: 0),
          tall: Typography.tall2021.apply(letterSpacingFactor: 0),
        ),
      ),
      // The colours are chosen above the app's one screen and handed down to it, so the screen (which holds the windows
      // and a box to write in) lives inside the app's own navigator.
      builder: (context, child) {
        final dark = _theme == 'dark' || (_theme == 'auto' && MediaQuery.platformBrightnessOf(context) == Brightness.dark);
        final colors = dark ? MobinColors.night : MobinColors.light;
        void choose(String theme) => setState(() {
          _theme = theme;
          widget.store.set('theme', theme);
        });
        // The size of writing is the app's own, as the web app's is: the phone's setting for the size of letters does
        // not reach a web page of this kind, and every box here is measured for the writing it holds (on a phone set
        // to larger letters the chips wrapped, a line of the source fell over the text under it, and the writing of
        // the small tags was cut: Ahmad's phone, 18 Dec 2026). The reader's own enlargement is the app's «حجم النص».
        // So is its weight: the phone's «bold text» does not reach a web page either, and with it every word grew
        // wider than its box (names cut to «إعداداتي المحف…», the choice of a select gone, the lines of a list over
        // each other, the recitation bar's words missing: Ahmad's phone, 19 Dec 2026).
        // The phone's own buttons (or its gestures' line) stand over the app with nothing behind them, and the app's own
        // ground goes on under them: Android else lays a dark or a white band of its own there, a wide one under the
        // three buttons (Ahmad, 30 Dec 2026: «اجعل التطبيق فوق أزرار التنقل بحيث تظهر أزرار التنقل شفافة»). With no band
        // to lean on, the buttons and the clock are drawn dark on the day's ground and light on the night's, whatever
        // the phone itself is set to. (The opening screen's ground is light, day and night.)
        final room = MediaQuery.viewPaddingOf(context), under = room.bottom > 0 || room.left > 0 || room.right > 0;
        final marks = dark && !_opening ? Brightness.light : Brightness.dark;
        final bars = SystemUiOverlayStyle(
          statusBarColor: const Color(0x00000000),
          statusBarIconBrightness: marks,
          statusBarBrightness: marks == Brightness.dark ? Brightness.light : Brightness.dark, // (an iPhone is told the ground's own)
          systemStatusBarContrastEnforced: false,
          // (an old Android, before 10, keeps the app above its buttons: their band stays as the phone draws it)
          systemNavigationBarColor: under ? const Color(0x00000000) : null,
          systemNavigationBarDividerColor: under ? const Color(0x00000000) : null,
          systemNavigationBarIconBrightness: under ? marks : null,
          systemNavigationBarContrastEnforced: false,
        );
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling, boldText: false),
          child: _Look(
            colors: colors,
            theme: _theme,
            choose: choose,
            toggle: () => choose(dark ? 'light' : 'dark'),
            // (where the reader writes: the marker and what is selected in the app's own colours)
            child: AnnotatedRegion<SystemUiOverlayStyle>(
              value: bars,
              child: TextSelectionTheme(
                data: TextSelectionThemeData(cursorColor: colors.ink, selectionColor: colors.tintStrong, selectionHandleColor: colors.accent),
                child: DefaultTextStyle(
                  style: TextStyle(fontFamily: 'IBM Plex Sans Arabic', fontSize: 15, color: colors.ink),
                  child: _opening
                      ? Stack(
                          textDirection: TextDirection.rtl,
                          children: [
                            child!,
                            Positioned.fill(
                              child: SplashScreen(page: widget.opening!, onDone: () => setState(() => _opening = false)),
                            ),
                          ],
                        )
                      : child!,
                ),
              ),
            ),
          ),
        );
      },
      home: Builder(
        builder: (context) {
          final look = context.dependOnInheritedWidgetOfExactType<_Look>()!;
          return DefaultTextStyle(
            style: TextStyle(fontFamily: 'IBM Plex Sans Arabic', fontSize: 15, color: look.colors.ink),
            child: ReaderScreen(
              key: ValueKey(_start),
              meta: widget.meta,
              source: widget.source,
              ayat: widget.ayat,
              projects: widget.projects,
              content: widget.content,
              store: widget.store,
              colors: look.colors,
              onTheme: look.toggle,
              theme: look.theme,
              onThemeChoice: look.choose,
              keepAwake: widget.keepAwake,
              audio: widget.audio,
              ear: widget.ear,
              mic: widget.mic,
              sounds: widget.sounds,
              soundFiles: widget.soundFiles,
              offline: widget.offline,
              kept: widget.kept,
              reciteSample: widget.reciteSample,
              engine: widget.engine,
              reminders: widget.reminders,
              files: widget.files,
              sender: widget.sender,
              signIn: widget.signIn,
              google: widget.google,
              web: widget.web,
              onRestart: _restart,
              greet: widget.greet,
              openLink: widget.openLink,
              version: widget.version,
              update: widget.update,
              clock: widget.clock,
              ticking: widget.ticking,
            ),
          );
        },
      ),
    );
  }
}

class _Look extends InheritedWidget {
  const _Look({required this.colors, required this.theme, required this.choose, required this.toggle, required super.child});
  final MobinColors colors;

  /// The reader's choice: "auto" (the device's own), "light" or "dark"; the bar's button chooses the other of what is shown.
  final String theme;
  final ValueChanged<String> choose;
  final VoidCallback toggle;

  @override
  bool updateShouldNotify(_Look old) => old.colors != colors || old.theme != theme;
}
