// «طبعة ١٤٠٥»: the 1405 print is chosen in the settings, the app starts again in it at the page of the ayah the reader
// was at; its pages are read from the site and drawn as the current print's are, and each ayah's content is found in
// the current print's files (the web app's ED, cp(), cpRange()).
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/app.dart';
import 'package:mobin/data/edition.dart';
import 'package:mobin/data/meta.dart';
import 'package:mobin/data/place.dart';
import 'package:mobin/mushaf/page_source.dart';
import 'package:mobin/mushaf/reader_screen.dart';
import 'package:mobin/ui/ornament.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

void main() {
  setUpAll(loadFonts);
  ReaderScreenState reader(WidgetTester tester) => tester.state<ReaderScreenState>(find.byType(ReaderScreen));
  Future<String?> kept(String key) async => (await SharedPreferences.getInstance()).getString('iqra-$key');
  Finder key(String k) => find.byKey(ValueKey(k));
  const quiet = {'iqra-wmark': '', 'iqra-apptour': '9', 'iqra-tstour': '9'};

  testWidgets('choosing «طبعة ١٤٠٥» keeps it, and the ayah the reader was at, and starts the app again', (tester) async {
    var again = 0;
    await pumpApp(tester, page: 121, more: quiet, reboot: () => again++);
    reader(tester).setSettings(true);
    await tester.pumpAndSettle();
    await tester.tap(key('opt-mushaf'));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: key('seg-mushaf'), matching: find.text('طبعة ١٤٠٥')));
    await tester.pump();
    expect(await kept('mushaf'), '1405');
    expect(await kept('mushaf-at'), '5:78');
    expect(again, 1);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('a page of 1405 is read from the site and drawn; its ayat find their content in the current print\'s files', (tester) async {
    final printed = fixtureMeta(), old = Meta.parse(File('test/fixtures/1405/meta-1405.json').readAsStringSync());
    final asked = <String>[], fetched = <String>[];
    final content = fixtureContent(asked: asked)..edition = Edition('1405', old, printed);
    final source = PageSource(
      PageSource.site('pages-1405', null, (path) async {
        fetched.add(path);
        return File('test/fixtures/1405/${path.split('/').last}').readAsStringSync();
      }, apart: false),
    );
    await pumpApp(tester, page: 121, more: {...quiet, 'iqra-wmark': 'gharib', 'iqra-mushaf': '1405'}, meta: old, source: source, content: content);
    expect(fetched, contains('pages-1405/121.svg'));
    final page = source.peek(121)!;
    expect(page.number, 121);
    expect(page.root.byClass('ayah-fragment').first['data-ayah-key'], '5:77');
    // the ghareeb's colours come from both files the page spans
    expect(asked, containsAll(['content/muyassar-of-ghareeb-al-quran/120.json', 'content/muyassar-of-ghareeb-al-quran/121.json']));
    // 5:77 opens with its content of the current print's page 120
    final at = reader(tester).whereIs('5:77:1')!;
    await tester.longPressAt(at);
    await tester.pumpAndSettle();
    expect(reader(tester).place?.ayah, '5:77');
    expect(reader(tester).level, Level.ayah);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();
    expect(asked.where((p) => p.contains('/120.json') && p.startsWith('content/al-mokhtasar')), isNotEmpty);
  });

  // the page's number and the surahs' headers stand in this print's own ayah mark (Ahmad, 30 Dec 2026)
  for (final (page, dark) in [(121, false), (604, false), (604, true), (598, false)]) {
    final name = 'ed-$page${dark ? '-night' : ''}';
    testWidgets(name, (tester) async {
      debugDisableShadows = false;
      oldMark = true;
      addTearDown(() => oldMark = false);
      final printed = fixtureMeta(), old = Meta.parse(File('test/fixtures/1405/meta-1405.json').readAsStringSync());
      final content = fixtureContent()..edition = Edition('1405', old, printed);
      final source = PageSource(PageSource.site('pages-1405', null, (path) async => File('test/fixtures/1405/${path.split('/').last}').readAsStringSync(), apart: false));
      // (598 on a wide screen: the prostration's mark beside it, which this print's files do not carry)
      await pumpApp(tester, page: page, size: page == 598 ? const Size(1280, 900) : const Size(390, 844), more: {...quiet, 'iqra-mushaf': '1405', if (dark) 'iqra-theme': 'dark'}, meta: old, source: source, content: content);
      if (page == 598) expect(find.text('سجدة'), findsOneWidget);
      await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/$name.png'));
      debugDisableShadows = true;
    });
  }

  test('the frame of each print: as wide and as high as its place, whatever its width', () {
    addTearDown(() => oldMark = false);
    for (final o in [false, true]) {
      oldMark = o;
      for (final r in [const Rect.fromLTWH(10, 20, 62, 28), const Rect.fromLTWH(-5, 0, 330, 26), const Rect.fromLTWH(0, 0, 1000, 120)]) {
        for (final s in [false, true]) {
          final b = ornament(r, silhouette: s).getBounds();
          for (final (x, y) in [(b.left, r.left), (b.top, r.top), (b.right, r.right), (b.bottom, r.bottom)]) {
            expect(x, moreOrLessEquals(y, epsilon: r.height * .003));
          }
        }
      }
    }
  });
}
