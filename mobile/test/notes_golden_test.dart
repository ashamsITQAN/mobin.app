// «تعليقاتي وتدبراتي» drawn and kept as pictures: the card in the place window, and the page shaded where the reader
// has notes (compared with the web app's own window and page of the same size when they were made: mobin.app, 18 Dec
// 2026).
import 'dart:ui' show Brightness;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show FocusManager, GestureDetector, Scrollable, ScrollableState, ValueKey;
import 'package:mobin/app.dart';
import 'package:mobin/mushaf/reader_screen.dart';
import 'package:mobin/sheet/place_sheet.dart';

import 'notes_data.dart';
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
    debugDisableShadows = false;
    reader(tester).open(place, level);
    await tester.pumpAndSettle();
    // (the last name of the row can stand outside it: chosen as a touch chooses it, the row then brings it in)
    tester.widget<GestureDetector>(find.byKey(ValueKey('tab-my-notes-${level.name}'))).onTap!();
    await tester.pumpAndSettle();
  }

  Future<void> toEnd(WidgetTester tester) async {
    final s = tester.state<ScrollableState>(find.descendant(of: find.byKey(const ValueKey('sheet-body')), matching: find.byType(Scrollable)).first);
    s.position.jumpTo(s.position.maxScrollExtent);
    await tester.pumpAndSettle();
  }

  const ayah = Place(page: 3, surah: 2, ayah: '2:7');
  const word = Place(page: 3, surah: 2, ayah: '2:8', word: '2:8:3', text: 'يَقُولُ');

  for (final (name, place, level, brightness, full, end) in const [
    ('note-empty-003', ayah, Level.ayah, Brightness.light, false, false),
    ('note-empty-end-003', ayah, Level.ayah, Brightness.light, false, true),
    ('note-full-003', ayah, Level.ayah, Brightness.light, true, false),
    ('note-full-dark-003', ayah, Level.ayah, Brightness.dark, true, false),
    ('note-full-end-003', ayah, Level.ayah, Brightness.light, true, true),
    ('note-word-003', word, Level.word, Brightness.light, true, false),
    ('note-surah-003', ayah, Level.surah, Brightness.light, false, false),
    ('note-page-003', ayah, Level.page, Brightness.light, true, false),
  ]) {
    testWidgets(name, (tester) async {
      await pumpApp(tester, page: 3, brightness: brightness, more: full ? withNotes() : const {'iqra-wmark': ''});
      await open(tester, place, level);
      if (end) await toEnd(tester);
      await shot(tester, name);
    });
  }

  // «اسمك في تعليقاتك», asked over the window the first time a note is about to be written.
  for (final (name, brightness) in const [('note-name-003', Brightness.light), ('note-name-dark-003', Brightness.dark)]) {
    testWidgets(name, (tester) async {
      await pumpApp(tester, page: 3, brightness: brightness, more: const {'iqra-wmark': ''});
      await open(tester, ayah, Level.ayah);
      await tester.tap(find.byKey(const ValueKey('note-text')));
      await tester.pumpAndSettle();
      FocusManager.instance.primaryFocus?.unfocus(); // (pictured without the mark of where one writes, which blinks)
      await shot(tester, name);
    });
  }

  for (final (name, page, brightness, more) in const [
    ('page-003-notes', 3, Brightness.light, <String, Object>{}),
    ('page-003-notes-dark', 3, Brightness.dark, <String, Object>{}),
    ('page-002-notes', 2, Brightness.light, <String, Object>{}),
    ('page-003-notes-topics', 3, Brightness.light, <String, Object>{'iqra-topics': '1'}),
    ('page-003-notes-off', 3, Brightness.light, <String, Object>{'iqra-nhl': '0'}),
  ]) {
    testWidgets(name, (tester) async {
      await pumpApp(tester, page: page, brightness: brightness, more: withNotes(more));
      await shot(tester, name);
    });
  }
}
