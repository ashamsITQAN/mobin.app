// «إعدادات الشريط العلوي» (Ahmad, 27 Dec 2026): the reader's own top bar, as on the web.
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/mushaf/reader_screen.dart';
import 'package:mobin/settings/bar_tab.dart';
import 'package:mobin/ui/bar_order.dart';
import 'package:mobin/ui/top_bar.dart';

import 'support.dart';

void main() {
  setUpAll(loadFonts);
  Finder key(String k) => find.byKey(ValueKey(k));
  ReaderScreenState reader(WidgetTester tester) => tester.state<ReaderScreenState>(find.byType(ReaderScreen));
  const all = ['full-open', 'bar-idx', 'me-open', 'hifz-open', 'ts-go', 'find-open', 'marks-go', 'theme-go', 'set-open'];

  /// The tools in the bar, from the right.
  List<String> bar(WidgetTester tester, {double height = 60}) {
    final at = {
      for (final id in all)
        if (key(id).evaluate().isNotEmpty && tester.getRect(key(id).first).bottom < height) id: tester.getRect(key(id).first).left,
    };
    return at.keys.toList()..sort((a, b) => at[b]!.compareTo(at[a]!));
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 60)); // (the small screen never stops moving)
    }
  }

  Future<void> open(WidgetTester tester, {Size size = const Size(390, 844), Map<String, Object> more = const {}, Brightness brightness = Brightness.light}) async {
    await pumpApp(tester, page: 3, size: size, more: {'iqra-wmark': '', ...more}, brightness: brightness);
    await tester.pumpAndSettle();
    await tester.tap(key('set-open'));
    await settle(tester);
    await tester.tap(find.text('المظهر والتلوين'));
    await settle(tester);
    await tester.tap(find.text('اختيار الأزرار'));
    await settle(tester);
    expect(find.byType(BarTab), findsOneWidget);
  }

  Future<void> press(WidgetTester tester, String k) async {
    await tester.ensureVisible(key(k));
    await tester.pump();
    await tester.tap(key(k));
    await settle(tester);
  }

  testWidgets('a phone: the switches, the arrows, the search in the bar, and what the full bar says', (tester) async {
    await open(tester);
    expect(tester.takeException(), isNull);
    await press(tester, 'bar-sw-find-open');
    expect(find.text(BarTab.fullWords), findsOneWidget);
    expect(bar(tester), ['bar-idx', 'me-open', 'hifz-open', 'ts-go', 'marks-go', 'theme-go', 'set-open']);
    await press(tester, 'bar-sw-hifz-open');
    await press(tester, 'bar-sw-theme-go');
    await press(tester, 'bar-sw-find-open');
    expect(bar(tester), ['bar-idx', 'me-open', 'ts-go', 'marks-go', 'find-open', 'set-open']);
    expect(key('find-open'), findsOneWidget, reason: 'the floating one is gone');
    await press(tester, 'bar-up-find-open');
    expect(bar(tester), ['bar-idx', 'me-open', 'ts-go', 'find-open', 'marks-go', 'set-open']);
    expect(key('bar-sw-set-open'), findsNothing);
    // «افتح» opens what is outside the bar, and the settings close
    await press(tester, 'bar-go-hifz-open');
    expect(reader(tester).settingsOpen, isFalse);
    reader(tester).close();
    await tester.pumpAndSettle(); // (and nothing moves in the settings while they are put away)
    await tester.tap(key('find-open'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('it is a page of «المظهر والتلوين»: no tab, a way back, and the settings never begin at it', (tester) async {
    await open(tester);
    expect(find.text('إعدادات الشريط العلوي'), findsOneWidget, reason: 'its title, and no tab');
    await press(tester, 'bar-out');
    expect(find.byType(BarTab), findsNothing);
    final rows = [for (final id in ['theme', 'bar', 'wmark', 'ayat', 'nhl']) tester.getRect(find.byKey(ValueKey('opt-$id'))).top];
    expect(rows, [...rows]..sort());
    await tester.tap(find.text('اختيار الأزرار'));
    await settle(tester);
    await tester.tap(key('set-close'));
    await settle(tester);
    await tester.tap(key('set-open'));
    await settle(tester);
    expect(find.byType(BarTab), findsNothing);
    expect(key('opt-bar'), findsOneWidget);
  });

  testWidgets('dragged by its handle, a tool takes the place it is let go at; the list does not scroll meanwhile', (tester) async {
    await open(tester);
    await tester.ensureVisible(key('bar-on'));
    await tester.pump();
    final from = tester.getCenter(key('bar-grip-ts-go')), to = tester.getCenter(key('bar-grip-bar-idx')), g = await tester.startGesture(from);
    await tester.pump(const Duration(milliseconds: 20));
    for (var i = 1; i <= 10; i++) {
      await g.moveTo(Offset.lerp(from, to, i / 10)!);
      await tester.pump(const Duration(milliseconds: 20));
      if (i == 6) await expectLater(find.byType(ReaderScreen), matchesGoldenFile('goldens/bar_settings_drag.png'));
    }
    await g.up();
    await settle(tester);
    expect(bar(tester), ['ts-go', 'bar-idx', 'me-open', 'hifz-open', 'marks-go', 'theme-go', 'set-open']);
    await press(tester, 'bar-reset');
    expect(bar(tester).first, 'bar-idx');
  });

  testWidgets('as it opens on a phone, and at its foot', (tester) async {
    await open(tester);
    await expectLater(find.byType(ReaderScreen), matchesGoldenFile('goldens/bar_settings.png'));
    await press(tester, 'bar-sw-hifz-open');
    await press(tester, 'bar-sw-theme-go');
    await tester.ensureVisible(key('bar-reset'));
    await settle(tester);
    await expectLater(find.byType(ReaderScreen), matchesGoldenFile('goldens/bar_settings_foot.png'));
  });

  for (final (name, size) in const [('narrow', Size(320, 640)), ('small', Size(360, 740)), ('sideways', Size(844, 390)), ('tablet_up', Size(600, 960)), ('tablet', Size(1180, 820))]) {
    testWidgets('$name: nothing overflows', (tester) async {
      await open(tester, size: size, brightness: name == 'tablet' ? Brightness.dark : Brightness.light);
      expect(tester.takeException(), isNull);
      await expectLater(find.byType(ReaderScreen), matchesGoldenFile('goldens/bar_settings_$name.png'));
      await press(tester, 'bar-sw-me-open');
      await tester.ensureVisible(key('bar-reset'));
      await settle(tester);
      expect(tester.takeException(), isNull);
    });
  }

  // (the bar comes over the page in full screen only for one who hears the screen, for whom a swipe down is not the app's)
  testWidgets('with a screen reader the way out of full screen stands in the bar whatever is taken off it', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(accessibleNavigation: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    String kept(List<String> on, List<String> off) => jsonEncode({'on': on, 'off': off});
    await pumpApp(
      tester,
      page: 3,
      more: {
        'iqra-wmark': '',
        'iqra-bar-phone': kept(['find-open', 'me-open', 'hifz-open', 'ts-go', 'marks-go', 'theme-go', 'set-open'], ['bar-idx']),
      },
    );
    await tester.pumpAndSettle();
    reader(tester)
      ..setFull(true)
      ..setDock(true, keep: true);
    await tester.pumpAndSettle();
    final shown = bar(tester);
    Rect at(String id) => tester.getRect(find.descendant(of: find.byType(TopBar), matching: key(id))); // (the search floats too)
    expect(shown.first, 'full-open');
    expect(shown.length, 8);
    for (var i = 1; i < shown.length; i++) {
      expect(at(shown[i]).right, lessThanOrEqualTo(at(shown[i - 1]).left));
    }
    await tester.tap(key('full-open'));
    await tester.pumpAndSettle();
    expect(bar(tester), ['find-open', 'me-open', 'hifz-open', 'ts-go', 'marks-go', 'theme-go', 'set-open']);
  });

  testWidgets('what is kept is mended when it is read', (tester) async {
    await pumpApp(
      tester,
      page: 3,
      more: {
        'iqra-wmark': '',
        'iqra-bar-phone': jsonEncode({
          'on': ['ts-go', 'junk', 'ts-go', 'find-open'],
          'off': ['set-open', 7, 'bar-idx', 'me-open', 'hifz-open', 'lis-go', 'marks-go', 'theme-go'],
        }),
      },
    );
    await tester.pumpAndSettle();
    expect(bar(tester), ['ts-go', 'find-open', 'set-open']);
    final o = BarOrder.read(reader(tester).widget.store, phone: true);
    expect(o.off, containsAll(['bar-idx', 'me-open', 'hifz-open', 'marks-go', 'theme-go']));
    // a phone too narrow for eight: one floats
    final eight = BarOrder(true, const ['find-open', 'me-open', 'hifz-open', 'ts-go', 'lis-go', 'bar-idx', 'theme-go', 'set-open'], const ['marks-go']);
    expect(eight.placed(tight: true).$2, ['theme-go']);
    expect(BarOrder.standard(phone: true).placed(tight: true).$2, ['marks-go', 'find-open']);
  });
}
