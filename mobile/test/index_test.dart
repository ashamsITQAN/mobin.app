// The index window: how it opens and closes, what it lists, and where it takes the reader (features «الفهرس» and
// «الانتقال إلى صفحة» of docs/native/ACCEPTANCE.md).
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobin/index/index_sheet.dart';
import 'package:mobin/mushaf/reader_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

void main() {
  ReaderScreenState reader(WidgetTester tester) => tester.state<ReaderScreenState>(find.byType(ReaderScreen));
  Future<void> open(WidgetTester tester, {int page = 1}) async {
    await loadFonts();
    await pumpApp(tester, page: page);
    await tester.tap(find.bySemanticsLabel('الفهرس').first);
    await tester.pumpAndSettle();
    expect(find.byType(IndexSheet), findsOneWidget);
  }

  testWidgets('the bar\'s first button opens the index; its ×, a touch outside it and the device\'s back close it', (tester) async {
    await open(tester);
    expect(find.text('الفهرس'), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, '1'); // the page being read, in the box
    await tester.tap(find.bySemanticsLabel('إغلاق الفهرس'));
    await tester.pumpAndSettle();
    expect(find.byType(IndexSheet), findsNothing);

    reader(tester).setIndex(true);
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(195, 30)); // on the veil, above the window
    await tester.pumpAndSettle();
    expect(find.byType(IndexSheet), findsNothing);

    reader(tester).setIndex(true);
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(IndexSheet), findsNothing);
    expect(reader(tester).page, 1);
  });

  testWidgets('the surahs stand under their juz, with the place being read marked', (tester) async {
    await open(tester);
    expect(find.text('الجزء ١'), findsWidgets);
    expect(find.text('من ص ١'), findsOneWidget);
    expect(find.text('سورة الفاتحة'), findsWidgets);
    expect(find.text('مكية'), findsWidgets);
    expect(find.text('٧ آيات'), findsOneWidget);
    expect(find.text('أنت هنا'), findsOneWidget);
    expect(find.text('يبدأ في أثناء سورة البقرة من الآية ١٤٢'), findsOneWidget); // the second juz begins inside a surah
    expect(find.text('سورة الناس', skipOffstage: false), findsOneWidget);
    expect(find.text('الجزء ٣٠', skipOffstage: false), findsOneWidget);
  });

  testWidgets('opened far into the mushaf, the list stands where the web app\'s does (page 176: 732 points down)', (tester) async {
    await open(tester, page: 176);
    final list = tester.state<ScrollableState>(find.descendant(of: find.byType(CustomScrollView), matching: find.byType(Scrollable)));
    expect(list.position.pixels, closeTo(732, 1));
    expect(find.text('أنت هنا'), findsOneWidget);
  });

  testWidgets('a surah\'s card goes to its page, and the app remembers the page', (tester) async {
    await open(tester);
    await tester.tap(find.text('سورة البقرة'));
    await tester.pumpAndSettle();
    expect(find.byType(IndexSheet), findsNothing);
    expect(reader(tester).page, 2);
    expect(find.bySemanticsLabel('صفحة المصحف 2'), findsOneWidget);
    expect((await SharedPreferences.getInstance()).getString('iqra-page'), '2');
  });

  testWidgets('a page number written in the box goes to that page, in any digits; a number outside the mushaf does nothing', (tester) async {
    await open(tester);
    await tester.enterText(find.byType(TextField), '٣');
    await tester.tap(find.text('انتقال'));
    await tester.pumpAndSettle();
    expect(reader(tester).page, 3);
    expect(find.byType(IndexSheet), findsNothing);

    reader(tester).setIndex(true);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, '3');
    await tester.enterText(find.byType(TextField), '700');
    await tester.testTextInput.receiveAction(TextInputAction.go);
    await tester.pumpAndSettle();
    expect(find.byType(IndexSheet), findsOneWidget);
    expect(reader(tester).page, 3);
    await tester.enterText(find.byType(TextField), '2');
    await tester.testTextInput.receiveAction(TextInputAction.go);
    await tester.pumpAndSettle();
    expect(reader(tester).page, 2);
  });

  testWidgets('the juz and the hizb are named by the opening words of their first ayah, and a hizb lists its quarters', (tester) async {
    await open(tester);
    await tester.tap(find.bySemanticsLabel('الأجزاء'));
    await tester.pumpAndSettle();
    expect(find.textContaining(RegExp(r'^سورة الفاتحة ﴿.+ .+ .+ .+﴾$')), findsOneWidget); // the whole basmalah: four words, no «…»
    expect(find.textContaining('سورة البقرة ﴿'), findsWidgets);
    expect(find.text('الجزء ٣٠', skipOffstage: false), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('الأحزاب'));
    await tester.pumpAndSettle();
    expect(find.text('الحزب ١'), findsOneWidget);
    expect(find.text('الربع الأول'), findsWidgets); // (to be heard by itself)
    expect(find.text('من مطلع الحزب'), findsWidgets);
    expect(find.text('ربع الحزب'), findsWidgets);
    expect(find.text('نصف الحزب'), findsWidgets);
    expect(find.text('ثلاثة أرباع الحزب'), findsWidgets);
    expect(find.text('الحزب ٦٠', skipOffstage: false), findsOneWidget);

    // a quarter goes to its page (the quarter of the first hizb is on page 5, which these tests do not carry: page 2 is
    // reached through the second surah instead), and the list last looked at is the one that opens next time
    await tester.tap(find.bySemanticsLabel('إغلاق الفهرس'));
    await tester.pumpAndSettle();
    reader(tester).setIndex(true);
    await tester.pumpAndSettle();
    expect(find.text('الحزب ١'), findsOneWidget);
  });
  testWidgets('«صفحة | آية»: an ayah by its surah (the page\'s own, or one chosen) and number opens its page with the ayah shaded', (tester) async {
    await open(tester, page: 3);
    expect(find.byKey(const ValueKey('idx-ayah')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('idx-mode-ayah')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('idx-ayah')), findsOneWidget);
    expect(find.text('٢ البقرة'), findsOneWidget); // the surah of the page being read
    expect(find.text('آيات سورة البقرة: من ١ إلى ٢٨٦. ويمكنك أن تكتب في البحث: البقرة ٥'), findsOneWidget);
    expect((await SharedPreferences.getInstance()).getString('iqra-idxgo'), 'ayah');

    await tester.enterText(find.byKey(const ValueKey('idx-ayn')), '300');
    await tester.tap(find.byKey(const ValueKey('idx-ayah-go')));
    await tester.pumpAndSettle();
    expect(find.byType(IndexSheet), findsOneWidget);
    expect(find.textContaining('لا توجد في سورة البقرة آية بهذا الرقم.'), findsOneWidget);

    // another surah, from the list of surahs
    await tester.tap(find.byKey(const ValueKey('idx-sura')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('choice-1')));
    await tester.pumpAndSettle();
    expect(find.text('١ الفاتحة'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('idx-ayn')), '٧');
    await tester.tap(find.byKey(const ValueKey('idx-ayah-go')));
    await tester.pumpAndSettle();
    expect(find.byType(IndexSheet), findsNothing);
    expect(reader(tester).page, 1);
    expect(reader(tester).lit.ayahs, {'1:7'});

    // the choice stays for the next time
    reader(tester).setIndex(true);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('idx-ayah')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('idx-mode-page')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('idx-ayah')), findsNothing);
    expect((await SharedPreferences.getInstance()).getString('iqra-idxgo'), 'page');
  });
}
