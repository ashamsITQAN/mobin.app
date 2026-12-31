// The squares outside the page, level with the line of a quarter's start, a prostration or a pause (سكتة): held to
// where the web app puts them (mobin.app, 19 Dec 2026, measured with Playwright at the same sizes).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';
import 'package:mobin/app.dart';
import 'package:mobin/mushaf/margin_tabs.dart';

import 'support.dart';

void main() {
  setUpAll(loadFonts);
  List<(String, Rect)> squares(WidgetTester tester) => [
    for (final e in find.byType(MarginSquare).evaluate()) ((e.widget as MarginSquare).tab.big + ((e.widget as MarginSquare).tab.small ?? ''), tester.getRect(find.byWidget(e.widget))),
  ];

  testWidgets('a phone: seen only while a finger holds the page aside, in the strip it opens', (tester) async {
    await pumpApp(tester, page: 293);
    expect(squares(tester), isEmpty);
    final g = await tester.startGesture(const Offset(200, 420));
    await g.moveBy(const Offset(-30, 0));
    await g.moveBy(const Offset(-90, 0));
    await tester.pump();
    final s = squares(tester);
    // web: the page 60..843, the squares' middles at 31.5646% and 74.2926% of it, 14 from the page's right edge (386)
    expect(s.map((x) => x.$1), ['سجدة', 'سكتة']);
    expect(s[0].$2.center.dy, moreOrLessEquals(60 + .315646 * 783, epsilon: 1.5));
    expect(s[1].$2.center.dy, moreOrLessEquals(60 + .742926 * 783, epsilon: 1.5));
    expect(s[0].$2.left, moreOrLessEquals(386 - 120 + 14, epsilon: .01));
    expect(s[0].$2.width, 50);
    await g.up();
    await tester.pump();
    expect(squares(tester), isEmpty);
    await tester.pumpAndSettle();
  });

  testWidgets('a left-hand page has them on its left', (tester) async {
    await pumpApp(tester, page: 186);
    final g = await tester.startGesture(const Offset(200, 420));
    await g.moveBy(const Offset(30, 0));
    await g.moveBy(const Offset(70, 0));
    await tester.pump();
    final s = squares(tester);
    expect(s, isNotEmpty);
    expect(s.first.$2.right, moreOrLessEquals(4 + 100 - 14, epsilon: .01));
    await g.up();
    await tester.pumpAndSettle();
  });

  // (Ahmad, 1 Jan 2027: «علامة الربع في وضعية تقليب الصفحة العادي ليس طي الورق… لا تظهر»)
  testWidgets('«شكل الكتاب» with the pages sliding: they stand on the table between two leaves', (tester) async {
    await pumpApp(tester, page: 293, more: const {'iqra-book': '1', 'iqra-bookturn': 'slide'});
    expect(squares(tester), isEmpty);
    final g = await tester.startGesture(const Offset(200, 420));
    await g.moveBy(const Offset(-30, 0));
    await g.moveBy(const Offset(-90, 0));
    await tester.pump();
    final s = squares(tester);
    expect(s.map((x) => x.$1), ['سجدة', 'سكتة']);
    expect(s[0].$2.center.dx, moreOrLessEquals(390 + 32 - 120, epsilon: .01));
    await g.up();
    await tester.pumpAndSettle();
    expect(squares(tester), isEmpty);
  });

  for (final (size, page, want) in [
    (const Size(1280, 900), 293, [('سجدة', 1123.0, 345.8), ('سكتة', 1123.0, 680.36)]),
    (const Size(1280, 900), 567, [('سكتةجائزة', 1123.0, 674.0)]),
    (const Size(844, 390), 293, [('سجدة', 745.0, 406.19), ('سكتة', 745.0, 854.36)]),
  ]) {
    testWidgets('beside the page on a wide screen: $page at ${size.width.toInt()}', (tester) async {
      await pumpApp(tester, page: page, size: size);
      final s = squares(tester);
      expect(s.map((x) => x.$1), want.map((x) => x.$1));
      for (var i = 0; i < s.length; i++) {
        expect(s[i].$2.width, 54);
        expect(s[i].$2.left, moreOrLessEquals(want[i].$2, epsilon: .6));
        expect(s[i].$2.center.dy, moreOrLessEquals(want[i].$3, epsilon: 1.5));
      }
    });
  }

  for (final (name, page) in const [('margin-567', 567), ('margin-293', 293)]) {
    testWidgets('$name: as a picture', (tester) async {
      debugDisableShadows = false;
      await pumpApp(tester, page: page, size: const Size(1280, 900), more: {'iqra-wmark': ''});
      await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/$name.png'));
      debugDisableShadows = true;
    });
  }

  test('the six pauses are on the words before them', () {
    final words = {for (final a in jsonDecode(File('../public/data/search.json').readAsStringSync()) as List) '${a[0]}:${a[1]}': List<String>.from(a[3])};
    for (final (k, _) in sakt) {
      final p = k.split(':');
      final w = words['${p[0]}:${p[1]}']![int.parse(p[2]) - 1];
      expect(k == '8:75:22' || w.contains('ۜ'), isTrue, reason: '$k $w');
    }
  });
}
