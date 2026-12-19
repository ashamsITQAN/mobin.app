// Listening drawn and kept as pictures: the window «استماع», the player's bar with the page following the reciter,
// and the list of reciters (compared with the web app's own of the same size when they were made: mobin.app, 18 Dec
// 2026, with the same recitation's moments and a silent file).
import 'dart:ui' show Brightness;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Scrollable, ScrollableState, ValueKey;
import 'package:mobin/app.dart';
import 'package:mobin/mushaf/reader_screen.dart';
import 'package:mobin/sheet/place_sheet.dart';

import 'audio_support.dart';
import 'support.dart';

void main() {
  setUpAll(loadFonts);
  ReaderScreenState reader(WidgetTester tester) => tester.state<ReaderScreenState>(find.byType(ReaderScreen));
  late FakeClock clock;
  late FakeOut out;

  Future<void> shot(WidgetTester tester, String name) async {
    debugDisableShadows = false;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/$name.png'));
    debugDisableShadows = true;
  }

  Future<void> start(WidgetTester tester, {Brightness brightness = Brightness.light, Map<String, Object> more = const {}}) async {
    debugDisableShadows = false; // (the pictures show the windows' shadows as the phone does)
    clock = FakeClock();
    out = FakeOut(clock);
    await pumpApp(tester, page: 1, brightness: brightness, audio: out, clock: () => clock.ms, more: {'iqra-hifz': '{"reciter":"11"}', ...more});
  }

  // Time passes, 40 thousandths of a second at a look, as the session's own ticker has it.
  Future<void> run(WidgetTester tester, int ms) async {
    for (var t = 0; t < ms; t += 40) {
      clock.ms += 40;
      reader(tester).recital.tick();
      await tester.pump();
    }
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  const ayah = Place(page: 1, surah: 1, ayah: '1:2');

  for (final (name, brightness) in const [('listen-ayah-001', Brightness.light), ('listen-ayah-001-dark', Brightness.dark)]) {
    testWidgets(name, (tester) async {
      await start(tester, brightness: brightness);
      reader(tester).open(ayah, Level.ayah);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('sheet-listen')));
      await settle(tester);
      await shot(tester, name);
    });
  }

  for (final (name, brightness) in const [('play-ayah-001', Brightness.light), ('play-ayah-001-dark', Brightness.dark)]) {
    testWidgets(name, (tester) async {
      await start(tester, brightness: brightness);
      reader(tester).open(ayah, Level.ayah);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('sheet-listen')));
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('lis-ayah')));
      await settle(tester);
      // (the web's picture was taken with the file stopped at 11.9 seconds)
      await run(tester, 11900 - out.at);
      await settle(tester);
      reader(tester).setDock(false); // (the web's floating button had withdrawn by then)
      await shot(tester, name);
    });
  }

  for (final (name, brightness) in const [('hifz-001', Brightness.light), ('hifz-001-dark', Brightness.dark)]) {
    testWidgets(name, (tester) async {
      await start(tester, brightness: brightness, more: {'iqra-hifz': '{"reciter":"11","surah":1,"from":1,"to":7}'});
      reader(tester).openHifz();
      await settle(tester);
      await shot(tester, name);
    });
  }

  // The phone's «bold text» does not reach the app (as it does not reach the web page): with it every word grew wider
  // than its box (Ahmad's phone, 19 Dec 2026). The window is the same picture as without it.
  testWidgets('hifz-001-dark, the phone set to bold text', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(boldText: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await start(tester, brightness: Brightness.dark, more: {'iqra-hifz': '{"reciter":"11","surah":1,"from":1,"to":7}'});
    reader(tester).openHifz();
    await settle(tester);
    await shot(tester, 'hifz-001-dark');
  });

  testWidgets('hifz-001-end', (tester) async {
    await start(tester, more: {'iqra-hifz': '{"reciter":"11","surah":1,"from":1,"to":7}'});
    reader(tester).openHifz();
    await settle(tester);
    final s = tester.state<ScrollableState>(find.descendant(of: find.byKey(const ValueKey('hz-body')), matching: find.byType(Scrollable)).first);
    s.position.jumpTo(s.position.maxScrollExtent);
    await shot(tester, 'hifz-001-end');
  });

  testWidgets('hifz-guide-001', (tester) async {
    await start(tester);
    reader(tester).openHifz(first: true);
    await settle(tester);
    await shot(tester, 'hifz-guide-001');
  });

  testWidgets('reciters-001', (tester) async {
    await start(tester);
    reader(tester).open(ayah, Level.ayah);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('sheet-listen')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('lis-ayah')));
    await settle(tester);
    await run(tester, 11900 - out.at);
    await tester.tap(find.byKey(const ValueKey('pl-rec')));
    await settle(tester);
    await shot(tester, 'reciters-001');
  });
}
