// The reading screen on a wide screen, drawn and kept as pictures: a phone held sideways (one page in a box, as wide
// as 620, that scrolls, under the slim bar with the app's name and the search box) and a tablet. Held to the web
// app's own pictures of the same sizes (mobin.app, 18 Dec 2026).
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';
import 'package:mobin/app.dart';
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
