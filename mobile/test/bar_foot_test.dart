// «مكان الشريط» and «شريط الحالة في ملء الشاشة» (Ahmad, 30 Dec 2026).
import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/app.dart';
import 'package:mobin/mushaf/reader_screen.dart';
import 'package:mobin/settings/bar_tab.dart';
import 'package:mobin/ui/ornament.dart';
import 'package:mobin/ui/top_bar.dart';

import 'support.dart';

void main() {
  setUpAll(loadFonts);
  Finder key(String k) => find.byKey(ValueKey(k));
  ReaderScreenState reader(WidgetTester tester) => tester.state<ReaderScreenState>(find.byType(ReaderScreen));
  const size = Size(360, 772), foot = {'iqra-bar-at': 'foot', 'iqra-wmark': ''}, away = {'iqra-statbar': 'hide', 'iqra-wmark': ''};
  // a phone with a clock 28 high and three buttons 48 high, and a camera's hole in the middle of its top
  void phone(WidgetTester tester, {bool hole = false}) {
    tester.view.padding = const FakeViewPadding(top: 56, bottom: 96);
    tester.view.viewPadding = const FakeViewPadding(top: 56, bottom: 96);
    if (hole) tester.view.displayFeatures = const [DisplayFeature(bounds: Rect.fromLTRB(167, 8, 193, 28), type: DisplayFeatureType.cutout, state: DisplayFeatureState.unknown)];
  }

  int nine() => DateTime(2026, 12, 30, 19, 56).millisecondsSinceEpoch;
  Future<void> swipe(WidgetTester tester, double dy) async {
    await tester.flingFrom(const Offset(180, 400), Offset(0, dy), 1200);
    await tester.pumpAndSettle();
  }

  for (final book in ['0', '1']) {
    testWidgets('the bar at the foot (book $book): joined to the edge, the page above it, the swipes turned about', (tester) async {
      phone(tester);
      await pumpApp(tester, page: 176, size: size, more: {...foot, 'iqra-book': book});
      await tester.pumpAndSettle();
      final bar = tester.getRect(find.byType(TopBar));
      expect(bar.bottom, 724); // on the phone's own room, which is painted as the bar's
      expect(tester.getRect(key('bar-foot-room')), const Rect.fromLTWH(0, 724, 360, 48));
      expect(tester.getRect(key('page-foot')).bottom, lessThanOrEqualTo(bar.top));
      expect(tester.getRect(key('page-head')).top, lessThan(28 + 12)); // the head right under the phone's clock
      await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/bar-foot-$book.png'));
      await swipe(tester, -200);
      expect(reader(tester).full, isFalse);
      await swipe(tester, 200);
      expect(reader(tester).full, isTrue);
      expect(find.byType(TopBar), findsNothing);
      await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/bar-foot-$book-full.png'));
      await swipe(tester, 200);
      expect(reader(tester).full, isTrue);
      await swipe(tester, -200);
      expect(reader(tester).full, isFalse);
      expect(tester.getRect(find.byType(TopBar)), bar);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the floating search stands above a bar at the foot, and answers there', (tester) async {
    phone(tester);
    await pumpApp(tester, page: 176, size: size, more: foot);
    reader(tester).setDock(true, keep: true);
    await tester.pumpAndSettle();
    expect(tester.getRect(key('find-open')).bottom, lessThanOrEqualTo(tester.getRect(find.byType(TopBar)).top));
    await tester.tap(key('find-open'));
    await tester.pumpAndSettle();
    expect(reader(tester).findOpen, isTrue);
  });

  testWidgets('«مفتاح الصفحة التالية»: off as it opens; on, the next page\'s first word at the left corner', (tester) async {
    Finder word() => find.byType(NextWord);
    await pumpApp(tester, page: 3, more: const {'iqra-wmark': ''});
    await tester.pumpAndSettle();
    expect(word(), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await pumpApp(tester, page: 3, more: const {'iqra-wmark': '', 'iqra-nextw': '1'});
    await tester.pumpAndSettle();
    final at = tester.getRect(word().first);
    expect(at.right, lessThan(tester.getRect(key('pnum').first).left));
    expect(at.center.dy, closeTo(tester.getRect(key('pnum').first).center.dy, 3));
    await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/next-word-003.png'));
  });

  test('the next page\'s key is as wide as the web\'s: a short first word brings the one after it', () async {
    // (the web app's own firstWordOf on these pages, to the nearest unit: «إن الذين» on 3, «مثلهم» on 4, «تلك الرسل» on 42)
    const want = {2: (17, 20), 3: (49, 32), 4: (42, 24), 42: (71, 27), 176: (49, 27), 186: (33, 27), 293: (43, 32), 443: (36, 26), 567: (28, 24), 604: (43, 27)};
    for (final MapEntry(key: n, value: (w, h)) in want.entries) {
      final (box, _) = firstWordOf(await fixturePages().page(n))!;
      expect(box.width, closeTo(w, 1.6), reason: 'page $n');
      expect(box.height, closeTo(h, 1.6), reason: 'page $n');
    }
  });

  testWidgets('held sideways, and on a tablet, the bar is at the top all the same', (tester) async {
    for (final s in const [Size(772, 360), Size(820, 1180)]) {
      await pumpApp(tester, page: 176, size: s, more: foot);
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byType(TopBar)).top, 0);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('its choice is in the bar\'s settings, and the reset puts it back at the top', (tester) async {
    await pumpApp(tester, page: 3, more: const {'iqra-wmark': ''});
    Future<void> settle() async {
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }
    }

    await tester.pumpAndSettle();
    await tester.tap(key('set-open'));
    await settle();
    await tester.tap(find.text('المظهر والتلوين'));
    await settle();
    await tester.tap(find.text('اختيار الأزرار'));
    await settle();
    await tester.tap(find.text('أسفل الشاشة'));
    await settle();
    expect(find.textContaining('اسحب الصفحة إلى أسفل'), findsOneWidget);
    expect(tester.getRect(find.byType(TopBar)).bottom, 844);
    await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/bar-foot-settings.png'));
    await tester.ensureVisible(key('bar-reset'));
    await tester.pump();
    await tester.tap(key('bar-reset'));
    await settle();
    expect(find.text(BarTab.resetWords), findsOneWidget);
    expect(tester.getRect(find.byType(TopBar)).top, 0);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpWidget(const SizedBox());
  });

  group('the status bar put away', () {
    late List<MethodCall> told;
    setUp(() {
      told = [];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method.startsWith('SystemChrome.setEnabled')) told.add(call);
        return null;
      });
    });
    tearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));

    for (final (hole, book, page) in const [(true, '0', 176), (true, '1', 176), (false, '0', 176), (true, '0', 3)]) {
      testWidgets('full screen: the page goes up, the hour in its head (hole $hole, book $book, page $page)', (tester) async {
        phone(tester, hole: hole);
        await pumpApp(tester, page: page, size: size, more: {...away, 'iqra-book': book}, clock: nine);
        await tester.pumpAndSettle();
        told.clear();
        expect(key('head-clock'), findsNothing);
        expect(told, isEmpty);
        reader(tester).setFull(true);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 80));
        expect(tester.takeException(), isNull);
        await tester.pump(const Duration(milliseconds: 400));
        expect(told.last.arguments, ['SystemUiOverlay.bottom']);
        expect(tester.getRect(key('page-head')).top, lessThan(12));
        expect(find.text('٧:٥٦'), findsOneWidget);
        final hour = tester.getRect(key('head-clock'));
        if (hole) {
          expect(hour.overlaps(const Rect.fromLTRB(167, 8, 193, 28)), isFalse);
        } else {
          expect(hour.center.dx, closeTo(180, 12));
        }
        expect(hour.left, greaterThan(tester.getRect(key('head-juz')).right));
        await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/status-away-$book-$page${hole ? '-hole' : ''}.png'));
        reader(tester).setFull(false);
        await tester.pumpAndSettle();
        expect(key('head-clock'), findsNothing);
        expect(told.last.method, 'SystemChrome.setEnabledSystemUIMode');
        expect(tester.getRect(find.byType(TopBar)).top, 28);
      });
    }

    testWidgets('shown (as it opens), nothing changes; an iPhone with a notch keeps the page under it', (tester) async {
      phone(tester);
      await pumpApp(tester, page: 176, size: size, clock: nine, more: const {'iqra-wmark': ''});
      told.clear(); // (what the last page put back as it went)
      reader(tester).setFull(true);
      await tester.pumpAndSettle();
      expect(told, isEmpty);
      expect(key('head-clock'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      tester.view.padding = const FakeViewPadding(top: 118, bottom: 68);
      tester.view.viewPadding = const FakeViewPadding(top: 118, bottom: 68);
      await pumpApp(tester, page: 176, size: const Size(393, 852), clock: nine, more: away);
      reader(tester).setFull(true);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      expect(tester.getRect(key('page-head')).top, greaterThanOrEqualTo(59));
      expect(find.text('٧:٥٦'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('its choice is in «المظهر والتلوين»', (tester) async {
      await pumpApp(tester, page: 3, more: const {'iqra-wmark': ''});
      await tester.pumpAndSettle();
      await tester.tap(key('set-open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('المظهر والتلوين'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('إخفاء شريط الحالة'));
      await tester.pumpAndSettle();
      await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/status-settings.png'));
    });
  });
}
