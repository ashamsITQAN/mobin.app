// The settings: how the window opens and closes, how a row is turned or chosen, what is kept and under which key, and
// what the page shows of it at once (feature «الإعدادات» of docs/native/ACCEPTANCE.md).
import 'dart:convert';

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobin/index/index_sheet.dart';
import 'package:mobin/mushaf/reader_screen.dart';
import 'package:mobin/recite/ear.dart';
import 'package:mobin/sheet/place_sheet.dart';
import 'package:mobin/settings/settings_sheet.dart';
import 'package:mobin/ui/colors.dart';
import 'package:mobin/ui/exact_text.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'recite_support.dart';
import 'support.dart';

void main() {
  setUpAll(loadFonts);
  ReaderScreenState reader(WidgetTester tester) => tester.state<ReaderScreenState>(find.byType(ReaderScreen));
  SettingsSheetState sheet(WidgetTester tester) => tester.state<SettingsSheetState>(find.byType(SettingsSheet, skipOffstage: false));
  Future<String?> kept(String key) async => (await SharedPreferences.getInstance()).getString('iqra-$key');
  Finder key(String k) => find.byKey(ValueKey(k));
  // (an explanation is drawn line by line: it is found by the whole of what it says)
  Finder written(String words) => find.byWidgetPredicate((w) => w is ExactText && w.text == words);
  String said(WidgetTester tester, String k) => tester.widget<Text>(key(k)).data!;

  Future<void> open(WidgetTester tester, {int page = 3, Map<String, Object> more = const {}, SettingsTab? tab, Future<void> Function(bool on)? keepAwake, Ear? ear}) async {
    await pumpApp(tester, page: page, more: more, keepAwake: keepAwake, ear: ear);
    await tester.tap(find.bySemanticsLabel('الإعدادات').first);
    await tester.pumpAndSettle();
    expect(find.byType(SettingsSheet), findsOneWidget);
    if (tab != null) {
      await tester.ensureVisible(find.text(settingsTabNames[tab]!)); // (the row of sections scrolls)
      await tester.pump();
      await tester.tap(find.text(settingsTabNames[tab]!));
      await tester.pumpAndSettle();
    }
  }

  Future<void> press(WidgetTester tester, String k) async {
    await tester.ensureVisible(key(k));
    await tester.pumpAndSettle();
    await tester.tap(key(k));
    await tester.pumpAndSettle();
  }

  /// Opens a choice and presses one of its names.
  Future<void> choose(WidgetTester tester, String id, String name) async {
    // (on the row's chosen value: a long name puts its «i» near the row's middle)
    await tester.ensureVisible(key('opt-$id'));
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getRect(key('opt-$id')).centerLeft + const Offset(40, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: key('seg-$id'), matching: find.text(name)));
    await tester.pump();
  }

  testWidgets('the bar\'s last button opens the settings; ×, a touch outside the window and the device\'s back close them', (tester) async {
    await open(tester);
    expect(reader(tester).settingsOpen, isTrue);
    expect(find.text('المصحف'), findsOneWidget); // the first section, its first row
    await tester.tap(key('set-close'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsSheet), findsNothing);

    reader(tester).setSettings(true);
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(195, 30)); // on the veil, above the window
    await tester.pumpAndSettle();
    expect(find.byType(SettingsSheet), findsNothing);

    reader(tester).setSettings(true);
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(SettingsSheet), findsNothing);
    expect(reader(tester).page, 3);
  });

  testWidgets('the settings take the place of the index, and the window is as wide as the phone allows', (tester) async {
    await pumpApp(tester, page: 3);
    reader(tester).setIndex(true);
    await tester.pumpAndSettle();
    reader(tester).setSettings(true);
    await tester.pumpAndSettle();
    expect(find.byType(IndexSheet), findsNothing);
    final r = tester.getRect(find.byType(SettingsSheet));
    expect(r.width, 366);
    expect(r.height, closeTo(844 * .84, .01));
    expect(r.center.dy, closeTo(422, .01));
  });

  testWidgets('seven sections, each built; the section is kept when the window comes back', (tester) async {
    await open(tester);
    for (final t in SettingsTab.values.where((t) => t != SettingsTab.bar)) {
      expect(find.descendant(of: find.byType(SingleChildScrollView).first, matching: find.text(settingsTabNames[t]!, skipOffstage: false)), findsOneWidget);
    }
    await tester.ensureVisible(find.text('التسميع والتلاوة'));
    await tester.pump();
    await tester.tap(find.text('التسميع والتلاوة'));
    await tester.pumpAndSettle();
    expect(find.text('التسميع الصارم'), findsOneWidget);
    expect(find.text('المصحف'), findsNothing);

    // the last section is out of sight at the start: the row is drawn along, and the chosen one is brought into view
    await tester.drag(find.text('التسميع والتلاوة'), const Offset(300, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تواصل معنا'));
    await tester.pumpAndSettle();
    expect(key('ct-form'), findsOneWidget);
    final window = tester.getRect(find.byType(SettingsSheet)), tab = tester.getRect(find.text('تواصل معنا'));
    expect(tab.left, greaterThanOrEqualTo(window.left));

    await tester.tap(key('set-close'));
    await tester.pumpAndSettle();
    reader(tester).setSettings(true);
    await tester.pumpAndSettle();
    expect(key('ct-form'), findsOneWidget);
    await tester.tap(find.text('المحتوى'));
    await tester.pumpAndSettle();
    expect(key('cx'), findsOneWidget);
  });

  testWidgets('a switch: the whole row turns it, it says «مفعّل» or «موقوف», and it is kept under the web app\'s key', (tester) async {
    await open(tester);
    expect(said(tester, 'st-book'), 'موقوف');
    await tester.ensureVisible(key('opt-book'));
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getRect(key('opt-book')).center); // the middle of the row, on neither name nor switch
    await tester.pumpAndSettle();
    expect(said(tester, 'st-book'), 'مفعّل');
    expect(await kept('book'), '1');
    expect(find.byWidgetPredicate((w) => w is Semantics && w.properties.label == 'شكل الكتاب' && w.properties.toggled == true), findsOneWidget);
    await press(tester, 'opt-book');
    expect(said(tester, 'st-book'), 'موقوف');
    expect(await kept('book'), '0');

    expect(said(tester, 'st-awake'), 'مفعّل'); // on until the reader turns it off, as in the web app
  });

  testWidgets('«i» shows a setting\'s explanation and hides it again, and is not a press on the row', (tester) async {
    await open(tester);
    const words = 'لا تنطفئ الشاشة ما دام التطبيق ظاهرًا أمامك. قد يزيد استهلاك البطارية.';
    expect(written(words), findsNothing);
    final before = tester.getSize(key('opt-awake')).height;
    expect(before, 52);
    await press(tester, 'i-awake');
    expect(written(words), findsOneWidget);
    expect(said(tester, 'st-awake'), 'مفعّل');
    expect(tester.getSize(key('opt-awake')).height, greaterThan(before));
    await tester.tap(written(words)); // a press on the explanation is not a press on the row either
    await tester.pumpAndSettle();
    expect(said(tester, 'st-awake'), 'مفعّل');
    await press(tester, 'i-awake');
    expect(written(words), findsNothing);
  });

  testWidgets('«التمييز في صفحة المصحف»: four switches, one at work at a time, each with a word of the mushaf; the names whole on a narrow phone', (tester) async {
    await loadFonts();
    await pumpApp(tester, page: 3, size: const Size(360, 800));
    reader(tester).setSettings(true);
    await tester.pumpAndSettle();
    await tester.tap(find.text(settingsTabNames[SettingsTab.look]!));
    await tester.pumpAndSettle();
    List<String> words() => [
      for (final k in ['gharib', 'mut', 'qir', 'tj']) said(tester, 'st-wm-$k'),
    ];
    expect(words(), ['مفعّل', 'موقوف', 'موقوف', 'موقوف']); // (the ghareeb until the reader chooses)
    expect(key('wm-on-gharib'), findsOneWidget); // the bar at the start of the one at work
    final card = tester.getRect(key('opt-wmark'));
    for (final n in ['الغريب', 'المتشابهات', 'القراءات', 'التجويد']) {
      final name = find.descendant(of: key('opt-wmark'), matching: find.text(n)), at = tester.getRect(name);
      expect(at.width, greaterThanOrEqualTo(tester.renderObject<RenderParagraph>(name).getMaxIntrinsicWidth(double.infinity) - .01), reason: '$n is whole');
      expect(at.left >= card.left && at.right <= card.right, isTrue);
    }
    expect(find.descendant(of: key('opt-wmark'), matching: find.byType(SvgPicture)), findsNWidgets(4));
    await press(tester, 'wm-mut');
    expect(await kept('wmark'), 'mut');
    expect(words(), ['موقوف', 'مفعّل', 'موقوف', 'موقوف']);
    expect(key('wm-book'), findsNothing);
    // the one at work turned off: the page is plain
    await press(tester, 'wm-mut');
    expect(await kept('wmark'), '');
    expect(words(), everyElement('موقوف'));
    expect(reader(tester).marks.isEmpty, isTrue);
  });

  testWidgets('a choice: the row shows what is chosen, a press opens the choices, and choosing keeps it and folds them away', (tester) async {
    await open(tester);
    expect(said(tester, 'v-touch'), 'بالآية');
    expect(key('seg-touch'), findsNothing);
    await choose(tester, 'touch', 'بالكلمة');
    expect(await kept('touch'), 'word');
    expect(said(tester, 'v-touch'), 'بالكلمة');
    expect(key('seg-touch'), findsOneWidget); // seen pressed for a moment
    await tester.pump(const Duration(milliseconds: 130));
    expect(key('seg-touch'), findsNothing);

    // a press on the row again opens the choices, and another puts them away
    await tester.tapAt(tester.getRect(key('opt-touch')).centerLeft + const Offset(40, 0));
    await tester.pumpAndSettle();
    expect(key('seg-touch'), findsOneWidget);
    await tester.tapAt(tester.getRect(key('opt-touch')).topLeft + const Offset(40, 20));
    await tester.pumpAndSettle();
    expect(key('seg-touch'), findsNothing);
  });

  testWidgets('the unit of touch chosen in the settings is the page\'s at once: a finger kept on a word opens the word', (tester) async {
    await open(tester);
    await choose(tester, 'touch', 'بالكلمة');
    await tester.pumpAndSettle();
    await tester.tap(key('set-close'));
    await tester.pumpAndSettle();
    final at = reader(tester).whereIs('2:7:2');
    final g = await tester.startGesture(at!);
    await tester.pump(const Duration(milliseconds: 470));
    expect(reader(tester).place?.word, '2:7:2');
    expect(reader(tester).level, Level.word);
    await g.up();
    await tester.pumpAndSettle();
  });

  testWidgets('touching by word brings the quick touch\'s rows; what it shows is kept as a list in the web app\'s order', (tester) async {
    await open(tester);
    expect(key('opt-wtapon'), findsNothing);
    await choose(tester, 'touch', 'بالكلمة');
    await tester.pumpAndSettle();
    expect(key('opt-wtapon'), findsOneWidget);
    expect(key('group-wtap'), findsOneWidget);
    await press(tester, 'wtap-sarf-word');
    expect(jsonDecode((await kept('wtap'))!), ['word-meanings', 'sarf-word']);
    await press(tester, 'wtap-irab-word');
    expect(jsonDecode((await kept('wtap'))!), ['word-meanings', 'irab-word', 'sarf-word']);
    await press(tester, 'wtap-word-meanings');
    expect(jsonDecode((await kept('wtap'))!), ['irab-word', 'sarf-word']);
    await press(tester, 'opt-wtapon');
    expect(await kept('wtapon'), '0');
    expect(key('group-wtap'), findsNothing);
  });

  testWidgets('«المظهر» chooses the day\'s colours, the night\'s or the device\'s own; the bar\'s button is seen in it', (tester) async {
    await open(tester, tab: SettingsTab.look);
    expect(said(tester, 'v-theme'), 'تلقائي');
    expect(tester.widget<ReaderScreen>(find.byType(ReaderScreen)).colors, MobinColors.light);
    await choose(tester, 'theme', 'ليلي');
    await tester.pumpAndSettle();
    expect(await kept('theme'), 'dark');
    expect(tester.widget<ReaderScreen>(find.byType(ReaderScreen)).colors, MobinColors.night);
    expect(said(tester, 'v-theme'), 'ليلي');

    tester.widget<ReaderScreen>(find.byType(ReaderScreen)).onTheme(); // the bar's button: the other of what is shown
    await tester.pumpAndSettle();
    expect(said(tester, 'v-theme'), 'نهاري');
    await choose(tester, 'theme', 'تلقائي');
    await tester.pumpAndSettle();
    expect(await kept('theme'), 'auto');
  });

  testWidgets('colouring the readings switches their service on again; its switch is off while its service is', (tester) async {
    await open(tester, tab: SettingsTab.look, more: {'iqra-hidden': '["qiraat-word","ghareeb"]', 'iqra-wmark': 'qir'});
    // (switched off since it was chosen: nothing is marked, and the switch says so)
    expect(said(tester, 'st-wm-qir'), 'موقوف');
    await press(tester, 'wm-qir');
    expect(said(tester, 'st-wm-qir'), 'مفعّل');
    // (the books of the ghareeb are hidden together: the newer one followed the first)
    expect(jsonDecode((await kept('hidden'))!), ['ghareeb', 'ghareeb-mukhtasar']);
    // another colouring leaves the services as they are; the ghareeb's brings back all its books
    await press(tester, 'wm-mut');
    expect(jsonDecode((await kept('hidden'))!), ['ghareeb', 'ghareeb-mukhtasar']);
    await press(tester, 'wm-gharib');
    expect(await kept('hidden'), '[]');
  });

  testWidgets('the words coloured: the older switches are read until the reader chooses; the subjects put the colouring aside', (tester) async {
    await open(tester, tab: SettingsTab.look, more: {'iqra-gharib': '0', 'iqra-mut': '1'});
    expect(said(tester, 'st-wm-mut'), 'مفعّل');
    await press(tester, 'wm-tj');
    expect(await kept('wmark'), 'tj');
    await press(tester, 'opt-topics');
    expect(await kept('topics'), '1');
    expect(await kept('wmark'), '');
    expect(said(tester, 'st-wm-tj'), 'موقوف');
  });

  testWidgets('with nothing kept, the words coloured are the gharib ones; the way to its books, where another is chosen', (tester) async {
    await open(tester, tab: SettingsTab.look);
    expect(said(tester, 'st-wm-gharib'), 'مفعّل');
    expect(sheet(tester).wordMark, 'gharib');
    final before = {...reader(tester).marks.words};
    expect(find.textContaining('الميسر في غريب القرآن', findRichText: true), findsOneWidget);
    await press(tester, 'wm-book');
    await tester.pumpAndSettle();
    expect(tester.widget<SettingsSheet>(find.byType(SettingsSheet)).tab, SettingsTab.content);
    expect(key('gh-books').hitTestable(), findsOneWidget);
    expect(find.text('المختار ✓'), findsOneWidget);
    await press(tester, 'gb-ghareeb-mukhtasar');
    await tester.pumpAndSettle();
    expect(await kept('gharibbook'), 'ghareeb-mukhtasar');
    expect(find.descendant(of: key('gb-ghareeb-mukhtasar'), matching: find.text('المختار ✓')), findsOneWidget);
    // the page wears the words of the other book at once
    expect(reader(tester).marks.words, isNot(before));
    expect(reader(tester).marks.words, containsAll(['2:7:1', '2:7:9', '2:14:8', '2:14:9', '2:14:10']));
    // one switch for all the books
    await press(tester, 'show-gharib');
    expect(jsonDecode((await kept('hidden'))!), ['ghareeb', 'ghareeb-mukhtasar']);
    expect(reader(tester).marks.isEmpty, isTrue);
  });

  testWidgets('the strict recitation hides the words: turning it on turns that on', (tester) async {
    await open(tester, tab: SettingsTab.recite, more: {'iqra-tshide': '0'});
    expect(said(tester, 'st-tshide'), 'موقوف');
    await press(tester, 'opt-tsstrict');
    expect(await kept('tsstrict'), '1');
    expect(await kept('tshide'), '1');
    expect(said(tester, 'st-tshide'), 'مفعّل');
    // Quran Lab's own choices of sharing: with no key in this build, the words under the button say so
    await press(tester, 'share-go');
    await tester.pump();
    expect(find.text('التسميع غير مفعّل في هذه النسخة.'), findsOneWidget);
  });

  testWidgets('«خيارات مشاركة التلاوة» opens the choices Quran Lab itself keeps, and says nothing when they opened', (tester) async {
    final ear = FakeEar();
    await open(tester, tab: SettingsTab.recite, ear: ear);
    await press(tester, 'share-go');
    await tester.pump();
    expect(ear.sharingOpened, 1);
    expect(find.text('جارٍ الاتصال بـ Quran Lab…'), findsNothing);
    expect(find.text('التسميع غير مفعّل في هذه النسخة.'), findsNothing);
  });

  testWidgets('the screen is kept lit from the start, and the switch lets it go dark', (tester) async {
    final asked = <bool>[];
    await open(tester, keepAwake: (on) async => asked.add(on));
    expect(asked, [true]);
    await press(tester, 'opt-awake');
    expect(await kept('awake'), '0');
    expect(asked.last, isFalse);
    await press(tester, 'opt-awake');
    expect(asked.last, isTrue);
  });

  testWidgets('a reader who turned the lit screen off is not asked for it at the start', (tester) async {
    final asked = <bool>[];
    await pumpApp(tester, page: 3, more: {'iqra-awake': '0'}, keepAwake: (on) async => asked.add(on));
    expect(asked, [false]);
  });

  testWidgets('«شكل الكتاب» shades the leaf toward the spine: the left of a right-hand page, the right of a left-hand one', (tester) async {
    await open(tester);
    expect(key('spine'), findsNothing);
    await press(tester, 'opt-book');
    await tester.tap(key('set-close'));
    await tester.pumpAndSettle();
    var r = tester.getRect(key('spine'));
    expect(r.left, 0); // page 3 is a right-hand page
    expect(r.width, closeTo(377 * .1, .01)); // (a tenth of the leaf, which stops 13 short of the screen's other edge)
    reader(tester).go(-1);
    await tester.pumpAndSettle();
    expect(reader(tester).page, 2);
    r = tester.getRect(key('spine'));
    expect(r.right, 390);
  });

  testWidgets('put away, the window stays as it was left: the choices open and the explanations shown', (tester) async {
    await open(tester);
    await press(tester, 'opt-mode');
    await press(tester, 'i-mushaf');
    await tester.tap(key('set-close'));
    await tester.pumpAndSettle();
    reader(tester).setSettings(true);
    await tester.pumpAndSettle();
    expect(key('seg-mode'), findsOneWidget);
    expect(find.textContaining('كلاهما مصحف المدينة'), findsOneWidget);
  });

  testWidgets('«؟» shows the section\'s round; where it has none, it says so', (tester) async {
    await open(tester);
    await tester.tap(key('set-help'));
    await tester.pumpAndSettle();
    expect(key('tour-box'), findsOneWidget);
    await tester.tap(key('tour-skip'));
    await tester.pumpAndSettle();
    final news = find.text(settingsTabNames[SettingsTab.news]!);
    await tester.ensureVisible(news);
    await tester.pumpAndSettle();
    await tester.tap(news);
    await tester.pumpAndSettle();
    await tester.tap(key('set-help'));
    await tester.pump();
    expect(reader(tester).toastNow, SettingsSheet.noTour);
    expect(find.text(SettingsSheet.noTour), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 4300));
    expect(find.text(SettingsSheet.noTour), findsNothing);
  });
}
