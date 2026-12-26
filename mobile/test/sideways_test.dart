// A phone or a tablet held sideways (Ahmad, 19 Dec 2026): on a phone the mushaf's page alone, without the box of a
// book's leaf; a page turned starts at its top; a swipe down at the top leaves full screen; on a tablet the two pages of
// the open mushaf, «تلقائي» or «صفحتان».
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/mushaf/page_shell.dart';
import 'package:mobin/mushaf/reader_screen.dart';

import 'support.dart';

void main() {
  setUpAll(loadFonts);
  ReaderScreenState reader(WidgetTester tester) => tester.state<ReaderScreenState>(find.byType(ReaderScreen));
  Finder key(String k) => find.byKey(ValueKey(k));
  ScrollPosition stage(WidgetTester tester) => tester
      .state<ScrollableState>(
        find.descendant(of: find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('stage-scroll')), matching: find.byType(Scrollable)).first,
      )
      .position;

  testWidgets('a phone held sideways: the page alone; the next page from its top', (tester) async {
    await pumpApp(tester, page: 2, size: const Size(760, 354));
    await tester.pump(const Duration(seconds: 3));
    expect(tester.widget<BoxedPage>(find.byType(BoxedPage)).bare, isTrue);
    stage(tester).jumpTo(stage(tester).maxScrollExtent);
    await tester.pump();
    expect(stage(tester).pixels, greaterThan(100));
    reader(tester).go(1);
    await tester.pumpAndSettle();
    expect(reader(tester).page, 3);
    expect(stage(tester).pixels, 0);
  });

  testWidgets('a phone held sideways: a swipe down at the page\'s top leaves full screen', (tester) async {
    await pumpApp(tester, page: 3, size: const Size(760, 354));
    await tester.pump(const Duration(seconds: 3));
    await tester.tap(key('full-open'));
    await tester.pumpAndSettle();
    expect(reader(tester).full, isTrue);
    stage(tester).jumpTo(200);
    await tester.pump();
    // (in the middle of the page a swipe down only scrolls)
    await tester.flingFrom(const Offset(380, 120), const Offset(0, 120), 800);
    await tester.pumpAndSettle();
    expect(reader(tester).full, isTrue);
    stage(tester).jumpTo(0);
    await tester.pump();
    await tester.flingFrom(const Offset(380, 120), const Offset(0, 120), 800);
    await tester.pumpAndSettle();
    expect(reader(tester).full, isFalse);
  });

  for (final (mode, two) in [('auto', true), ('2', true), ('1', false)]) {
    testWidgets('a tablet held sideways, «عرض الصفحات» $mode: ${two ? 'two pages' : 'one page'}', (tester) async {
      tester.view.viewPadding = const FakeViewPadding(top: 48, bottom: 96);
      tester.view.padding = const FakeViewPadding(top: 48, bottom: 96);
      addTearDown(tester.view.resetViewPadding);
      addTearDown(tester.view.resetPadding);
      await pumpApp(tester, page: 3, size: const Size(1000, 600), more: {'iqra-mode': mode});
      await tester.pump(const Duration(seconds: 3));
      expect(key('spread'), two ? findsOneWidget : findsNothing);
      expect(tester.widget<BoxedPage>(find.byType(BoxedPage).first).bare, isFalse);
    });
  }

  // Ahmad, 26 Dec 2026, a video of the web app on a phone turned on its side on an even page: the two pages came in
  // faint and from the side, as a page turned does. A device turned is not a page turned: the pages stand at once.
  testWidgets('a phone turned on its side on an even page: the two pages stand at once, as no page was turned', (tester) async {
    await pumpApp(tester, page: 2, more: {'iqra-mode': '2', 'iqra-book': '1'});
    await tester.pump(const Duration(seconds: 3));
    expect(find.byType(PageShell), findsOneWidget);
    Finder above(Finder of, bool Function(Widget) what) => find.ancestor(of: of, matching: find.byWidgetPredicate(what));
    bool faint(Widget w) => w is Opacity && w.opacity < 1;
    bool moved(Widget w) => w is Transform && w.transform.getTranslation().x != 0;

    tester.view.physicalSize = const Size(844, 390) * 2;
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 32));
      expect(find.byType(BoxedPage), findsNWidgets(2));
      expect(above(find.byType(BoxedPage).first, faint), findsNothing);
      expect(above(find.byType(BoxedPage).first, moved), findsNothing);
    }
    expect(reader(tester).page, 2);
    tester.view.physicalSize = const Size(390, 844) * 2;
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 32));
      expect(find.byType(PageShell), findsOneWidget);
      expect(above(find.byType(PageShell), faint), findsNothing);
      expect(above(find.byType(PageShell), moved), findsNothing);
    }
    expect(reader(tester).page, 2);
  });

  // (Ahmad, 19 Dec 2026: he has no tablet; «صفحتان» on a phone held sideways shows the tablet's look to try it)
  for (final (mode, two) in [('2', true), ('auto', false), ('1', false)]) {
    testWidgets('a phone held sideways, «${const {'2': 'صفحتان', '1': 'صفحة'}[mode] ?? 'تلقائي'}»: ${two ? 'two pages, the book with them' : 'the page alone'}', (tester) async {
      await pumpApp(tester, page: 3, size: const Size(760, 354), more: {'iqra-mode': mode, 'iqra-book': '1'});
      await tester.pump(const Duration(seconds: 3));
      expect(key('spread'), two ? findsOneWidget : findsNothing);
      expect(tester.widget<BoxedPage>(find.byType(BoxedPage).first).bare, !two);
      if (two) await expectLater(find.byType(ReaderScreen), matchesGoldenFile('goldens/phone-two-003.png'));
    });
  }
}
