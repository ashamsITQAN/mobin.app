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
import 'package:mobin/sheet/ayah_block.dart';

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

  // Ahmad's Huawei tablet, 30 Dec 2026, 1000 by 600: the head and the foot were as high as on a computer beside pages of 300
  // («ليس فيها تناسب»). Their numbers are the site's own (tools/browser-tests/t_tablet_fit.js).
  testWidgets('a small tablet held sideways: the head and the foot keep their share of the page', (tester) async {
    debugDisableShadows = false;
    await pumpApp(tester, page: 3, size: const Size(1000, 600), more: {'iqra-wmark': '', 'iqra-book': '1', 'iqra-nextw': '1'});
    await tester.pumpAndSettle();
    expect(find.byType(BoxedPage), findsNWidgets(2));
    final page = tester.getRect(find.byType(BoxedPage).first);
    final head = tester.getRect(find.byKey(const ValueKey('page-head')).first), foot = tester.getRect(find.byKey(const ValueKey('page-foot')).first);
    expect((head.height + foot.height) / page.height, lessThan(.13));
    expect(foot.height, greaterThanOrEqualTo(23));
    expect(page.bottom, lessThanOrEqualTo(600));
    final word = tester.getRect(find.byKey(const ValueKey('next-word')).first), number = tester.getRect(find.byKey(const ValueKey('pnum')).first);
    expect(word.right, lessThan(number.left)); // (it had stood over the number)
    expect(BoxedPage.boxHead(900), 57);
    expect(BoxedPage.boxFoot(900), 38);
    for (var h = 300.0; h < 1100; h += 7) {
      final a = BoxedPage.roomFor(h);
      expect(BoxedPage.heightFor(a), lessThanOrEqualTo(h));
      expect(a, greaterThanOrEqualTo(h - 99.5));
    }
    expect(tester.takeException(), isNull);
    await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/wide-tabs-003.png'));
    debugDisableShadows = true;
  });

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

  // The place window on a phone held sideways: narrower than the screen and in its middle, with the upright window's own
  // rows, each made lower, and one column that scrolls, the ayah first (Ahmad, 26 Dec 2026; until then the whole screen,
  // one row on top, the ayah beside its content). The numbers are the web app's own, read from it at 844 x 390 (its
  // landscape and max-height 520).
  testWidgets('sheet-land-003', (tester) async {
    debugDisableShadows = false;
    await pumpApp(tester, page: 3, size: const Size(844, 390), more: {'iqra-wmark': ''});
    tester.state<ReaderScreenState>(find.byType(ReaderScreen)).open(const Place(page: 3, surah: 2, ayah: '2:7'), Level.ayah);
    for (var i = 0; i < 30; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
    Rect at(String k) => tester.getRect(find.byKey(ValueKey(k)));
    expect(at('sheet-close'), const Rect.fromLTWH(137, 12, 30, 30));
    expect(at('sheet-help'), const Rect.fromLTWH(177, 12, 30, 30));
    expect(at('sheet-levels').right, 707);
    expect(at('sheet-levels').top, 48.5);
    expect(at('sheet-levels').height, 25);
    expect(at('sheet-listen').topLeft, const Offset(137, 46));
    expect(at('sheet-listen').height, 30);
    expect(at('sheet-tabs').top, 76);
    expect(at('sheet-subs').top, 116);
    expect(at('sheet-subs').height, 25);
    expect(at('sheet-body'), const Rect.fromLTWH(123, 141, 598, 206));
    expect(at('nav-prev').top, 352);
    expect(at('nav-prev').height, 27);
    // the ayah is the first thing in the column, and goes up with it
    final ayah = find.descendant(of: find.byKey(const ValueKey('sheet-body')), matching: find.byType(AyahBlock));
    final before = tester.getRect(ayah).top;
    expect(before, 149);
    await tester.drag(find.byKey(const ValueKey('sheet-body')), const Offset(0, -120));
    await tester.pumpAndSettle();
    expect(tester.getRect(ayah).top, lessThan(before - 80));
    expect(at('sheet-subs').top, 116); // (the tabs and the sources stay)
    await tester.drag(find.byKey(const ValueKey('sheet-body')), const Offset(0, 400));
    await tester.pumpAndSettle();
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
