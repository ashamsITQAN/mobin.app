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
    expect(head.height, 36, reason: 'the head grows to hold the name (the web app\'s --head-h)');
    expect(box.height, inInclusiveRange(34, 36), reason: 'as large as the name drawn inside the page (the web app\'s nameFit)');
    expect(box.width, closeTo(box.height * oneOutline(_name(2)).width / 23.654, .01));
    expect(at.top, greaterThanOrEqualTo(head.top));
    expect(at.bottom, lessThanOrEqualTo(head.bottom));
    handle.dispose();
  });

  test('the drawn name is as large as the name drawn inside the page, and the head holds it', () {
    expect(nameHigh(376, fit: true), 36); // a phone of 390: 376 × 31.54 / 333
    expect(fitHead(376), 36);
    expect(fitHead(346), 34, reason: 'a phone of 360: the name is 33, the head keeps its 34');
    expect(nameHigh(434, fit: false), 40); // two pages on a laptop
    expect(nameHigh(200, fit: false), 18);
    // laid out: the page's own measure, within the head
    expect(nameFit(const Rect.fromLTWH(0, 0, 333, 480), const Size(376, 700), 36), 36);
    expect(nameFit(const Rect.fromLTWH(0, 0, 333, 560), const Size(586, 880), 56), 50, reason: 'a tablet held upright: the page is held to the screen\'s height');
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
