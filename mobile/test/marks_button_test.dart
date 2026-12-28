// «علاماتي» in the bar (Ahmad, 24 Dec 2026): a seventh tool before day/night; floating above the search where the bar
// cannot hold seven; on a tablet held upright the search floats too, so its box is never squeezed in the bar. And what
// the button opens: the marks' tab of «مساحتي» (in its old place among the tabs), the page's ribbon first in it, and
// carrying on from each mark. «مساحتي» itself opens on the overview each time.
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/mushaf/reader_screen.dart';
import 'package:mobin/space/space_window.dart';
import 'package:mobin/ui/top_bar.dart';

import 'support.dart';

void main() {
  setUpAll(loadFonts);
  ReaderScreenState reader(WidgetTester tester) => tester.state<ReaderScreenState>(find.byType(ReaderScreen));
  const t = 1766000000000;
  final kept = {
    'iqra-wmark': '',
    'iqra-marks': jsonEncode({
      'hifz': {'key': '2:7', 'page': 3, 't': t},
      'read': {'key': '2:12', 'page': 3, 't': t},
      'rev': {'key': '2:30', 'page': 6, 't': t},
      'page': {'key': '2:6', 'page': 3, 't': t},
    }),
  };
  Finder key(String k) => find.byKey(ValueKey(k));

  test('where the search and the marks stand', () {
    expect(TopBar.findInBar(const Size(600, 1000)), isFalse, reason: 'a tablet held upright: the search floats');
    expect(TopBar.findInBar(const Size(701, 1000)), isTrue);
    expect(TopBar.marksInBar(const Size(352, 700)), isTrue, reason: 'eight tools give a little of their 40');
    expect(TopBar.marksInBar(const Size(351, 700)), isFalse);
  });

  testWidgets('a phone: eight tools in the bar, none upon another, «علاماتي» before day/night', (tester) async {
    for (final size in const [Size(390, 844), Size(360, 740), Size(352, 700)]) {
      await pumpApp(tester, page: 3, more: kept, size: size);
      await tester.pumpAndSettle();
      final ids = ['bar-idx', 'me-open', 'hifz-open', 'ts-go', 'lis-go', 'marks-go', 'theme-go', 'set-open'];
      final rects = [for (final id in ids) tester.getRect(key(id))];
      for (var i = 1; i < rects.length; i++) {
        expect(rects[i].right, lessThanOrEqualTo(rects[i - 1].left - 4), reason: '${ids[i]} stands clear to the left of ${ids[i - 1]} at ${size.width}');
      }
      expect(rects.first.right, lessThanOrEqualTo(size.width - 8));
      expect(rects.last.left, greaterThanOrEqualTo(8));
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('the button opens «مساحتي» on «علاماتي», the page\'s ribbon first in it; «مساحتي» opens on the overview', (tester) async {
    await pumpApp(tester, page: 3, more: kept);
    await tester.pumpAndSettle();
    await tester.tap(key('marks-go'));
    await tester.pumpAndSettle();
    final rows = ['mark-page', 'mark-hifz', 'mark-read', 'mark-rev'];
    for (final r in rows) {
      expect(key(r), findsOneWidget);
    }
    for (var i = 1; i < rows.length; i++) {
      expect(tester.getTopLeft(key(rows[i])).dy, greaterThan(tester.getTopLeft(key(rows[i - 1])).dy));
    }
    expect(find.text('علامة الصفحة'), findsOneWidget);
    // the tabs in their order of before: the overview first, «علاماتي» before «تعليقاتي» (Ahmad, 24 Dec 2026)
    expect(SpaceTab.values.first, SpaceTab.home);
    expect(SpaceTab.values[SpaceTab.values.length - 2], SpaceTab.marks);
    expect(tester.getRect(key('space-tab-marks')).right, lessThan(tester.getRect(key('space-tab-home')).left));
    // and «مساحتي» does not open on the marks after them: it opens on the overview each time
    await tester.tap(key('space-close'));
    await tester.pumpAndSettle();
    await tester.tap(key('me-open'));
    await tester.pumpAndSettle();
    expect(key('space-body-home'), findsOneWidget);
    expect(key('mark-page'), findsNothing);
    await tester.tap(key('space-close'));
    await tester.pumpAndSettle();
    await tester.tap(key('marks-go'));
    await tester.pumpAndSettle();
    await tester.tap(key('mark-page'));
    await tester.pumpAndSettle();
    expect(reader(tester).page, 3);
  });

  testWidgets('with no plan, reading, review and memorising carry on from their marks', (tester) async {
    await pumpApp(tester, page: 3, more: kept);
    await tester.pumpAndSettle();
    reader(tester).openSpace(SpaceTab.home);
    await tester.pumpAndSettle();
    expect(find.text('أكمل التلاوة'), findsOneWidget);
    expect(find.text('أكمل المراجعة'), findsOneWidget);
    expect(find.text('أكمل الحفظ'), findsOneWidget);
    await tester.ensureVisible(key('resume-rev'));
    await tester.tap(key('resume-rev'));
    await tester.pumpAndSettle();
    expect(reader(tester).page, 6, reason: 'the review mark stands on page 6');
  });

  testWidgets('a phone too narrow for eight tools: «علاماتي» floats above the search', (tester) async {
    await pumpApp(tester, page: 3, more: kept, size: const Size(320, 640));
    await tester.pumpAndSettle();
    expect(find.descendant(of: find.byType(TopBar), matching: key('marks-go')), findsNothing);
    reader(tester).setDock(true);
    await tester.pumpAndSettle();
    final marks = tester.getRect(key('marks-go')), search = tester.getRect(key('find-open'));
    expect(marks.bottom, lessThanOrEqualTo(search.top - 8));
    expect(marks.right, search.right);
    await tester.tap(key('marks-go'));
    await tester.pumpAndSettle();
    expect(key('mark-page'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a wide bar holds the logo and all its tools, and none falls out of it', (tester) async {
    for (final size in const [Size(701, 1000), Size(760, 354), Size(1000, 600), Size(1280, 800)]) {
      await pumpApp(tester, page: 3, more: kept, size: size);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '$size');
      expect(tester.getRect(key('about-open')).left, greaterThanOrEqualTo(tester.getRect(key('full-open')).right), reason: '$size');
      expect(tester.getRect(key('about-open')).right, lessThanOrEqualTo(size.width));
      expect(tester.getRect(key('set-open')).left, greaterThanOrEqualTo(0));
      expect(key('lis-go'), findsOneWidget);
    }
  });

  testWidgets('a tablet held upright (600 wide): the logo, eight tools and no search box in the bar; the search floats', (tester) async {
    await pumpApp(tester, page: 3, more: kept, size: const Size(600, 1000));
    await tester.pumpAndSettle();
    expect(key('about-open'), findsOneWidget); // (the logo, in the name's place)
    expect(find.text('نسخة تجريبية'), findsNothing);
    expect(key('bar-find'), findsNothing, reason: 'squeezed here, its lens stood off its middle (Ahmad\'s tablet)');
    final ids = ['bar-idx', 'me-open', 'hifz-open', 'ts-go', 'lis-go', 'marks-go', 'theme-go', 'set-open'];
    final rects = [for (final id in ids) tester.getRect(key(id))];
    for (var i = 1; i < rects.length; i++) {
      expect(rects[i].right, rects[i - 1].left - 6, reason: 'tools of 46 with gaps of 6, as the web app at this width');
      expect(rects[i].width, 46);
    }
    expect(rects.last.left, 16);
    reader(tester).setDock(true);
    await tester.pumpAndSettle();
    expect(tester.getRect(key('find-open')).width, greaterThan(100));
    expect(tester.takeException(), isNull);
  });
}
