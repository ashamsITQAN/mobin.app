// The reader's own marks: the three of memorising, reading and revising, put on an ayah from its window («علامتي هنا»)
// and shown on the page as small flags over its number; and the page's own mark, its button in the head and the ribbon
// that comes down the page. Held to the web app's own picture of the same marks (mobin.app, 18 Dec 2026).
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/app.dart';
import 'package:mobin/mushaf/reader_screen.dart';

import 'support.dart';

void main() {
  setUpAll(loadFonts);
  ReaderScreenState reader(WidgetTester tester) => tester.state<ReaderScreenState>(find.byType(ReaderScreen));
  final kept = jsonEncode({
    'hifz': {'key': '2:7', 'page': 3, 't': 1},
    'read': {'key': '2:7', 'page': 3, 't': 1},
    'rev': {'key': '2:12', 'page': 3, 't': 1},
    'page': {'key': '2:6', 'page': 3, 't': 1},
  });

  testWidgets('marks-003', (tester) async {
    debugDisableShadows = false;
    await pumpApp(tester, page: 3, more: {'iqra-marks': kept, 'iqra-wmark': ''});
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/marks-003.png'));
    debugDisableShadows = true;
  });

  testWidgets('a mark is put on the ayah open, moved to another, and taken away; the page shows it', (tester) async {
    await pumpApp(tester, page: 3);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    final r = reader(tester);
    var g = await tester.startGesture(r.whereIs('2:7')!);
    await tester.pump(const Duration(milliseconds: 460));
    await g.up();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('bmk-hifz')));
    await tester.pump();
    expect(r.mine.marks['hifz']?['key'], '2:7');
    expect(r.lit.bookmarks, [('hifz', '2:7')]);
    expect(find.text('وُضعت علامة الحفظ على هذه الآية.'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('bmk-hifz')));
    await tester.pump();
    expect(r.mine.marks['hifz'], isNull);
    expect(find.text('أُزيلت علامة الحفظ.'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('bmk-read')));
    await tester.pumpAndSettle(const Duration(seconds: 5));
    await tester.tap(find.byKey(const ValueKey('sheet-close')));
    await tester.pumpAndSettle();
    g = await tester.startGesture(r.whereIs('2:9')!);
    await tester.pump(const Duration(milliseconds: 460));
    await g.up();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('bmk-read')));
    await tester.pump();
    expect(r.mine.marks['read']?['key'], '2:9');
    expect(find.text('نُقلت علامة القراءة إلى هذه الآية.'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 5));
  });

  testWidgets('the page\'s mark: its button fills red, a ribbon comes down and goes; a second press takes it off', (tester) async {
    await pumpApp(tester, page: 3);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    final r = reader(tester);
    await tester.tap(find.byKey(const ValueKey('pmark')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(r.mine.marks['page']?['page'], 3);
    expect(find.byKey(const ValueKey('ribbon')), findsOneWidget);
    expect(tester.getRect(find.byKey(const ValueKey('ribbon'))).height, greaterThan(300));
    expect(r.place, isNull); // the press is the button's: no window, no tools
    await tester.pump(const Duration(seconds: 2));
    expect(find.byKey(const ValueKey('ribbon')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('pmark')));
    await tester.pump();
    expect(r.mine.marks['page'], isNull);
    await tester.pumpAndSettle(const Duration(seconds: 5));
  });
}
