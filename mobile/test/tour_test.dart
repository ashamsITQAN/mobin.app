// The rounds of tips (the web app's tour()): asked for by «؟» in the place window, the settings and «مساحتي», by
// «تلميحات التطبيق» and «تلميحات التسميع»; by themselves only steps a later update added. Held to the web app's own
// picture of the place window's round (mobin.app, 19 Dec 2026).

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/app.dart';
import 'package:mobin/data/place.dart';
import 'package:mobin/mushaf/reader_screen.dart';
import 'package:mobin/space/space_window.dart';
import 'package:mobin/ui/exact_text.dart';
import 'package:mobin/ui/tour.dart';
import 'package:mobin/ui/window.dart';

import 'support.dart';

void main() {
  setUpAll(loadFonts);
  ReaderScreenState reader(WidgetTester tester) => tester.state<ReaderScreenState>(find.byType(ReaderScreen));
  Finder key(String k) => find.byKey(ValueKey(k));
  String said(WidgetTester tester) => (tester.widget<ExactText>(key('tour-text'))).text;
  String count(WidgetTester tester) => (tester.widget<ExactText>(key('tour-n'))).text;
  Finder words(String s) => find.byWidgetPredicate((w) => w is ExactText && w.text == s || w is Text && w.data == s);

  testWidgets('the place window\'s «؟»: what the service is for, then the window\'s parts; «التالي», «تم»', (tester) async {
    await pumpApp(tester, page: 3);
    reader(tester).open(const Place(page: 3, surah: 2, ayah: '2:7'), Level.ayah);
    await tester.pumpAndSettle();
    expect(key('tour-box'), findsNothing);
    await tester.tap(key('sheet-help'));
    await tester.pumpAndSettle();
    expect(said(tester), startsWith('المختصر في تفسير القرآن'));
    expect(count(tester), '١ من ٧');
    // nothing under the round answers a touch
    await tester.tapAt(const Offset(195, 120));
    await tester.pumpAndSettle();
    expect(key('tour-box'), findsOneWidget);
    for (var i = 0; i < 6; i++) {
      await tester.tap(key('tour-next'));
      await tester.pumpAndSettle();
    }
    expect(tester.widget<PlainButton>(key('tour-next')).name, 'تم');
    await tester.tap(key('tour-next'));
    await tester.pumpAndSettle();
    expect(key('tour-box'), findsNothing);
    expect(reader(tester).place, isNotNull);
  });

  // (Ahmad, 19 Dec: on his phone every ring stood lower than its part, by the height of the phone's status bar)
  testWidgets('under the phone\'s status bar each ring stands round its own part', (tester) async {
    tester.view.viewPadding = const FakeViewPadding(top: 102, bottom: 53);
    tester.view.padding = const FakeViewPadding(top: 102, bottom: 53);
    addTearDown(tester.view.resetViewPadding);
    addTearDown(tester.view.resetPadding);
    await pumpApp(tester, page: 3);
    reader(tester).open(const Place(page: 3, surah: 2, ayah: '2:7'), Level.ayah);
    await tester.pumpAndSettle();
    await tester.tap(key('sheet-help'));
    await tester.pumpAndSettle();
    final tours = reader(tester).tours, n = tours.steps!.length;
    for (var i = 0; i < n; i++) {
      final at = tester.getTopLeft(key('tour')), ring = (tester.widget<CustomPaint>(key('tour-ring')).painter as dynamic).ring as Rect;
      final part = spotRect(spotOf(tours.steps![tours.at].spot)!)!;
      expect(ring.shift(at).center.dy, closeTo(part.center.dy, 4.5), reason: 'step ${i + 1}');
      expect(ring.shift(at).center.dx, closeTo(part.center.dx, 4.5), reason: 'step ${i + 1}');
      await tester.tap(key('tour-next'));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('the device\'s back ends the round first, then closes the window', (tester) async {
    await pumpApp(tester, page: 3);
    reader(tester).open(const Place(page: 3, surah: 2, ayah: '2:7'), Level.ayah);
    await tester.pumpAndSettle();
    await tester.tap(key('sheet-help'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(key('tour-box'), findsNothing);
    expect(reader(tester).place, isNotNull);
  });

  testWidgets('the settings\' «؟» shows its section\'s round; «تلميحات التطبيق» the app\'s whole round', (tester) async {
    await pumpApp(tester, page: 3);
    reader(tester).setSettings(true);
    await tester.pumpAndSettle();
    expect(key('tour-box'), findsNothing); // (the first visit only takes the round as seen)
    await tester.tap(key('set-help'));
    await tester.pumpAndSettle();
    expect(said(tester), startsWith('طريقة عرض المصحف'));
    await tester.tap(key('tour-skip'));
    await tester.pumpAndSettle();
    expect(key('tour-box'), findsNothing);

    await tester.ensureVisible(words('تلميحات التطبيق'));
    await tester.pumpAndSettle();
    await tester.tap(words('تلميحات التطبيق'));
    await tester.pumpAndSettle();
    expect(reader(tester).settingsOpen, isFalse);
    expect(said(tester), startsWith('هذا المصحف كما طُبع'));
    final steps = tester.state(find.byType(TourLayer)).widget as TourLayer;
    expect(steps.tours.steps!.map((s) => s.spot.split('|').first), [
      'page-art',
      'find-open',
      'me-open',
      'ts-go',
      'hifz-open',
      'lis-go',
      'marks-go',
      'theme-go',
      'bar-idx',
      'set-open',
      'pnum',
      'pmark',
      'set-open',
      'set-open',
      'me-open',
      'page-art',
    ]);
  });

  testWidgets('a round taken as seen comes back by itself only with what a later update added, marked «جديد»', (tester) async {
    await pumpApp(tester, page: 3, more: const {'iqra-settour-mushaf': '4'});
    reader(tester).setSettings(true);
    await tester.pumpAndSettle();
    expect(said(tester), startsWith('جديد: كل إعداد يظهر باسمه ومفتاحه فقط'));
    expect(count(tester), '١ من ١');
  });

  testWidgets('«مساحتي»\'s «؟»: its tabs, then the tab shown', (tester) async {
    await pumpApp(tester, page: 3);
    reader(tester).openSpace(SpaceTab.marks);
    await tester.pumpAndSettle();
    await tester.tap(key('ac-help'));
    await tester.pumpAndSettle();
    expect(said(tester), startsWith('مساحتي: نشاطك'));
    await tester.tap(key('tour-next'));
    await tester.pumpAndSettle();
    expect(said(tester), startsWith('علاماتي:'));
  });

  for (final (name, dark) in const [('tour-sheet', false), ('tour-sheet-dark', true)]) {
    testWidgets(name, (tester) async {
      debugDisableShadows = false;
      await pumpApp(tester, page: 3, brightness: dark ? Brightness.dark : Brightness.light);
      reader(tester).open(const Place(page: 3, surah: 2, ayah: '2:7'), Level.ayah);
      await tester.pumpAndSettle();
      await tester.tap(key('sheet-help'));
      await tester.pumpAndSettle();
      await tester.tap(key('tour-next'));
      await tester.pumpAndSettle();
      await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/$name.png'));
      debugDisableShadows = true;
    });
  }
}
