import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/mushaf/reader_screen.dart';
import 'package:mobin/sheet/place_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

void main() {
  ReaderScreenState reader(WidgetTester tester) => tester.state<ReaderScreenState>(find.byType(ReaderScreen));
  Future<void> open(WidgetTester tester, {int page = 3, String? touch}) async {
    await loadFonts();
    await pumpApp(tester, page: page, more: {'iqra-touch': ?touch});
    await tester.pump(const Duration(seconds: 10)); // the floating tools have stepped aside
    await tester.pumpAndSettle();
  }

  /// A finger put down on a word, an ayah's number or a banner, and kept there.
  Future<TestGesture> press(WidgetTester tester, Object what) async {
    final at = reader(tester).whereIs(what);
    expect(at, isNotNull, reason: '$what is on the page');
    return tester.startGesture(at!);
  }

  testWidgets('a finger that stays on a word shades its whole ayah after 0.3 s, and after 0.45 s the ayah\'s window opens', (tester) async {
    await open(tester);
    final r = reader(tester), g = await press(tester, '2:7:2');
    await tester.pump(const Duration(milliseconds: 290));
    expect(r.lit.ayahs, isEmpty); // not yet: a swipe begun slowly shades nothing
    await tester.pump(const Duration(milliseconds: 20));
    expect(r.lit.ayahs, {'2:7'});
    expect(r.place, isNull);
    await tester.pump(const Duration(milliseconds: 150));
    expect(r.place?.ayah, '2:7');
    expect(r.level, Level.ayah);
    expect(r.lit.ayahs, {'2:7'}); // the ayah open in the window stays shaded
    expect(find.text('سورة البقرة · الآية ٧'), findsOneWidget);
    expect(find.text('الصفحة ٣'), findsOneWidget);
    await g.up(); // the lifting is nothing more: no tap, no turn
    await tester.pumpAndSettle();
    expect(r.place, isNotNull);
    expect(r.dockOn, isFalse);
    expect(r.page, 3);
    // out by the ×
    await tester.tap(find.bySemanticsLabel('إغلاق'));
    await tester.pumpAndSettle();
    expect(r.place, isNull);
    expect(r.lit.ayahs, isEmpty);
  });

  testWidgets('the window closes by a touch outside it and by the device\'s back', (tester) async {
    await open(tester);
    final r = reader(tester);
    for (final leave in [() => tester.tapAt(const Offset(195, 30)), () async => tester.binding.handlePopRoute()]) {
      final g = await press(tester, '2:7');
      await tester.pump(const Duration(milliseconds: 460));
      await g.up();
      await tester.pumpAndSettle();
      expect(r.place?.ayah, '2:7'); // an ayah's number opens its ayah
      await leave();
      await tester.pumpAndSettle();
      expect(r.place, isNull);
    }
  });

  testWidgets('a finger that slides is turning the page: nothing is shaded and nothing opens; a quick tap on the writing opens nothing', (tester) async {
    await open(tester);
    final r = reader(tester), at = r.whereIs('2:7:2')!;
    final g = await tester.startGesture(at);
    await tester.pump(const Duration(milliseconds: 100));
    await g.moveBy(const Offset(12, 0));
    await tester.pump(const Duration(milliseconds: 500));
    expect(r.lit.ayahs, isEmpty);
    expect(r.place, isNull);
    await g.up();
    await tester.pumpAndSettle();
    await tester.tapAt(at);
    await tester.pumpAndSettle();
    expect(r.place, isNull);
    expect(r.dockOn, isTrue); // (the tap brought the floating tools, as anywhere on the page)
  });

  testWidgets('touching by word: the press shades and opens the one word; the levels lead to its ayah, its surah and its page', (tester) async {
    await open(tester, touch: 'word');
    final r = reader(tester), g = await press(tester, '2:8:3');
    await tester.pump(const Duration(milliseconds: 310));
    expect(r.lit.pressedWord, '2:8:3');
    expect(r.lit.ayahs, isEmpty);
    await tester.pump(const Duration(milliseconds: 150));
    await g.up();
    await tester.pumpAndSettle();
    expect(r.level, Level.word);
    expect(r.place?.word, '2:8:3');
    expect(r.place?.text, isNotEmpty);
    expect(r.lit.word, '2:8:3');
    expect(find.text('سورة البقرة · الآية ٨ · الكلمة ٣'), findsOneWidget);
    for (final name in ['الكلمة', 'الآية', 'السورة', 'الصفحة']) {
      expect(find.bySemanticsLabel(name), findsOneWidget);
    }
    await tester.tap(find.bySemanticsLabel('الآية'));
    await tester.pumpAndSettle();
    expect(r.lit.word, isNull);
    expect(r.lit.ayahs, {'2:8'});
    await tester.tap(find.bySemanticsLabel('السورة'));
    await tester.pumpAndSettle();
    expect(r.lit.head, isTrue);
    expect(find.text('٢٨٦ آية'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('الصفحة'));
    await tester.pumpAndSettle();
    expect(r.lit.foot, isTrue);
    expect(find.text('الحزب ١ · الجزء ١'), findsOneWidget);
  });

  testWidgets('the surah\'s banner, its name at the head of the page and the page\'s number open their windows', (tester) async {
    await open(tester, page: 2);
    final r = reader(tester), g = await press(tester, 2);
    await tester.pump(const Duration(milliseconds: 310));
    expect(r.lit.pressedSurah, 2);
    await tester.pump(const Duration(milliseconds: 150));
    await g.up();
    await tester.pumpAndSettle();
    expect(r.level, Level.surah);
    expect(r.lit.surah, 2);
    r.close();
    await tester.pumpAndSettle();
    // these two are buttons: a plain tap
    await tester.tap(find.text('سورة البقرة'));
    await tester.pumpAndSettle();
    expect(r.level, Level.surah);
    expect(r.place?.surah, 2);
    expect(r.dockOn, isFalse);
    r.close();
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('الصفحة 2'));
    await tester.pumpAndSettle();
    expect(r.level, Level.page);
    expect(r.place?.page, 2);
    expect(find.text('الصفحة ٢'), findsWidgets);
  });

  testWidgets('«التالية» and «السابقة» go from ayah to ayah, across pages and surahs', (tester) async {
    await open(tester, page: 2);
    final r = reader(tester), g = await press(tester, '2:5');
    await tester.pump(const Duration(milliseconds: 460));
    await g.up();
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('الآية التالية'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(r.place?.ayah, '2:6');
    expect(r.page, 3); // the page came with it
    expect(r.lit.ayahs, {'2:6'});
    await tester.tap(find.bySemanticsLabel('الآية السابقة'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(r.place?.ayah, '2:5');
    expect(r.page, 2);
    for (var i = 0; i < 5; i++) {
      await tester.tap(find.bySemanticsLabel('الآية السابقة'));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pumpAndSettle();
    }
    expect(r.place?.ayah, '1:7'); // back over the head of al-Baqarah into al-Fatiha
    expect(r.page, 1);
    expect(find.text('سورة الفاتحة · الآية ٧'), findsOneWidget);
  });

  testWidgets('touching by word, «التالية» goes from word to word and over the end of the ayah', (tester) async {
    await open(tester, page: 3, touch: 'word');
    final r = reader(tester), g = await press(tester, '2:6:10');
    await tester.pump(const Duration(milliseconds: 460));
    await g.up();
    await tester.pumpAndSettle();
    Future<void> go(String label) async {
      await tester.tap(find.bySemanticsLabel(label));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pumpAndSettle();
    }

    await go('الكلمة التالية');
    expect(r.place?.word, '2:6:11');
    await go('الكلمة التالية');
    expect(r.place?.word, '2:7:1');
    await go('الكلمة السابقة');
    expect(r.place?.word, '2:6:11');
    expect(r.lit.word, '2:6:11');
  });

  testWidgets('the ayah gone to from the index is shaded, until a tap off the writing or a turn of the page', (tester) async {
    await open(tester, page: 2);
    final r = reader(tester);
    r.jumpTo(3, '2:7');
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(r.page, 3);
    expect(r.lit.ayahs, {'2:7'});
    await tester.tapAt(r.whereIs('2:9:2')!); // a tap on the writing leaves it
    await tester.pumpAndSettle();
    expect(r.lit.ayahs, {'2:7'});
    await tester.tapAt(const Offset(195, 835)); // off the writing: it goes
    await tester.pumpAndSettle();
    expect(r.lit.ayahs, isEmpty);
  });

  testWidgets('the press is felt: the phone gives a light tick as the window opens', (tester) async {
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      calls.add(c);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await open(tester);
    final g = await press(tester, '2:7:2');
    await tester.pump(const Duration(milliseconds: 460));
    await g.up();
    await tester.pumpAndSettle();
    expect(calls.where((c) => c.method == 'HapticFeedback.vibrate'), hasLength(1));
    SharedPreferences.setMockInitialValues({});
  });
}
