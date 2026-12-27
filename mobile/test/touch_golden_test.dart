// What a touch shades and opens, drawn and kept as pictures (compared with the web app's own screens of the same size
// when they were made: mobin.app, 18 Dec 2026).
import 'dart:ui' show Brightness;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart' show ValueKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/app.dart';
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

  Future<void> longPress(WidgetTester tester, Object what) async {
    final g = await tester.startGesture(reader(tester).whereIs(what)!);
    await tester.pump(const Duration(milliseconds: 460));
    await g.up();
  }

  testWidgets('wpop-003', (tester) async {
    // a quick tap on «ٱللَّهُ» (2:7), touching by word: its meaning in the small window
    await pumpApp(tester, page: 3, more: const {'iqra-touch': 'word'});
    await tester.tapAt(reader(tester).whereIs('2:7:2')!);
    await tester.pumpAndSettle();
    final box = tester.getRect(find.byKey(const ValueKey('wpop')));
    debugPrint('wpop $box');
    for (final k in ['wpop-close', 'wpop-more', 'wpop-المعنى']) {
      debugPrint('$k ${tester.getRect(find.byKey(ValueKey(k)))}');
    }
    await shot(tester, 'wpop-003');
  });

  testWidgets('lit-ayah-003', (tester) async {
    await pumpApp(tester, page: 3);
    reader(tester).jumpTo(3, '2:7'); // an ayah over two lines, shaded as after a jump from the index
    await shot(tester, 'lit-ayah-003');
  });

  testWidgets('lit-ayah-001-dark', (tester) async {
    await pumpApp(tester, page: 1, brightness: Brightness.dark);
    reader(tester).jumpTo(1, '1:2');
    await shot(tester, 'lit-ayah-001-dark');
  });

  testWidgets('sheet-ayah-003', (tester) async {
    await pumpApp(tester, page: 3);
    await longPress(tester, '2:7:2');
    await shot(tester, 'sheet-ayah-003');
  });

  testWidgets('sheet-word-003', (tester) async {
    await pumpApp(tester, page: 3, more: {'iqra-touch': 'word'});
    await longPress(tester, '2:8:3');
    await shot(tester, 'sheet-word-003');
  });

  testWidgets('pressed-word-003', (tester) async {
    await pumpApp(tester, page: 3, more: {'iqra-touch': 'word'});
    final g = await tester.startGesture(reader(tester).whereIs('2:8:3')!);
    await tester.pump(const Duration(milliseconds: 320));
    debugDisableShadows = false;
    await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/pressed-word-003.png'));
    debugDisableShadows = true;
    await g.up(); // (let go before 0.4 s: a quick tap, which shows the word's small window)
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 10));
  });
}
