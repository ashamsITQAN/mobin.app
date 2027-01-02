// «زخرفة المصحف»: the themes of printed mushafs (lib/ui/themes.dart, border.dart), as the web app has them (Ahmad, 31 Dec
// 2026): chosen in the settings, the page's border shown or hidden for each, the page number's frame, the juz's name
// drawn in the head and the hour in two lines beside it, and the theme's header and ayah mark in what is shared.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/app.dart';
import 'package:mobin/mushaf/page_source.dart';
import 'package:mobin/mushaf/reader_screen.dart';
import 'package:mobin/share/share_window.dart';
import 'package:mobin/sheet/place_sheet.dart';
import 'package:mobin/ui/themes.dart';

import 'support.dart';

String _read(String path) => File('../public/$path').readAsStringSync();
PageSource _pages() => PageSource(
  (n) async => ByteData.sublistView(File('test/fixtures/${n.toString().padLeft(3, '0')}.mbn').readAsBytesSync()),
  (s) async => File('test/fixtures/surah-names/${(s == 3 || s == 17 ? 2 : s).toString().padLeft(3, '0')}.svg').readAsStringSync(),
  (j) async => _read('juz-names/${j.toString().padLeft(2, '0')}.svg'),
);

void main() {
  setUpAll(() async {
    await loadFonts();
    OrnArt.bundled = (k) async => _read('ornaments/$k.json');
  });
  tearDown(() {
    wearing = null;
    numberFramed = true;
  });
  Finder key(String k) => find.byKey(ValueKey(k));
  ReaderScreenState reader(WidgetTester t) => t.state<ReaderScreenState>(find.byType(ReaderScreen));
  Future<void> wait(WidgetTester t) async {
    for (var i = 0; i < 3; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
      await t.pumpAndSettle();
    }
  }

  Future<void> open(WidgetTester t, String theme, {int page = 3, Size size = const Size(390, 844), Brightness brightness = Brightness.light, Map<String, Object> more = const {}}) async {
    if (theme.isNotEmpty) wearing = await t.runAsync(() => OrnArt.load(ornTheme(theme)!));
    await pumpApp(t, page: page, size: size, brightness: brightness, source: _pages(), more: {'iqra-ornament': theme, 'iqra-wmark': '', ...more});
    await t.pump(const Duration(seconds: 10));
    await wait(t);
  }

  Future<void> press(WidgetTester t, String k) async {
    await t.ensureVisible(key(k));
    await t.pumpAndSettle();
    await t.tap(key(k));
    await wait(t);
  }

  Future<void> choose(WidgetTester t, String k, String word) async {
    await t.ensureVisible(key(k));
    await t.pumpAndSettle();
    await t.tap(find.descendant(of: key(k), matching: find.text(word)));
    await wait(t);
  }

  test('eight themes, each with its colours, its pieces and its measure', () async {
    expect(ornThemes, hasLength(8));
    for (final theme in ornThemes) {
      final art = await OrnArt.load(theme);
      expect(art.numberSize.width, greaterThan(art.numberSize.height), reason: theme.key);
      expect(art.border == null, theme.key == 'm1405c', reason: '${theme.key}: the coloured 1405 alone has no border');
      if (art.border case final border?) {
        final plan = border.plan(390, 700);
        expect(plan, isNotNull, reason: theme.key);
        expect(plan!.inside.width, inInclusiveRange(290, 380), reason: theme.key);
      }
    }
  });

  // (1.0.14's first trial, 1 Jan 2027: the page's border asked `debugDisposed` as it was drawn. Tests answer it; a phone's build throws.)
  test('nothing asks what only a test build can answer', () {
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      expect(f.readAsStringSync(), isNot(matches(RegExp(r'\.debug(Disposed|NeedsPaint|NeedsLayout|Layer)\b'))), reason: f.path);
    }
  });

  testWidgets('a theme is chosen in the settings; its border is hidden on a phone until it is asked for', (t) async {
    await open(t, '');
    reader(t).setSettings(true);
    await t.pumpAndSettle();
    expect(key('seg-ornfr'), findsNothing, reason: 'Mobin\'s own ornament has no border');
    await press(t, 'orn-m1441');
    expect(wearing?.theme.key, 'm1441');
    expect(key('page-border'), findsNothing);
    await choose(t, 'seg-ornfr', 'إظهار');
    expect(key('page-border'), findsWidgets);
    expect(reader(t).widget.store.get('ornframe-m1441', ''), '1');
    expect(numberFramed, isTrue);
    await choose(t, 'seg-ornnf', 'إخفاء');
    expect(numberFramed, isFalse);
    await press(t, 'orn-');
    expect(wearing, isNull);
    expect(key('page-border'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('on a wide screen the border is there at first', (t) async {
    await open(t, 'm1443', size: const Size(1100, 800));
    expect(key('page-border'), findsWidgets);
    expect(t.takeException(), isNull);
  });

  testWidgets('the juz\'s name is drawn in the head, and says the written one', (t) async {
    final handle = t.ensureSemantics();
    await open(t, '');
    expect(key('head-juz-drawn'), findsWidgets);
    expect(find.text('الجزء ١'), findsNothing);
    expect(find.bySemanticsLabel('الجزء ١'), findsWidgets);
    handle.dispose();
  });

  for (final width in [360.0, 390.0]) {
    testWidgets('full screen on a phone of $width: the hour stands in two lines between the two drawn names', (t) async {
      await open(t, '', page: 293, size: Size(width, 844), more: {'iqra-statbar': 'hide'});
      reader(t).setFull(true);
      await wait(t);
      final hour = t.getRect(key('head-clock')), name = t.getRect(key('head-name-drawn')), juz = t.getRect(key('head-juz-drawn'));
      expect(hour.height, greaterThan(hour.width * .9));
      expect(hour.overlaps(name), isFalse);
      expect(hour.overlaps(juz), isFalse);
      expect(t.takeException(), isNull);
    });
  }

  for (final (name, theme, page, size, brightness, more) in <(String, String, int, Size, Brightness, Map<String, Object>)>[
    ('theme-m1441-293', 'm1441', 293, const Size(390, 844), Brightness.light, {'iqra-ornframe-m1441': '1'}),
    ('theme-m1440-604-dark', 'm1440', 604, const Size(390, 844), Brightness.dark, {}),
    ('theme-m1414-wide', 'm1414', 176, const Size(1000, 800), Brightness.light, {}),
    ('theme-m1405c-293', 'm1405c', 293, const Size(390, 844), Brightness.light, {}),
  ]) {
    testWidgets(name, (t) async {
      debugDisableShadows = false;
      await open(t, theme, page: page, size: size, brightness: brightness, more: more);
      await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/$name.png'));
      debugDisableShadows = true;
    });
  }

  testWidgets('what is shared wears the theme\'s ayah mark and surah header', (t) async {
    Future<Uint8List> picture(String theme, Place place) async {
      await open(t, theme, page: place.page);
      reader(t).open(place, Level.ayah);
      await t.pumpAndSettle();
      await press(t, 'sheet-share');
      await press(t, 'shr-kind-bare');
      ShareWindowState window() => t.state<ShareWindowState>(find.byType(ShareWindow));
      for (var i = 0; i < 40 && window().png == null; i++) {
        await wait(t);
      }
      if (Platform.environment['SHOW'] case final dir?) File('$dir/share-$theme-${place.ayah}.png').writeAsBytesSync(window().png!);
      return (await t.runAsync(() async {
        final im = (await (await ui.instantiateImageCodec(window().png!)).getNextFrame()).image;
        return (await im.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List();
      }))!;
    }

    int pink(Uint8List px) {
      var n = 0;
      for (var i = 0; i < px.length; i += 4) {
        if (px[i] > 180 && px[i + 1] < 110 && px[i + 2] > 110) n++;
      }
      return n;
    }

    expect(pink(await picture('m1441', const Place(page: 3, surah: 2, ayah: '2:7'))), greaterThan(30), reason: 'the flowers of 1441\'s mark');
    await t.pumpWidget(const SizedBox());
    expect(pink(await picture('m1441', const Place(page: 604, surah: 112, ayah: '112:1'))), greaterThan(400), reason: 'the flowers of its header');
  });
}
