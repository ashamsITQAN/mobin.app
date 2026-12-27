// A quick tap on a word (touching by word) shows its small window, and two quick taps on an ayah put the reading
// mark (ق) on it (Ahmad, 20 Dec: «لو فعلت التفاعل على الكلمة فإن خدمات اللمس السريع لا تعمل», «علامة القراءة (ق) مباشرة»).
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/mushaf/reader_screen.dart';
import 'package:mobin/sheet/place_sheet.dart';
import 'package:mobin/ui/tips.dart';

import 'support.dart';

void main() {
  ReaderScreenState reader(WidgetTester tester) => tester.state<ReaderScreenState>(find.byType(ReaderScreen));
  Future<void> open(WidgetTester tester, {String? touch, Map<String, String> more = const {}}) async {
    await loadFonts();
    await pumpApp(tester, page: 3, more: {'iqra-touch': ?touch, ...more});
    await tester.pump(const Duration(seconds: 10)); // the floating tools have stepped aside
    await tester.pumpAndSettle();
  }

  // a finger's quick tap at a moment of its own (the moments tell two quick taps from two slow ones)
  var pointer = 20;
  Future<void> tapAt(WidgetTester tester, Offset at, int ms) async {
    final p = TestPointer(pointer++, PointerDeviceKind.touch);
    await tester.sendEventToBinding(p.down(at, timeStamp: Duration(milliseconds: ms)));
    await tester.sendEventToBinding(p.up(timeStamp: Duration(milliseconds: ms + 60)));
    await tester.pump(const Duration(milliseconds: 60));
  }

  final pop = find.byKey(const ValueKey('wpop'));

  testWidgets('touching by word, a quick tap on a word shows its meaning in a small window under it; «المزيد» opens the word', (tester) async {
    await open(tester, touch: 'word');
    final r = reader(tester), at = r.whereIs('2:7:2')!;
    await tapAt(tester, at, 1000);
    await tester.pumpAndSettle();
    expect(pop, findsOneWidget);
    expect(find.text('المعنى'), findsOneWidget);
    expect(find.textContaining('لَفظُ الجَلالَةِ'), findsOneWidget);
    expect(r.lit.pressedWord, '2:7:2'); // the word is shaded while its window is open
    expect(r.place, isNull); // the word's whole window is not opened
    expect(r.dockOn, isTrue); // the floating tools come with it
    final box = tester.getRect(pop);
    expect(box.width, 280);
    expect(box.top, greaterThan(at.dy)); // under the word
    expect(box.left, greaterThanOrEqualTo(10));
    expect(box.right, lessThanOrEqualTo(380));
    // a touch outside closes it
    await tester.tapAt(const Offset(3, 500)); // (beside the page)
    await tester.pumpAndSettle();
    expect(pop, findsNothing);
    expect(r.lit.pressedWord, isNull);
    expect(r.place, isNull);
    // «المزيد»
    await tapAt(tester, at, 5000);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('wpop-more')));
    await tester.pumpAndSettle();
    expect(pop, findsNothing);
    expect(r.level, Level.word);
    expect(r.place?.word, '2:7:2');
  });

  testWidgets('with «محتوى الكلمة باللمسة السريعة» off, or touching by ayah, a quick tap on a word shows nothing', (tester) async {
    for (final more in [
      {'iqra-touch': 'word', 'iqra-wtapon': '0'},
      <String, String>{},
    ]) {
      await open(tester, more: more);
      await tapAt(tester, reader(tester).whereIs('2:7:2')!, 1000);
      await tester.pumpAndSettle();
      expect(pop, findsNothing);
    }
  });

  testWidgets('the window shows what the reader chose: the i\'rab and the sarf as well', (tester) async {
    await open(tester, touch: 'word', more: {'iqra-wtap': '["word-meanings","irab-word","sarf-word"]'});
    await tapAt(tester, reader(tester).whereIs('2:7:2')!, 1000);
    await tester.pumpAndSettle();
    expect(find.text('المعنى'), findsOneWidget);
    expect(find.descendant(of: pop, matching: find.text('الإعراب')), findsOneWidget);
    expect(find.descendant(of: pop, matching: find.text('الصرف')), findsOneWidget);
  });

  testWidgets('two quick taps on an ayah put the reading mark on it; two slow ones do not; two on another ayah move it', (tester) async {
    await open(tester);
    final r = reader(tester), a = r.whereIs('2:7:2')!, b = r.whereIs('2:8:3')!;
    await tapAt(tester, a, 1000);
    await tapAt(tester, a, 1700); // 0.7 s later: two taps, not a double one
    expect(r.mine.marks['read'], isNull);
    await tapAt(tester, a, 1950);
    expect(r.mine.marks['read']?['key'], '2:7');
    expect(r.mine.marks['read']?['page'], 3);
    expect(r.toastNow, 'وُضعت علامة القراءة على هذه الآية.');
    expect(r.lit.bookmarks, contains(('read', '2:7')));
    await tapAt(tester, b, 3000);
    await tapAt(tester, b, 3200);
    expect(r.mine.marks['read']?['key'], '2:8');
    expect(r.toastNow, 'نُقلت علامة القراءة إلى هذه الآية.');
    await tapAt(tester, b, 4000);
    await tapAt(tester, b, 4200);
    expect(r.mine.marks['read']?['key'], '2:8'); // two more taps never take it off
    expect(r.toastNow, 'علامة القراءة على هذه الآية من قبل.');
    expect(r.place, isNull); // nothing opened
    // one tap on one ayah and one on another is not a double tap
    await tapAt(tester, a, 6000);
    await tapAt(tester, b, 6200);
    expect(r.mine.marks['read']?['key'], '2:8');
  });

  testWidgets('touching by word, two quick taps on an ayah\'s number put the mark; on a word they show the word', (tester) async {
    await open(tester, touch: 'word');
    final r = reader(tester), n = r.whereIs('2:7')!;
    await tapAt(tester, n, 1000);
    await tapAt(tester, n, 1200);
    expect(r.mine.marks['read']?['key'], '2:7');
    await tester.pumpAndSettle();
    final w = r.whereIs('2:8:3')!;
    await tapAt(tester, w, 3000);
    await tapAt(tester, w, 3200);
    expect(r.mine.marks['read']?['key'], '2:7');
    expect(pop, findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });

  test('the app\'s round tells of the two taps, to a finger only, as new (5)', () {
    final step = appSteps(finger: true, phone: true).last;
    expect(step.text, startsWith('نقرتان سريعتان على آية'));
    expect(step.since, 5);
    expect(appSteps(finger: false, phone: false).any((s) => s.text.startsWith('نقرتان')), isFalse);
  });
}
