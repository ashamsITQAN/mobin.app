// The phone's own clock and buttons over the app (Ahmad, 30 Dec 2026, of the three buttons of an Android phone, which had a
// dark band behind them: «اجعل التطبيق فوق أزرار التنقل بحيث تظهر أزرار التنقل شفافة»).
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/app.dart';
import 'package:mobin/mushaf/page_source.dart';
import 'package:mobin/mushaf/reader_screen.dart';

import 'support.dart';

void main() {
  setUpAll(loadFonts);
  SystemUiOverlayStyle bars(WidgetTester tester) => tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(find.byType(AnnotatedRegion<SystemUiOverlayStyle>).first).value;
  // a phone of 360 x 772 with a clock 28 high and three buttons 48 high, as in his picture
  void buttons(WidgetTester tester) {
    tester.view.padding = const FakeViewPadding(top: 56, bottom: 96);
    tester.view.viewPadding = const FakeViewPadding(top: 56, bottom: 96);
  }

  testWidgets('the buttons have no band behind them: the table goes on under them, in full screen too', (tester) async {
    buttons(tester);
    await pumpApp(tester, page: 82, size: const Size(360, 772), more: const {'iqra-book': '1'});
    final s = bars(tester);
    expect(s.systemNavigationBarColor, const Color(0x00000000));
    expect(s.systemNavigationBarContrastEnforced, isFalse);
    expect(s.systemNavigationBarIconBrightness, Brightness.dark);
    expect(s.statusBarIconBrightness, Brightness.dark);
    expect(SystemChrome.latestStyle?.systemNavigationBarContrastEnforced, isFalse); // (what the phone is told)
    tester.state<ReaderScreenState>(find.byType(ReaderScreen)).setFull(true);
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byKey(const ValueKey('table-foot'))), const Rect.fromLTWH(0, 724, 360, 48));
    expect(tester.getRect(find.byKey(const ValueKey('leaf'))).bottom, lessThanOrEqualTo(724)); // the page stands above them
    await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/phone-buttons-full.png'));
  });

  // Ahmad, 30 Dec 2026, two pictures of a phone set to its own dark look with the app in the day's: the clock was white on the
  // page's paper («عند إظهار الشريط تختفي الساعة في شريط الإشعارات… وفي الوضع العادي تختفي الساعة في ملء الشاشة»).
  for (final book in ['0', '1']) {
    testWidgets('a phone set dark, the app chosen light: the clock is dark, bar or full screen (book $book)', (tester) async {
      buttons(tester);
      await pumpApp(tester, page: 82, size: const Size(360, 772), brightness: Brightness.dark, more: {'iqra-book': book, 'iqra-theme': 'light'});
      for (final full in [false, true]) {
        tester.state<ReaderScreenState>(find.byType(ReaderScreen)).setFull(full);
        await tester.pumpAndSettle();
        expect(SystemChrome.latestStyle?.statusBarIconBrightness, Brightness.dark);
        expect(SystemChrome.latestStyle?.statusBarBrightness, Brightness.light);
      }
    });
    testWidgets('a phone set light, the app chosen dark: the clock is light, bar or full screen (book $book)', (tester) async {
      buttons(tester);
      await pumpApp(tester, page: 82, size: const Size(360, 772), more: {'iqra-book': book, 'iqra-theme': 'dark'});
      for (final full in [false, true]) {
        tester.state<ReaderScreenState>(find.byType(ReaderScreen)).setFull(full);
        await tester.pumpAndSettle();
        expect(SystemChrome.latestStyle?.statusBarIconBrightness, Brightness.light);
        expect(SystemChrome.latestStyle?.statusBarBrightness, Brightness.dark);
      }
    });
  }

  testWidgets('at night they are drawn light; over the opening screen, whose ground is light, dark', (tester) async {
    buttons(tester);
    final page = (await tester.runAsync(() => PageSource().page(110)))!;
    await pumpApp(tester, size: const Size(360, 772), brightness: Brightness.dark, opening: () async => page, settle: false);
    await tester.pump();
    expect(bars(tester).systemNavigationBarIconBrightness, Brightness.dark);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey('splash')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 50));
    expect(bars(tester).systemNavigationBarIconBrightness, Brightness.light);
    expect(bars(tester).statusBarIconBrightness, Brightness.light);
  });

  testWidgets('an old Android that keeps the app above its buttons is left its own band', (tester) async {
    tester.view.padding = const FakeViewPadding(top: 56);
    tester.view.viewPadding = const FakeViewPadding(top: 56);
    await pumpApp(tester, page: 82, size: const Size(360, 772));
    expect(bars(tester).systemNavigationBarColor, isNull);
    expect(bars(tester).systemNavigationBarIconBrightness, isNull);
  });
}
