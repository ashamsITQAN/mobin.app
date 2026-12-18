// The place window with its content, drawn and kept as pictures (compared with the web app's own window of the same
// size when they were made: mobin.app, 18 Dec 2026).
import 'dart:ui' show Brightness;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show ValueKey;
import 'package:mobin/app.dart';
import 'package:mobin/mushaf/reader_screen.dart';
import 'package:mobin/sheet/place_sheet.dart';

import 'support.dart';

void main() {
  setUpAll(loadFonts);
  ReaderScreenState reader(WidgetTester tester) => tester.state<ReaderScreenState>(find.byType(ReaderScreen));
  Future<void> shot(WidgetTester tester, String name) async {
    debugDisableShadows = false;
    await tester.pumpAndSettle();
    await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/$name.png'));
    debugDisableShadows = true;
  }

  Future<void> open(WidgetTester tester, Place place, Level level) async {
    debugDisableShadows = false; // (the window's shadow is drawn as the phone draws it; shot() puts the tests' way back)
    reader(tester).open(place, level);
    await tester.pumpAndSettle();
  }

  Future<void> press(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(ValueKey(key)));
    await tester.pumpAndSettle();
  }

  const ayah = Place(page: 3, surah: 2, ayah: '2:7');

  // (the ayah's window as it first opens is kept with the touch's pictures: sheet-ayah-003, sheet-word-003)

  testWidgets('sheet-gharib-003', (tester) async {
    await pumpApp(tester, page: 3);
    await open(tester, ayah, Level.ayah);
    await press(tester, 'tab-lugha');
    await shot(tester, 'sheet-gharib-003');
  });

  testWidgets('sheet-ibn-003', (tester) async {
    await pumpApp(tester, page: 3);
    await open(tester, ayah, Level.ayah);
    await press(tester, 'sub-tafsir-ibn-katheer');
    await shot(tester, 'sheet-ibn-003');
  });

  testWidgets('sheet-surah-003', (tester) async {
    await pumpApp(tester, page: 3);
    await open(tester, ayah, Level.surah);
    await shot(tester, 'sheet-surah-003');
  });

  testWidgets('sheet-page-003', (tester) async {
    await pumpApp(tester, page: 3);
    await open(tester, ayah, Level.page);
    await shot(tester, 'sheet-page-003');
  });

  // The phrases of the ayah that recur elsewhere, with the ayat that hold them (held against the web app's window,
  // light and dark, at the top of the list and 2400 points down it: the same bands of the picture throughout; the
  // web's own stop signs differ, see mut_card.dart).
  testWidgets('sheet-mut-003', (tester) async {
    await pumpApp(tester, page: 3, ayat: wholeAyat());
    await open(tester, ayah, Level.ayah);
    await press(tester, 'tab-mutashabihat');
    await shot(tester, 'sheet-mut-003');
  });

  testWidgets('sheet-mut-003-dark', (tester) async {
    await pumpApp(tester, page: 3, brightness: Brightness.dark, ayat: wholeAyat());
    await open(tester, ayah, Level.ayah);
    await press(tester, 'tab-mutashabihat');
    await shot(tester, 'sheet-mut-003-dark');
  });

  testWidgets('sheet-ayah-003-dark', (tester) async {
    await pumpApp(tester, page: 3, brightness: Brightness.dark);
    await open(tester, ayah, Level.ayah);
    await shot(tester, 'sheet-ayah-003-dark');
  });
}
