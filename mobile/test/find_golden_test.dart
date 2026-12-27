// «بحث وتنقّل» drawn and kept as pictures (compared with the web app's own screens of the same size when they were
// made: mobin.app, 18 Dec 2026).
import 'dart:ui' show Brightness;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show TextField, ValueKey;
import 'package:mobin/app.dart';
import 'package:mobin/find/find_panel.dart';
import 'package:mobin/mushaf/reader_screen.dart';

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

  Future<void> open(WidgetTester tester) async {
    debugDisableShadows = false; // (the panel's shadow is drawn as the phone draws it; shot() puts the tests' way back)
    reader(tester).setFind(true);
    await tester.pumpAndSettle();
  }

  /// Written in the box as the web screens were made: without the box being written in.
  Future<void> ask(WidgetTester tester, String text) async {
    tester.widget<TextField>(find.byKey(const ValueKey('find-box'))).controller!.text = text;
    await tester.state<FindPanelState>(find.byType(FindPanel)).search();
    await tester.pumpAndSettle();
  }

  testWidgets('find-empty-003', (tester) async {
    await pumpApp(tester, page: 3);
    await open(tester);
    await shot(tester, 'find-empty-003');
  });

  testWidgets('find-recent-003', (tester) async {
    await pumpApp(tester, page: 3, more: {'iqra-recentq': '["ختم الله","سيقول السفهاء","البقره"]'});
    await open(tester);
    await shot(tester, 'find-recent-003');
  });

  testWidgets('find-ayah-003', (tester) async {
    await pumpApp(tester, page: 3);
    await open(tester);
    await ask(tester, 'ختم الله');
    await shot(tester, 'find-ayah-003');
  });

  testWidgets('find-place-003', (tester) async {
    await pumpApp(tester, page: 3);
    await open(tester);
    await ask(tester, 'البقره');
    await shot(tester, 'find-place-003');
  });

  testWidgets('find-near-003', (tester) async {
    await pumpApp(tester, page: 3);
    await open(tester);
    await ask(tester, 'الرحمان الرحيم');
    await shot(tester, 'find-near-003');
  });

  testWidgets('find-number-003', (tester) async {
    await pumpApp(tester, page: 3);
    await open(tester);
    await ask(tester, '30');
    await shot(tester, 'find-number-003');
  });

  testWidgets('find-none-003', (tester) async {
    await pumpApp(tester, page: 3);
    await open(tester);
    await ask(tester, 'ضضضضض');
    await shot(tester, 'find-none-003');
  });

  testWidgets('find-empty-176-dark', (tester) async {
    await pumpApp(tester, page: 176, brightness: Brightness.dark);
    await open(tester);
    await shot(tester, 'find-empty-176-dark');
  });

  testWidgets('find-writing-003', (tester) async {
    await pumpApp(tester, page: 3);
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('find-box')));
    await tester.enterText(find.byKey(const ValueKey('find-box')), 'ختم الله');
    await tester.pump(const Duration(milliseconds: 200));
    await shot(tester, 'find-writing-003');
  });

  testWidgets('found-003', (tester) async {
    await pumpApp(tester, page: 1);
    await open(tester);
    await ask(tester, 'ختم الله');
    await tester.tap(find.byType(MarkedAyah));
    await shot(tester, 'found-003');
  });
}
