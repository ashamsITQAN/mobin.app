// The reading screen on a wide screen, drawn and kept as pictures: a phone held sideways (one page in a box, as wide
// as 620, that scrolls, under the slim bar with the app's name and the search box) and a tablet. Held to the web
// app's own pictures of the same sizes (mobin.app, 18 Dec 2026), but for the tablet held upright: there the page fills
// the screen as on a phone, and the two pages are for the tablet held sideways (Ahmad, 24 Dec 2026).
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';
import 'package:mobin/app.dart';
import 'package:mobin/data/place.dart';
import 'package:mobin/mushaf/page_shell.dart';
import 'package:mobin/mushaf/reader_screen.dart';

import 'support.dart';

void main() {
  setUpAll(loadFonts);
  for (final (name, size) in const [('wide-phone-003', Size(844, 390)), ('wide-phone2-003', Size(932, 430)), ('wide-tab-003', Size(1280, 800)), ('wide-tabp-003', Size(800, 1280))]) {
    testWidgets(name, (tester) async {
      debugDisableShadows = false;
      await pumpApp(tester, page: 3, size: size, more: {'iqra-wmark': ''});
      await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/$name.png'));
      debugDisableShadows = true;
    });
  }

  // Ahmad's Samsung tablet, 24 Dec 2026: held upright it showed two small pages in the middle of the screen («لا يملأ
  // الشاشة ويترك فيها فراغات محيطة بالصفحة»، «المفروض يستعرض الصفحتين في الوضع الأفقي فقط»).
  for (final mode in ['auto', '1', '2']) {
    testWidgets('a tablet held upright shows one page that fills the screen, «عرض الصفحات» $mode; sideways, the two pages', (tester) async {
      await pumpApp(tester, page: 3, size: const Size(800, 1280), more: {'iqra-wmark': '', 'iqra-mode': mode});
      await tester.pumpAndSettle();
      expect(find.byType(BoxedPage), findsNothing);
      final page = tester.getRect(find.byType(PageShell));
      expect(page.left, lessThanOrEqualTo(4));
      expect(page.right, greaterThanOrEqualTo(796));
      expect(page.bottom, greaterThanOrEqualTo(1270));
      // turned on its side, and back
      tester.view.physicalSize = const Size(1280, 800) * 2;
      await tester.pumpAndSettle();
      expect(find.byType(BoxedPage), mode == '1' ? findsOneWidget : findsNWidgets(2));
      tester.view.physicalSize = const Size(800, 1280) * 2;
      await tester.pumpAndSettle();
      expect(find.byType(BoxedPage), findsNothing);
      expect(find.byType(PageShell), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a tablet of four to three held upright: one page, as wide as its height allows', (tester) async {
    await pumpApp(tester, page: 3, size: const Size(768, 1024), more: {'iqra-wmark': ''});
    await tester.pumpAndSettle();
    expect(find.byType(BoxedPage), findsNothing);
    expect(find.byType(PageShell), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  // The place window on a phone held sideways: the whole screen, one row on top, the ayah beside its content (the web
  // app's landscape and max-height 520; its picture: mobin.app, 19 Dec 2026, a long press on 2:7).
  testWidgets('sheet-land-003', (tester) async {
    debugDisableShadows = false;
    await pumpApp(tester, page: 3, size: const Size(844, 390), more: {'iqra-wmark': ''});
    tester.state<ReaderScreenState>(find.byType(ReaderScreen)).open(const Place(page: 3, surah: 2, ayah: '2:7'), Level.ayah);
    for (var i = 0; i < 30; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
    final sheet = tester.getRect(find.byKey(const ValueKey('sheet-close')));
    expect(sheet.top, 11); // (the row 38 high under the window's line, the button 30 in its middle)
    expect(tester.getRect(find.byKey(const ValueKey('sheet-ayah'))).right, closeTo(823, .5));
    await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/sheet-land-003.png'));
    debugDisableShadows = true;
  });

  group('two pages side by side (a tablet)', () {
    ReaderScreenState reader(WidgetTester tester) => tester.state<ReaderScreenState>(find.byType(ReaderScreen));

    testWidgets('the odd page on the right, and a turn goes two pages', (tester) async {
      await pumpApp(tester, page: 4, size: const Size(1280, 800));
      expect(tester.getRect(find.byKey(const ValueKey(3))).left, greaterThan(tester.getRect(find.byKey(const ValueKey(4))).right));
      reader(tester).go(-1);
      await tester.pumpAndSettle();
      expect(reader(tester).page, 1);
      expect(find.byKey(const ValueKey(2)), findsOneWidget);
      reader(tester).go(1);
      await tester.pumpAndSettle();
      expect(reader(tester).page, 3);
    });

    testWidgets('a long press on the left-hand page opens its ayah, and it is the page now', (tester) async {
      await pumpApp(tester, page: 3, size: const Size(1280, 800));
      final g = await tester.startGesture(reader(tester).whereIs('2:17:2')!);
      await tester.pump(const Duration(milliseconds: 460));
      await g.up();
      await tester.pumpAndSettle();
      expect(reader(tester).page, 4);
      expect(reader(tester).lit.ayahs, contains('2:17'));
    });

    testWidgets('«صفحة» keeps one page on a tablet', (tester) async {
      await pumpApp(tester, page: 3, size: const Size(1280, 800), more: const {'iqra-mode': '1'});
      expect(find.byKey(const ValueKey(4)), findsNothing);
      expect(find.byKey(const ValueKey(3)), findsOneWidget);
    });
  });
}
