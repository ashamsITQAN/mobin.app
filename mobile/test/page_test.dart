import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/mushaf/page_data.dart';
import 'package:mobin/mushaf/page_layout.dart';
import 'package:mobin/ui/colors.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

MushafPage fixture(int n) => MushafPage.parse(File('test/fixtures/${n.toString().padLeft(3, '0')}.mbn').readAsBytesSync());

void main() {
  test('a page keeps the tree and the keys the web app reads', () {
    final p = fixture(3);
    expect(p.number, 3);
    expect([p.width, p.height], [345, 550]);
    expect(p.lines.length, 15);
    final words = p.root.byClass('word').toList();
    expect(words.length, 127);
    expect(words.first['data-word-key'], '2:6:1');
    expect(p.root.byClass('ayah-mark').map((m) => m['data-ayah-key']), containsAll(['2:6', '2:16']));
    expect(p.root.byClass('letter').length, 570);
    expect(fixture(2).root.byClass('surah-name').single['data-sid'], '2');
    expect(fixture(176).root.byClass('sajdah-mark').single['data-ayah-key'], '7:206');
  });

  test('a short page keeps its printed spacing, in the middle (the web app: viewBox 62.227 63.921 220.791 422.205)', () {
    final l = PageLayout.fit(fixture(1), 376, 719);
    expect(l.moves, isEmpty);
    expect(l.viewBox.left, closeTo(62.227, .02));
    expect(l.viewBox.top, closeTo(63.921, .02));
    expect(l.viewBox.width, closeTo(220.791, .03));
    expect(l.viewBox.height, closeTo(422.205, .03));
    expect(l.height, 719);
    expect(l.opensWithBanner, isTrue);
  });

  test('a full page is spread down the screen: every line moves, the first stays', () {
    final p = fixture(3), l = PageLayout.fit(p, 376, 719);
    final lines = [...p.lines]..sort((a, b) => int.parse(a['data-line']!).compareTo(int.parse(b['data-line']!)));
    expect(l.moves[lines.first], 0);
    final steps = [for (final x in lines) l.moves[x]!];
    for (var i = 1; i < steps.length; i++) {
      expect(steps[i], greaterThan(steps[i - 1]));
    }
    expect(l.viewBox.height * 376 / l.viewBox.width, closeTo(719, .5));
    expect(l.opensWithBanner, isFalse);
    // every ayah number goes down with its line
    for (final m in p.root.byClass('ayah-mark')) {
      expect(l.moves[m], isNotNull);
    }
  });

  test('digits are written in Arabic', () => expect(ar('الصفحة 604'), 'الصفحة ٦٠٤'));

  testWidgets('later pages lie to the left, and the app opens where the reading was', (tester) async {
    await loadFonts();
    await pumpApp(tester, page: 2);
    expect(find.text('سورة البقرة'), findsOneWidget);
    expect(find.text('٢'), findsOneWidget);
    await tester.drag(find.text('سورة البقرة'), const Offset(300, 0)); // the finger goes right: the next page comes from the left
    await tester.pumpAndSettle();
    expect(find.text('٣'), findsOneWidget);
    expect((await SharedPreferences.getInstance()).getString('iqra-page'), '3');
    await tester.drag(find.text('٣'), const Offset(-300, 0));
    await tester.pumpAndSettle();
    await tester.drag(find.text('٢'), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(find.text('سورة الفاتحة'), findsOneWidget);
  });

  testWidgets('the bar\'s button turns the night on and off, and the choice is kept', (tester) async {
    await loadFonts();
    await pumpApp(tester);
    await tester.tap(find.bySemanticsLabel('الوضع الليلي'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('الوضع النهاري'), findsOneWidget);
    expect((await SharedPreferences.getInstance()).getString('iqra-theme'), 'dark');
  });

  testWidgets('every button says what it is to a screen reader, in the web app\'s words', (tester) async {
    await loadFonts();
    await pumpApp(tester);
    for (final label in ['الفهرس', 'مساحتي: خططي وأهدافي ونشاطي وعلاماتي وتعليقاتي', 'الحفظ', 'تسميع', 'الإعدادات', 'علامة على الصفحة', 'الصفحة 1', 'البحث والتنقل', 'صفحة المصحف 1']) {
      expect(find.bySemanticsLabel(label), findsOneWidget, reason: label);
    }
  });
}
