// «شكل الكتاب» on one page held upright: a leaf of a book lying on a table (Ahmad, 26 Dec 2026, with a picture of such a
// page: «هل يمكن أن يكون تشغيل شكل الكتاب هكذا مع الاحتفاظ بشريط الأدوات العلوي يظهر في غير ملء الشاشة ويختفي عند ملء
// الشاشة»، «وضع حد للصفحات سيجعل الأمر أكثر جمالا»، «لن نحتاج للسهم جنب مربع الرقم تحت»). The numbers are the web app's
// own, read from it on a screen of 390 x 844.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/app.dart';
import 'package:mobin/mushaf/reader_screen.dart';
import 'package:mobin/ui/colors.dart';

import 'support.dart';

void main() {
  Finder key(String k) => find.byKey(ValueKey(k));
  Finder arrow() => find.byWidgetPredicate((w) => w is CustomPaint && '${w.painter.runtimeType}' == '_Arrow');
  const book = {'iqra-book': '1'};
  setUpAll(loadFonts);
  ReaderScreenState reader(WidgetTester tester) => tester.state<ReaderScreenState>(find.byType(ReaderScreen));

  testWidgets('a right-hand page is a leaf: square at the spine on the left, the table past its right edge, above and below', (tester) async {
    await pumpApp(tester, page: 3, more: book);
    expect(tester.getRect(key('leaf')), const Rect.fromLTWH(0, 69, 377, 765));
    // (the head is 34 high here, the surah's name being written: drawn, it is 35 on this screen and the web's numbers are 104 and 700)
    expect(tester.getRect(key('page-art')), const Rect.fromLTWH(3, 103, 368, 701));
    expect(tester.getRect(key('table')), const Rect.fromLTWH(0, 0, 390, 844));
    // the shade toward the spine lies on the leaf, from its top to its foot
    expect(tester.getRect(key('spine')), rectMoreOrLessEquals(const Rect.fromLTWH(0, 69, 37.7, 765), epsilon: .01));
    expect(arrow(), findsNothing);
    expect(key('table-foot'), findsNothing); // (a screen that keeps no room for itself)
    await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/leaf-003.png'));
  });

  testWidgets('a left-hand page is its mirror', (tester) async {
    await pumpApp(tester, page: 2, more: book);
    expect(tester.getRect(key('leaf')), const Rect.fromLTWH(13, 69, 377, 765));
    expect(tester.getRect(key('spine')).right, 390);
    expect(tester.getRect(key('spine')).width, closeTo(37.7, .01));
    await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/leaf-002.png'));
  });

  testWidgets('full screen takes the bar away and leaves the leaf in its frame', (tester) async {
    await pumpApp(tester, page: 3, more: book);
    reader(tester).setFull(true);
    await tester.pumpAndSettle();
    expect(tester.getRect(key('leaf')), const Rect.fromLTWH(0, 10, 377, 824));
    expect(tester.getRect(key('page-art')), const Rect.fromLTWH(3, 44, 368, 760));
    await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/leaf-003-full.png'));
    reader(tester).setFull(false);
    await tester.pumpAndSettle();
    expect(tester.getRect(key('leaf')), const Rect.fromLTWH(0, 69, 377, 765));
  });

  testWidgets('at night the table and the leaf are the night\'s', (tester) async {
    await pumpApp(tester, page: 3, brightness: Brightness.dark, more: book);
    expect(tester.widget<ColoredBox>(find.descendant(of: key('table'), matching: find.byType(ColoredBox))).color, MobinColors.night.table);
    await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/leaf-003-dark.png'));
  });

  testWidgets('the room a phone keeps for itself is part of the table: the leaf loses nothing to the frame there', (tester) async {
    tester.view.padding = const FakeViewPadding(top: 94, bottom: 68); // (47 and 34 points on a screen of 2 dots to the point)
    tester.view.viewPadding = const FakeViewPadding(top: 94, bottom: 68);
    await pumpApp(tester, page: 3, more: book);
    // with the bar: the table shows 9 under the bar, and the phone's own room is the frame at the foot
    expect(tester.getRect(key('table-foot')), const Rect.fromLTWH(0, 810, 390, 34));
    expect(key('table-top'), findsNothing);
    expect(tester.getRect(key('leaf')).bottom, 809); // (one point of the stage's spare under it)
    expect(tester.getRect(key('leaf')).top, 47 + 59 + 9 + 1);
    reader(tester).setFull(true);
    await tester.pumpAndSettle();
    expect(tester.getRect(key('table-top')), const Rect.fromLTWH(0, 0, 390, 47));
    expect(tester.getRect(key('leaf')), const Rect.fromLTWH(0, 48, 377, 761));
    await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/leaf-003-safe.png'));
  });

  testWidgets('without «شكل الكتاب» the page is as it was, with the arrow beside its number', (tester) async {
    await pumpApp(tester, page: 3);
    expect(key('leaf'), findsNothing);
    expect(key('table'), findsNothing);
    expect(key('spine'), findsNothing);
    expect(arrow(), findsOneWidget);
    expect(tester.getRect(key('page-art')), const Rect.fromLTWH(7, 94, 376, 719));
  });
}
