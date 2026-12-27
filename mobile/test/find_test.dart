// «بحث وتنقّل»: how the panel opens and closes, what writing in it finds, and where its results, its slider and its
// index button take the reader (feature «البحث» of docs/native/ACCEPTANCE.md). What the search finds, word for word
// against the web app, is in search_test.dart; how the panel looks is in find_golden_test.dart.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobin/app.dart';
import 'package:mobin/data/ayat.dart';
import 'package:mobin/data/store.dart';
import 'package:mobin/find/find_panel.dart';
import 'package:mobin/index/index_sheet.dart';
import 'package:mobin/mushaf/reader_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

void main() {
  ReaderScreenState reader(WidgetTester tester) => tester.state<ReaderScreenState>(find.byType(ReaderScreen));
  final panel = find.byType(FindPanel), box = find.byKey(const ValueKey('find-box')), slider = find.byKey(const ValueKey('find-slider'));
  String info(WidgetTester tester) => tester.widget<Text>(find.byKey(const ValueKey('find-info'))).data!;

  Future<void> open(WidgetTester tester, {int page = 3, Map<String, Object> more = const {}}) async {
    await loadFonts();
    await pumpApp(tester, page: page, more: more);
    await tester.tap(find.bySemanticsLabel('البحث والتنقل'));
    await tester.pumpAndSettle();
    expect(panel, findsOneWidget);
  }

  /// Writes in the box and waits for the search to follow.
  Future<void> write(WidgetTester tester, String text) async {
    await tester.enterText(box, text);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
  }

  testWidgets('the floating button opens the panel at the foot of the screen; its ×, its handle and the device\'s back put it away', (tester) async {
    await open(tester);
    final r = tester.getRect(panel);
    expect(r.bottom, 844);
    expect(r.left, 0);
    expect(r.width, 390);
    expect(r.height, 395); // as the web app's on a screen of this size
    expect(find.text('كلمة، أو سورة وآية مثل: البقرة ٢٥٥'), findsOneWidget);
    expect(find.text(FindPanel.lead), findsOneWidget); // what can be written, and examples to try
    for (final e in FindPanel.examples) {
      expect(find.text(e), findsOneWidget);
    }
    expect(info(tester), FindPanel.help);
    expect(find.text('٣ من ٦٠٤ · البقرة'), findsOneWidget);
    expect(find.text('الفهرس'), findsOneWidget);
    expect(tester.testTextInput.isVisible, false); // the keyboard waits for a touch on the box

    await tester.tap(find.bySemanticsLabel('إغلاق البحث'));
    await tester.pumpAndSettle();
    expect(panel, findsNothing);
    expect(reader(tester).findOpen, false);

    // the handle: a tap
    reader(tester).setFind(true);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('find-grab')));
    await tester.pumpAndSettle();
    expect(panel, findsNothing);

    // the handle: a short pull lets the panel come back, a long one puts it away
    reader(tester).setFind(true);
    await tester.pumpAndSettle();
    final top = tester.getRect(panel).top, grab = tester.getCenter(find.byKey(const ValueKey('find-grab')));
    var g = await tester.startGesture(grab);
    await g.moveBy(const Offset(0, 30));
    await tester.pump();
    expect(tester.getTopLeft(find.byKey(const ValueKey('find-close'))).dy, closeTo(top + 7 + 30, .01)); // the panel comes down with the finger
    await g.up();
    await tester.pumpAndSettle();
    expect(panel, findsOneWidget);
    expect(tester.getTopLeft(find.byKey(const ValueKey('find-close'))).dy, closeTo(top + 7, .01));
    g = await tester.startGesture(grab);
    await g.moveBy(const Offset(0, 60));
    await g.up();
    await tester.pumpAndSettle();
    expect(panel, findsNothing);

    reader(tester).setFind(true);
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(panel, findsNothing);
    expect(reader(tester).page, 3);
  });

  testWidgets('a touch anywhere outside the panel puts it away, and the touch goes on to the page', (tester) async {
    await open(tester);
    expect(reader(tester).dockOn, true);
    await tester.tapAt(const Offset(195, 300)); // on the page, above the panel
    await tester.pumpAndSettle();
    expect(panel, findsNothing);
    expect(reader(tester).dockOn, false); // the same tap put the floating button away, as a tap on the page does

    // a finger that turns the page from above the panel
    reader(tester).setFind(true);
    await tester.pumpAndSettle();
    await tester.flingFrom(const Offset(120, 300), const Offset(160, 0), 800);
    await tester.pumpAndSettle();
    expect(panel, findsNothing);
    expect(reader(tester).page, 4);
  });

  testWidgets('writing looks a moment after the last letter; what is found takes the place of the slider and the index', (tester) async {
    await open(tester);
    await tester.enterText(box, 'ختم الله');
    await tester.pump(const Duration(milliseconds: 100));
    expect(info(tester), FindPanel.help); // not yet
    expect(slider, findsOneWidget);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
    expect(info(tester), 'عدد الآيات: ١');
    expect(find.text('سورة البقرة · الآية ٧ · الصفحة ٣'), findsOneWidget);
    expect(tester.widget<MarkedAyah>(find.byType(MarkedAyah)).marked, {0, 1});
    expect(slider, findsNothing);
    expect(find.byKey(const ValueKey('find-index')), findsNothing);
    expect(find.text('تهجئة قريبة'), findsNothing);

    // a spelling near what is in the mushaf
    await write(tester, 'الرحمان الرحيم');
    expect(info(tester), 'عدد الآيات: ٦، بتهجئة قريبة مما كتبت');
    expect(find.text('تهجئة قريبة'), findsWidgets);

    // nothing found: the slider and the index stay
    await write(tester, 'ضضضضض');
    expect(info(tester), 'لا توجد نتائج. جرّب كلمة أقل أو تهجئة أخرى.');
    expect(slider, findsOneWidget);

    // more than the list holds
    await write(tester, 'الله');
    expect(info(tester), 'عدد الآيات: ٢٢٨، المعروض أول ١٥٠');
    expect(tester.getRect(panel).top, 40); // never taller than the screen less 40
    expect(tester.getRect(panel).bottom, 844);

    // the box cleared: as it was
    await write(tester, '');
    expect(info(tester), FindPanel.help);
    expect(slider, findsOneWidget);
    expect(find.byKey(const ValueKey('find-index')), findsOneWidget);
    expect(tester.getRect(panel).height, 395);
  });

  testWidgets('a number offers the page first, then the surah, the hizb and the juz; a name offers the surah', (tester) async {
    await open(tester);
    await write(tester, '٣٠');
    expect(info(tester), 'مواضع توافق ما كتبت:');
    final tops = [
      for (final t in ['الصفحة ٣٠', 'سورة الروم', 'الحزب ٣٠', 'الجزء ٣٠']) tester.getTopLeft(find.text(t)).dy,
    ];
    expect(tops, [...tops]..sort());
    expect(find.text('مكية · ٦٠ آية · الصفحة ٤٠٤'), findsOneWidget);
    expect(find.text('الصفحة ٢٩٢'), findsOneWidget);

    await write(tester, 'سيقول السفهاء');
    expect(find.text('الحزب ٣ · الجزء ٢'), findsOneWidget); // the quarter by its opening words, above the ayah itself
    final sub = find.textContaining('﴾ · الصفحة ٢٢');
    expect(tester.widget<Text>(sub).data, matches(RegExp(r'^سورة البقرة ﴿۞\u00a0\S+ \S+ \S+ \S+ \S+…﴾ · الصفحة ٢٢$'))); // its first five words
    expect(tester.getTopLeft(find.text('الحزب ٣ · الجزء ٢')).dy, lessThan(tester.getTopLeft(find.byType(MarkedAyah)).dy));
  });

  testWidgets('an ayah chosen: the panel goes, its page comes with the words found marked, and what was looked for is kept', (tester) async {
    await open(tester, page: 1);
    await write(tester, 'ختم الله');
    await tester.tap(find.byType(MarkedAyah));
    await tester.pumpAndSettle();
    expect(panel, findsNothing);
    expect(reader(tester).page, 3);
    expect(reader(tester).lit.found, {'2:7:1', '2:7:2'});
    expect(reader(tester).lit.ayahs, isEmpty);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('iqra-page'), '3');
    expect(jsonDecode(prefs.getString('iqra-recentq')!), ['ختم الله']);
    expect(tester.testTextInput.isVisible, false);

    // opened again the box is empty for the next search, with the earlier one under it
    reader(tester).setDock(true);
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('البحث والتنقل'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(box).controller!.text, '');
    expect(info(tester), FindPanel.help);
    expect(find.text('ختم الله'), findsOneWidget);
    expect(find.text('مسح السابق ×'), findsOneWidget);
    expect(reader(tester).lit.found, {'2:7:1', '2:7:2'}); // the words stay marked while the reader looks on

    // a turn of the page lets them go
    reader(tester).setFind(false);
    await tester.pumpAndSettle();
    reader(tester).go(-1);
    await tester.pumpAndSettle();
    reader(tester).go(1);
    await tester.pumpAndSettle();
    expect(reader(tester).page, 3);
    expect(reader(tester).lit.found, isEmpty);
  });

  testWidgets('a place chosen: its page comes, and the ayah a juz begins with is shaded', (tester) async {
    await open(tester);
    await write(tester, 'جزء ١');
    await tester.tap(find.descendant(of: panel, matching: find.text('الجزء ١'))); // (the page's own head says «الجزء ١» too)
    await tester.pumpAndSettle();
    expect(panel, findsNothing);
    expect(reader(tester).page, 1);
    expect(reader(tester).lit.ayahs, {'1:1'});
    expect(reader(tester).lit.found, isEmpty);

    reader(tester).setDock(true);
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('البحث والتنقل'));
    await tester.pumpAndSettle();
    await write(tester, 'البقره'); // (written with a ha: the surah is offered all the same)
    await tester.tap(find.text('سورة البقرة'));
    await tester.pumpAndSettle();
    expect(reader(tester).page, 2);
    expect(reader(tester).lit.ayahs, isEmpty);
    final prefs = await SharedPreferences.getInstance();
    expect(jsonDecode(prefs.getString('iqra-recentq')!), ['البقره', 'جزء ١']);
  });

  testWidgets('the earlier searches stand under the empty box: one touched is looked for again, and they can be cleared', (tester) async {
    await open(
      tester,
      more: {
        'iqra-recentq': jsonEncode(['الرحمن', 'ختم الله']),
      },
    );
    expect(find.text('بحثت عنه من قبل:'), findsOneWidget);
    expect(find.text('الرحمن'), findsOneWidget);
    expect(tester.getRect(panel).height, 453); // as the web app's: their name and their row, under the examples
    await tester.tap(find.text('ختم الله'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(box).controller!.text, 'ختم الله');
    expect(info(tester), 'عدد الآيات: ١');
    expect(find.text('مسح السابق ×'), findsNothing); // only while the box is empty

    await write(tester, '');
    await tester.tap(find.text('مسح السابق ×'));
    await tester.pumpAndSettle();
    expect(find.text('الرحمن'), findsNothing);
    expect(find.text('بحثت عنه من قبل:'), findsNothing);
    expect((await SharedPreferences.getInstance()).getString('iqra-recentq'), '[]');
    expect(tester.getRect(panel).height, 395);
  });

  testWidgets('no more than eight searches are kept, the latest first, each once', (tester) async {
    await open(
      tester,
      page: 1,
      more: {
        'iqra-recentq': jsonEncode([for (var i = 1; i <= 8; i++) 'بحث $i', 'ختم الله'].sublist(1)),
      },
    );
    await write(tester, '  ختم الله ');
    await tester.tap(find.byType(MarkedAyah));
    await tester.pumpAndSettle();
    expect(jsonDecode((await SharedPreferences.getInstance()).getString('iqra-recentq')!), ['ختم الله', for (var i = 2; i <= 8; i++) 'بحث $i']);
  });

  testWidgets('the slider: the number runs with the finger, the page follows it, the first page at the right', (tester) async {
    await open(tester);
    final r = tester.getRect(slider);
    expect(r.width, 362);
    double at(int page) => r.right - 8 - (page - 1) / 603 * (r.width - 16);
    final g = await tester.startGesture(Offset(at(3), r.center.dy));
    await tester.pump();
    expect(reader(tester).page, 3);
    await g.moveTo(Offset(at(100), r.center.dy));
    await tester.pump();
    expect(find.text('١٠٠ من ٦٠٤ · النساء'), findsOneWidget); // at once
    await g.moveTo(Offset(at(176), r.center.dy));
    await tester.pump();
    expect(find.text('١٧٦ من ٦٠٤ · الأعراف'), findsOneWidget);
    // the label rides over the knob: its right edge as far along as the knob is
    final label = tester.getRect(find.byKey(const ValueKey('find-where')));
    expect(label.right, closeTo(376 - 175 / 603 * (362 - label.width), .01));
    await g.up();
    await tester.pumpAndSettle();
    expect(reader(tester).page, 176);
    expect(panel, findsOneWidget); // the panel stays for another move
    expect((await SharedPreferences.getInstance()).getString('iqra-page'), '176');

    // a touch at either end
    await tester.tapAt(Offset(r.left + 2, r.center.dy));
    await tester.pumpAndSettle();
    expect(reader(tester).page, 604);
    expect(find.text('٦٠٤ من ٦٠٤ · الناس'), findsOneWidget);
    await tester.tapAt(Offset(r.right - 2, r.center.dy));
    await tester.pumpAndSettle();
    expect(reader(tester).page, 1);
  });

  testWidgets('while the finger slides, the page follows a breath behind: at most one page every 90 thousandths of a second', (tester) async {
    await open(tester);
    final r = tester.getRect(slider);
    double at(int page) => r.right - 8 - (page - 1) / 603 * (r.width - 16);
    final g = await tester.startGesture(Offset(at(3), r.center.dy));
    await g.moveTo(Offset(at(2), r.center.dy));
    await tester.pump(const Duration(milliseconds: 10));
    expect(reader(tester).page, 2); // the first step at once
    await g.moveTo(Offset(at(176), r.center.dy));
    await tester.pump(const Duration(milliseconds: 40));
    expect(reader(tester).page, 2);
    await g.moveTo(Offset(at(1), r.center.dy));
    await tester.pump(const Duration(milliseconds: 60));
    await tester.pump(const Duration(milliseconds: 10));
    expect(reader(tester).page, 1); // the last place of the finger, the one between passed over
    await g.up();
    await tester.pumpAndSettle();
    expect(reader(tester).page, 1);
  });

  testWidgets('the panel\'s large button opens the index in the panel\'s place', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('find-index')));
    await tester.pumpAndSettle();
    expect(panel, findsNothing);
    expect(find.byType(IndexSheet), findsOneWidget);
  });

  testWidgets('put away, the panel keeps what was written in it and what was found', (tester) async {
    await open(tester);
    await write(tester, 'ختم الله');
    await tester.tap(find.bySemanticsLabel('إغلاق البحث'));
    await tester.pumpAndSettle();
    expect(panel, findsNothing);
    expect(tester.testTextInput.isVisible, false);
    reader(tester).setDock(true);
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('البحث والتنقل'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(box).controller!.text, 'ختم الله');
    expect(info(tester), 'عدد الآيات: ١');
    expect(find.byType(MarkedAyah), findsOneWidget);
  });

  testWidgets('the keyboard lifts the panel and leaves the page where it stands', (tester) async {
    await open(tester);
    final foot = tester.getRect(find.byKey(const ValueKey('page-foot'))), head = tester.getRect(find.byKey(const ValueKey('page-head')));
    await tester.tap(box);
    await tester.pump();
    expect(tester.testTextInput.isVisible, true);
    tester.view.viewInsets = const FakeViewPadding(bottom: 600); // a keyboard 300 points high
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    expect(tester.getRect(panel).bottom, 544);
    expect(tester.getRect(find.byKey(const ValueKey('page-foot'))), foot);
    expect(tester.getRect(find.byKey(const ValueKey('page-head'))), head);
    await write(tester, 'الله');
    expect(tester.getRect(panel).top, 40); // what the keyboard leaves, less 40
    expect(tester.getRect(panel).bottom, 544);

    // the little × empties the box and the writing goes on
    await tester.tap(find.byKey(const ValueKey('find-empty')));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(box).controller!.text, '');
    expect(info(tester), FindPanel.help);
    expect(tester.testTextInput.isVisible, true);

    // a touch on the panel's own ground puts the keyboard away, not the panel
    await tester.tapAt(tester.getRect(panel).topLeft + const Offset(100, 20)); // (between the × and the handle)
    await tester.pump();
    expect(tester.testTextInput.isVisible, false);
    expect(panel, findsOneWidget);
  });

  testWidgets('the phone\'s own bar at the foot of the screen: the page keeps its room for it when the keyboard comes', (tester) async {
    await loadFonts();
    tester.view.viewPadding = const FakeViewPadding(top: 60, bottom: 40);
    tester.view.padding = const FakeViewPadding(top: 60, bottom: 40);
    addTearDown(tester.view.resetViewPadding);
    addTearDown(tester.view.resetPadding);
    await pumpApp(tester, page: 3);
    reader(tester).setFind(true);
    await tester.pumpAndSettle();
    final foot = tester.getRect(find.byKey(const ValueKey('page-foot')));
    expect(tester.getRect(panel).bottom, 844 - 20);
    tester.view.viewInsets = const FakeViewPadding(bottom: 600);
    tester.view.padding = const FakeViewPadding(top: 60); // (under a keyboard the bar's room is no longer in the way)
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byKey(const ValueKey('page-foot'))), foot);
    expect(tester.getRect(panel).bottom, 844 - 300);
  });

  testWidgets('the words not read: the panel says so, and looks again when asked again', (tester) async {
    await loadFonts();
    var fail = true;
    final ayat = AyatSource(() async => fail ? throw StateError('no file') : fixtureAyat().load().then((_) => '[[2,7,3,["خَتَمَ","اللَّهُ"]]]'));
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = const Size(780, 1688);
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({'iqra-page': '3'});
    await tester.pumpWidget(MobinApp(meta: fixtureMeta(), source: fixturePages(), ayat: ayat, projects: fixtureProjects(), content: fixtureContent(), store: await Store.open()));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pumpAndSettle();
    reader(tester).setFind(true);
    await tester.pumpAndSettle();
    await write(tester, 'ختم');
    expect(info(tester), 'تعذّر تحميل فهرس البحث. أعد المحاولة.');
    fail = false;
    await write(tester, 'ختم الله');
    expect(info(tester), 'عدد الآيات: ١');
  });
  testWidgets('an ayah asked by its surah and number: its place and the ayah; either opens its page with the ayah shaded', (tester) async {
    await open(tester);
    await write(tester, 'الفاتحة ٧');
    expect(info(tester), 'الآية ٧ من سورة الفاتحة');
    expect(find.text('سورة الفاتحة · الآية ٧'), findsOneWidget);
    expect(find.text('الصفحة ١ · الجزء ١'), findsOneWidget);
    expect(find.text('سورة الفاتحة · الآية ٧ · الصفحة ١'), findsOneWidget); // the ayah itself, under its place
    await tester.tap(find.text('سورة الفاتحة · الآية ٧'));
    await tester.pumpAndSettle();
    expect(reader(tester).page, 1);
    expect(reader(tester).lit.ayahs, {'1:7'});
    expect(reader(tester).lit.found, isEmpty);

    reader(tester).setFind(true);
    await tester.pumpAndSettle();
    await write(tester, '2:5');
    expect(info(tester), 'الآية ٥ من سورة البقرة');
    await tester.tap(find.text('سورة البقرة · الآية ٥ · الصفحة ٢'));
    await tester.pumpAndSettle();
    expect(reader(tester).page, 2);
    expect(reader(tester).lit.ayahs, {'2:5'});

    reader(tester).setFind(true);
    await tester.pumpAndSettle();
    await write(tester, 'البقرة ٣٠٠'); // a number the surah has not: its ayat, and the surah
    expect(info(tester), 'سورة البقرة آياتها من ١ إلى ٢٨٦.');
    expect(find.text('مدنية · ٢٨٦ آية · الصفحة ٢'), findsOneWidget);
  });

  testWidgets('an example under the empty box, touched, is written in the box and looked for', (tester) async {
    await open(tester);
    await tester.tap(find.text('الكهف'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(box).controller!.text, 'الكهف');
    expect(find.text(FindPanel.lead), findsNothing); // only while the box is empty
    expect(find.text('سورة الكهف'), findsOneWidget);
  });
}
