// The settings drawn and kept as pictures (compared with the web app's own screens of the same size when they were
// made: mobin.app, 18 Dec 2026).
import 'dart:ui' show Brightness;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Scrollable, ScrollableState, ValueKey;
import 'package:mobin/app.dart';
import 'package:mobin/mushaf/reader_screen.dart';
import 'package:mobin/settings/settings_sheet.dart';

import 'support.dart';

void main() {
  setUpAll(loadFonts);
  ReaderScreenState reader(WidgetTester tester) => tester.state<ReaderScreenState>(find.byType(ReaderScreen));
  Future<void> shot(WidgetTester tester, String name) async {
    debugDisableShadows = false;
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100))); // the marks' samples are read off the frame
    await tester.pumpAndSettle();
    await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/$name.png'));
    debugDisableShadows = true;
  }

  Future<void> open(WidgetTester tester, [SettingsTab tab = SettingsTab.mushaf]) async {
    debugDisableShadows = false; // (the window's shadow is drawn as the phone draws it; shot() puts the tests' way back)
    reader(tester).setSettings(true);
    await tester.pumpAndSettle();
    if (tab != SettingsTab.mushaf) {
      await tester.ensureVisible(find.text(settingsTabNames[tab]!)); // (the row of sections scrolls)
      await tester.pump();
      await tester.tap(find.text(settingsTabNames[tab]!));
      await tester.pumpAndSettle();
    }
  }

  Future<void> press(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(ValueKey(key)));
    await tester.pumpAndSettle();
  }

  testWidgets('settings-mushaf-003', (tester) async {
    await pumpApp(tester, page: 3);
    await open(tester);
    await shot(tester, 'settings-mushaf-003');
  });

  testWidgets('settings-mushaf-open-003', (tester) async {
    await pumpApp(tester, page: 3);
    await open(tester);
    await press(tester, 'opt-view');
    await press(tester, 'i-mushaf');
    await shot(tester, 'settings-mushaf-open-003');
  });

  testWidgets('settings-mushaf-word-003', (tester) async {
    await pumpApp(tester, page: 3, more: {'iqra-touch': 'word'});
    await open(tester);
    await tester.drag(find.byKey(const ValueKey('opt-touch')), const Offset(0, -400));
    await shot(tester, 'settings-mushaf-word-003');
  });

  testWidgets('settings-look-003', (tester) async {
    await pumpApp(tester, page: 3);
    await open(tester, SettingsTab.look);
    await shot(tester, 'settings-look-003');
  });

  testWidgets('settings-look-open-003', (tester) async {
    await pumpApp(tester, page: 3);
    await open(tester, SettingsTab.look);
    await press(tester, 'opt-theme');
    await press(tester, 'wm-mut');
    await press(tester, 'i-nhl');
    await shot(tester, 'settings-look-open-003');
  });

  testWidgets('settings-recite-003', (tester) async {
    await pumpApp(tester, page: 3);
    await open(tester, SettingsTab.recite);
    await shot(tester, 'settings-recite-003');
  });

  // «شكل الكتاب» on a phone: the shade on the screen's own edge, toward the spine.
  testWidgets('spine-003', (tester) async {
    await pumpApp(tester, page: 3, more: {'iqra-book': '1'});
    await shot(tester, 'spine-003');
  });

  testWidgets('spine-002', (tester) async {
    await pumpApp(tester, page: 2, more: {'iqra-book': '1'});
    await shot(tester, 'spine-002');
  });

  testWidgets('settings-look-003-dark', (tester) async {
    await pumpApp(tester, page: 3, brightness: Brightness.dark);
    await open(tester, SettingsTab.look);
    await shot(tester, 'settings-look-003-dark');
  });

  // «أحكام التجويد الملوّنة», a topic open with a category's kinds, one of them not chosen (held against the web
  // app's card in seven states, by day and by night: the same bands of the picture).
  for (final (name, brightness) in [('settings-tajweed-003', Brightness.light), ('settings-tajweed-003-dark', Brightness.dark)]) {
    testWidgets(name, (tester) async {
      await pumpApp(tester, page: 3, brightness: brightness, more: const {'iqra-wmark': 'tj'});
      await open(tester, SettingsTab.look);
      final card = find.byKey(const ValueKey('opt-tjrules'));
      final body = tester.state<ScrollableState>(find.ancestor(of: card, matching: find.byType(Scrollable)).first).position;
      body.jumpTo(body.pixels + tester.getRect(card).top - tester.getRect(find.ancestor(of: card, matching: find.byType(Scrollable)).first).top - 8);
      await tester.pumpAndSettle();
      await press(tester, 'tj-open');
      await press(tester, 'tj-topic-madd');
      await press(tester, 'tj-more-madd-tabee');
      await press(tester, 'tj-h-madd-tabee-kalimi');
      await shot(tester, name);
    });
  }

  // «طريقة تلوين التجويد» with a printed mushaf's way chosen: the ways, the one chosen with a full circle, and that
  // mushaf's legend, each colour beside its name.
  for (final (name, brightness) in [('settings-tajweed-scheme-003', Brightness.light), ('settings-tajweed-scheme-003-dark', Brightness.dark)]) {
    testWidgets(name, (tester) async {
      await pumpApp(tester, page: 3, brightness: brightness, more: const {'iqra-wmark': 'tj', 'iqra-tjscheme': 'dar-al-maarifa'});
      await open(tester, SettingsTab.look);
      await press(tester, 'tjs-open');
      final card = find.byKey(const ValueKey('opt-tjscheme'));
      final body = tester.state<ScrollableState>(find.ancestor(of: card, matching: find.byType(Scrollable)).first).position;
      body.jumpTo(body.pixels + tester.getRect(card).top - tester.getRect(find.ancestor(of: card, matching: find.byType(Scrollable)).first).top - 8);
      await tester.pumpAndSettle();
      await shot(tester, name);
    });
  }
}
