import 'package:material_ui/material_ui.dart';

import 'data/meta.dart';
import 'data/store.dart';
import 'mushaf/page_source.dart';
import 'mushaf/reader_screen.dart';
import 'ui/colors.dart';

class MobinApp extends StatefulWidget {
  const MobinApp({super.key, required this.meta, required this.source, required this.store});
  final Meta meta;
  final PageSource source;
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
      builder: (context, child) {
        final dark = _theme == 'dark' || (_theme == 'auto' && MediaQuery.platformBrightnessOf(context) == Brightness.dark);
        final colors = dark ? MobinColors.night : MobinColors.light;
        return DefaultTextStyle(
          style: TextStyle(fontFamily: 'IBM Plex Sans Arabic', fontSize: 15, color: colors.ink),
          child: ReaderScreen(
            meta: widget.meta,
            source: widget.source,
            store: widget.store,
            colors: colors,
            onTheme: () => setState(() {
              _theme = dark ? 'light' : 'dark';
              widget.store.set('theme', _theme);
            }),
          ),
        );
      },
      home: const SizedBox.shrink(),
    );
  }
}
