// The surah's name at the head of a page, as the mushaf draws it (the web app's headName; Ahmad, 22 Dec 2026: «اجلب أسماء
// السور من quran.ws بدلا من المكتوبة فوق الصفحات»). The drawings are those scripts/surah_names.py cuts from the quran.ws
// pages; three are kept with the tests (test/fixtures/surah-names).
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/app.dart';
import 'package:mobin/mushaf/reader_screen.dart';
import 'package:mobin/mushaf/page_shell.dart';
import 'package:mobin/mushaf/page_source.dart';
import 'package:mobin/mushaf/svg_pages.dart';

import 'support.dart';

String _name(int surah) => File('test/fixtures/surah-names/${surah.toString().padLeft(3, '0')}.svg').readAsStringSync();

/// The tests' pages with the drawn names kept with the tests; no drawing for a surah in [none].
PageSource _pages({Set<int> none = const {}}) => PageSource(
  (n) async => ByteData.sublistView(File('test/fixtures/${n.toString().padLeft(3, '0')}.mbn').readAsBytesSync()),
  (s) async => none.contains(s) ? throw const FileSystemException('none') : _name(s),
);

void main() {
  setUpAll(loadFonts);

  test('a drawn name is one outline in its frame, turned the right way up', () {
    for (final s in [1, 2, 112]) {
      final o = oneOutline(_name(s));
      expect(o.height, 23.654, reason: 'every name stands in a frame of one height');
      expect(o.evenOdd, isTrue);
      expect(o.steps.first.$1, 'M');
      var x0 = double.infinity, y0 = double.infinity, x1 = -double.infinity, y1 = -double.infinity;
      for (final (_, v) in o.steps) {
        for (var i = 0; i < v.length; i += 2) {
          x0 = x0 < v[i] ? x0 : v[i];
          x1 = x1 > v[i] ? x1 : v[i];
          y0 = y0 < v[i + 1] ? y0 : v[i + 1];
          y1 = y1 > v[i + 1] ? y1 : v[i + 1];
        }
      }
      // (the places of the outline's ends and of its curves' handles: none far outside the frame)
      expect(x0, greaterThan(-1), reason: 'surah $s');
      expect(x1, lessThan(o.width + 1), reason: 'surah $s');
      expect(y0, greaterThan(-1), reason: 'surah $s');
      expect(y1, lessThan(o.height + 1), reason: 'surah $s');
    }
    expect(() => oneOutline('<html>not found</html>'), throwsFormatException);
  });

  testWidgets('the head carries the drawn name, as high as the page\'s width asks, and says the written one', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpApp(tester, page: 2, source: _pages());
    await tester.pumpAndSettle();
    final drawn = find.byKey(const ValueKey('head-name-drawn'));
    expect(drawn, findsOneWidget);
    expect(find.text('سورة البقرة'), findsNothing, reason: 'the written name gives its place to the drawing');
    expect(find.bySemanticsLabel('سورة البقرة'), findsWidgets);
    final box = tester.getSize(find.descendant(of: drawn, matching: find.byType(CustomPaint)));
    final head = tester.getRect(find.byKey(const ValueKey('page-head'))), at = tester.getRect(drawn);
    expect(head.height, 34, reason: 'the head keeps its height');
    expect(box.height, inInclusiveRange(30, 34), reason: '15% smaller than the name drawn inside the page (the web app\'s nameFit)');
    expect(box.width, closeTo(box.height * oneOutline(_name(2)).width / 23.654, .01));
    expect(at.top, greaterThanOrEqualTo(head.top));
    expect(at.bottom, lessThanOrEqualTo(head.bottom));
    handle.dispose();
  });

  // (Ahmad, 31 Dec 2026: «ممكن تخلي اسم السورة ورقم الجزء أصغر 15 من خط الصفحة ؟»)
  test('the drawn name is 15% smaller than the name drawn inside the page, and the head holds it', () {
    expect(nameHigh(376, fit: true), 30); // a phone of 390: 376 × 26.81 / 333
    expect(fitHead(376), 34);
    expect(fitHead(786), 63, reason: 'a tablet held upright: the head grows to hold the name');
    expect(nameHigh(434, fit: false), 34); // two pages on a laptop
    expect(nameHigh(200, fit: false), 18);
    // laid out: the page's own measure, within the head
    expect(nameFit(const Rect.fromLTWH(0, 0, 333, 480), const Size(376, 700), 34), 30);
    expect(nameFit(const Rect.fromLTWH(0, 0, 333, 560), const Size(586, 880), 56), 42, reason: 'a tablet held upright: the page is held to the screen\'s height');
  });

  // Ahmad, 24 Dec 2026, a tablet held upright: «اسم الجزء ورقمه صغير غير متناسب مع حجم خط الصفحة ولا اسم السورة».
  test('«الجزء» is half as high as the drawn name beside it, and never smaller than it was', () {
    expect(headWrit(36, 18), 18, reason: 'a phone: as it was');
    expect(headWrit(30, 18), 18);
    expect(headWrit(74, 18), 37, reason: 'a tablet held upright');
    expect(headWrit(55, 17), 28, reason: 'one boxed page of 620');
    expect(headWrit(31, 17), 17, reason: 'two pages side by side');
  });

  testWidgets('on a tablet held upright «الجزء» and the bookmark grow with the drawn name; on a phone they are as they were', (tester) async {
    double writ() => tester.widget<HeadName>(find.byKey(const ValueKey('head-juz'))).style.fontSize!;
    await pumpApp(tester, page: 3, size: const Size(800, 1280), source: _pages());
    await tester.pumpAndSettle();
    final name = tester.getSize(find.byKey(const ValueKey('head-name-drawn'))).height;
    expect(name, greaterThan(50));
    expect(writ(), headWrit(name, 18));
    expect(tester.getSize(find.byKey(const ValueKey('pmark'))).height, closeTo(28 * writ() / 18, .01));
    final head = tester.getRect(find.byKey(const ValueKey('page-head')));
    expect(tester.getRect(find.byKey(const ValueKey('head-juz'))).bottom, lessThanOrEqualTo(head.bottom));
    expect(tester.getRect(find.byKey(const ValueKey('pmark'))).bottom, lessThanOrEqualTo(head.bottom));
    expect(tester.takeException(), isNull);
  });

  testWidgets('on a phone «الجزء» is 18 beside the drawn name, as it was', (tester) async {
    await pumpApp(tester, page: 3, source: _pages());
    await tester.pumpAndSettle();
    expect(tester.widget<HeadName>(find.byKey(const ValueKey('head-juz'))).style.fontSize, 18);
    expect(tester.getSize(find.byKey(const ValueKey('pmark'))), const Size(28, 28));
  });

  testWidgets('with no drawing for a surah the written name stands, seen', (tester) async {
    await pumpApp(tester, page: 2, source: _pages(none: {2}));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('head-name-drawn')), findsNothing);
    final name = tester.widget<Text>(find.text('سورة البقرة'));
    expect(name.style!.color!.a, 1, reason: 'not left unseen once the drawing is known not to come');
  });

  testWidgets('a tap on the drawn name opens the surah\'s window as the written one did', (tester) async {
    await pumpApp(tester, page: 2, source: _pages());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('head-name-drawn')));
    await tester.pumpAndSettle();
    expect(tester.state<ReaderScreenState>(find.byType(ReaderScreen)).lit.head, isTrue);
  });

  // (held against the web app's own head at the same sizes: /tmp/shots/hn.js of the session that built it)
  for (final (name, page, size, brightness) in <(String, int, Size, Brightness)>[
    ('head-name-002', 2, const Size(390, 844), Brightness.light),
    ('head-name-604-dark', 604, const Size(390, 844), Brightness.dark),
    ('head-name-wide-002', 2, const Size(850, 396), Brightness.light),
  ]) {
    testWidgets(name, (tester) async {
      debugDisableShadows = false;
      await pumpApp(tester, page: page, size: size, brightness: brightness, source: _pages());
      await tester.pumpAndSettle();
      await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/$name.png'));
      debugDisableShadows = true;
    });
  }
}
