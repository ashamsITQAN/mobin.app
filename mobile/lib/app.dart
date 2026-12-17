import 'package:material_ui/material_ui.dart';

import 'data/ayat.dart';
import 'data/meta.dart';
import 'data/store.dart';
import 'mushaf/page_source.dart';
import 'mushaf/reader_screen.dart';
import 'ui/colors.dart';

class MobinApp extends StatefulWidget {
  const MobinApp({super.key, required this.meta, required this.source, required this.ayat, required this.store});
  final Meta meta;
  final PageSource source;
  final AyatSource ayat;
  final Store store;

  @override
  State<MobinApp> createState() => _MobinAppState();
}

class _MobinAppState extends State<MobinApp> {
  /// "auto" follows the device; the bar's button chooses the other of what is shown, as in the web app.
  late String _theme = widget.store.get('theme', 'auto');

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'مبين – القرآن الكريم',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(fontFamily: 'IBM Plex Sans Arabic', useMaterial3: true),
      // The colours are chosen above the app's one screen and handed down to it, so the screen (which holds the windows
      // and a box to write in) lives inside the app's own navigator.
      builder: (context, child) {
        final dark = _theme == 'dark' || (_theme == 'auto' && MediaQuery.platformBrightnessOf(context) == Brightness.dark);
        final colors = dark ? MobinColors.night : MobinColors.light;
        return _Look(
          colors: colors,
          toggle: () => setState(() {
            _theme = dark ? 'light' : 'dark';
            widget.store.set('theme', _theme);
          }),
          // (where the reader writes: the marker and what is selected in the app's own colours)
          child: TextSelectionTheme(
            data: TextSelectionThemeData(cursorColor: colors.ink, selectionColor: colors.tintStrong, selectionHandleColor: colors.accent),
            child: DefaultTextStyle(
              style: TextStyle(fontFamily: 'IBM Plex Sans Arabic', fontSize: 15, color: colors.ink),
              child: child!,
            ),
          ),
        );
      },
      home: Builder(
        builder: (context) {
          final look = context.dependOnInheritedWidgetOfExactType<_Look>()!;
          return DefaultTextStyle(
            style: TextStyle(fontFamily: 'IBM Plex Sans Arabic', fontSize: 15, color: look.colors.ink),
            child: ReaderScreen(meta: widget.meta, source: widget.source, ayat: widget.ayat, store: widget.store, colors: look.colors, onTheme: look.toggle),
          );
        },
      ),
    );
  }
}

class _Look extends InheritedWidget {
  const _Look({required this.colors, required this.toggle, required super.child});
  final MobinColors colors;
  final VoidCallback toggle;

  @override
  bool updateShouldNotify(_Look old) => old.colors != colors;
}
