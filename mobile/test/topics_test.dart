// «التفصيل الموضوعي»: the subjects of the thematic division shaded on the page, named in an ayah's window and listed
// for the page (the web app's markTopics, topicsCard and the head of paintSheet, read off mobin.app on 18 Dec 2026).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/data/topics.dart';
import 'package:mobin/mushaf/reader_screen.dart';
import 'package:mobin/settings/settings_sheet.dart';
import 'package:mobin/sheet/content_card.dart';
import 'package:mobin/sheet/place_sheet.dart';
import 'package:mobin/sheet/topics_card.dart';
import 'package:mobin/ui/exact_text.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

void main() {
  setUpAll(loadFonts);
  ReaderScreenState reader(WidgetTester tester) => tester.state<ReaderScreenState>(find.byType(ReaderScreen));
  PlaceSheetState sheet(WidgetTester tester) => tester.state<PlaceSheetState>(find.byType(PlaceSheet));
  Finder key(String k) => find.byKey(ValueKey(k));
  Future<String?> kept(String k) async => (await SharedPreferences.getInstance()).getString('iqra-$k');
  Finder written(String words) => find.byWidgetPredicate((w) => w is ExactText && w.text == words);
  final topics = Topics.parse(jsonDecode(File('../public/data/topics.json').readAsStringSync()));
  const on = {'iqra-wmark': '', 'iqra-topics': '1'};
  const ayah = Place(page: 3, surah: 2, ayah: '2:7');

  Future<void> start(WidgetTester tester, {int page = 3, Map<String, Object> more = const {}, Set<String> down = const {}}) async {
    await pumpApp(
      tester,
      page: page,
      more: more,
      content: fixtureContent(down: down),
    );
    await tester.pump(const Duration(seconds: 10)); // the floating tools have stepped aside
    await tester.pumpAndSettle();
  }

  Future<void> press(WidgetTester tester, String k) async {
    await tester.ensureVisible(key(k));
    await tester.pumpAndSettle();
    await tester.tap(key(k));
    await tester.pumpAndSettle();
  }

  group('the division as the site gives it', () {
    test('every surah has its subjects, in the order of its ayat', () {
      expect(topics.by, hasLength(114));
      final t = topics.of(2, 7)!;
      expect((t.index, t.from, t.to, t.title, t.proposed), (1, 6, 7, 'حال الكافرين المصرّين على الكفر', true));
      expect(t.odd, isTrue); // the second of the two colours
      expect(t.range, 'الآيات ٦–٧');
      expect(topics.of(2, 8)!.odd, isFalse);
      expect(topics.ofKey('2:20')!.title, 'صفات المنافقين وأمثالهم');
      expect(topics.of(1, 1), isNull); // (the basmalah of al-Fatihah is outside the subjects)
      expect(topics.starts, containsAll(['2:6:1', '2:8:1', '1:2:1']));
    });
  });

  group('on the page', () {
    testWidgets('nothing is shaded until the reader turns the division on', (tester) async {
      await start(tester);
      expect(reader(tester).ground.topics, isNull);
      expect(reader(tester).lit.ground.isEmpty, isTrue);
    });

    testWidgets('turned on, the page wears the subjects at the strength chosen', (tester) async {
      await start(tester, more: on);
      final g = reader(tester).lit.ground;
      expect(g.topics!.ofKey('2:7')!.title, 'حال الكافرين المصرّين على الكفر');
      expect(g.strength, .32);
    });

    for (final (tpi, strength) in [('1', .16), ('2', .32), ('3', .52)]) {
      testWidgets('«وضوح ألوان التفصيل الموضوعي» $tpi', (tester) async {
        await start(tester, more: {...on, 'iqra-tpi': tpi});
        expect(reader(tester).ground.strength, strength);
      });
    }

    testWidgets('the switch in the settings shades the page at once, and the words coloured step aside', (tester) async {
      await start(tester, more: const {'iqra-wmark': 'mut'});
      reader(tester).setSettings(true);
      await tester.pumpAndSettle();
      await tester.tap(find.text(settingsTabNames[SettingsTab.look]!));
      await tester.pumpAndSettle();
      await press(tester, 'opt-topics');
      expect(await kept('topics'), '1');
      expect(await kept('wmark'), ''); // (as the web app: the subjects' shading takes the page)
      expect(reader(tester).ground.topics, isNotNull);
      expect(reader(tester).marks.isEmpty, isTrue);
      // the strength chosen acts at once too
      await press(tester, 'opt-tpi');
      await tester.tap(find.descendant(of: key('seg-tpi'), matching: find.text('قوي')));
      await tester.pumpAndSettle();
      expect(reader(tester).ground.strength, .52);
      await press(tester, 'opt-topics');
      expect(reader(tester).ground.topics, isNull);
    });

    testWidgets('the division cannot be read: the page is plain, and it is asked for again with the next page', (tester) async {
      final asked = <String>[];
      await pumpApp(
        tester,
        page: 2,
        more: on,
        content: fixtureContent(asked: asked, down: const {'data/topics.json'}),
      );
      await tester.pumpAndSettle();
      expect(reader(tester).ground.topics, isNull);
      final before = asked.where((p) => p == 'data/topics.json').length;
      reader(tester).go(1); // (the turn is carried by the frames that follow)
      await tester.pumpAndSettle();
      expect(asked.where((p) => p == 'data/topics.json').length, greaterThan(before));
    });
  });

  group('in the window', () {
    testWidgets('an ayah names its subject under its name while the page is shaded by subjects', (tester) async {
      await start(tester, more: on);
      reader(tester).open(ayah, Level.ayah);
      await tester.pumpAndSettle();
      expect(written('الصفحة ٣ · الموضوع: حال الكافرين المصرّين على الكفر (الآيات ٦–٧)'), findsOneWidget);
      // and the next ayah names its own
      await press(tester, 'nav-next');
      expect(written('الصفحة ٣ · الموضوع: صفات المنافقين وأمثالهم (الآيات ٨–٢٠)'), findsOneWidget);
    });

    testWidgets('and only the page when it is not', (tester) async {
      await start(tester);
      reader(tester).open(ayah, Level.ayah);
      await tester.pumpAndSettle();
      expect(written('الصفحة ٣'), findsOneWidget);
    });

    testWidgets('the page lists its subjects, shaded or not: where each is, and whether it runs beyond the page', (tester) async {
      await start(tester);
      reader(tester).open(ayah, Level.page);
      await tester.pumpAndSettle();
      expect(sheet(tester).tabOpen, 'موضوعات الصفحة');
      final card = tester.widget<ContentCard>(find.byType(ContentCard)).body as CardTopics;
      expect(
        [for (final r in card.rows) (r.title, r.where, r.odd)],
        [('حال الكافرين المصرّين على الكفر', 'سورة البقرة · الآيات ٦–٧', true), ('صفات المنافقين وأمثالهم', 'سورة البقرة · الآيات ٨–٢٠ · يمتد بعد هذه الصفحة', false)],
      );
      expect(card.proposed, isTrue);
      expect(written(TopicsCard.awaiting), findsOneWidget);
      // (the subject's own ayat on this page, no further)
      expect(card.rows[1].ayat, {for (var a = 8; a <= 16; a++) '2:$a'});
    });

    testWidgets('a page on which a subject began before it', (tester) async {
      await start(tester, page: 2);
      reader(tester).open(const Place(page: 2, surah: 2, ayah: '2:3'), Level.page);
      await tester.pumpAndSettle();
      final card = tester.widget<ContentCard>(find.byType(ContentCard)).body as CardTopics;
      expect([for (final r in card.rows) r.where], ['سورة البقرة · الآيات ٢–٥']);
      expect(card.rows.single.ayat, {'2:2', '2:3', '2:4', '2:5'});
    });

    testWidgets('a touch on a subject closes the window and shades its ayat on the page, until the reader does something else', (tester) async {
      await start(tester);
      reader(tester).open(ayah, Level.page);
      await tester.pumpAndSettle();
      await press(tester, 'topic-0');
      expect(reader(tester).place, isNull);
      expect(reader(tester).lit.ayahs, {'2:6', '2:7'});
      reader(tester).open(ayah, Level.ayah);
      await tester.pumpAndSettle();
      expect(reader(tester).lit.ayahs, {'2:7'});
    });

    testWidgets('the division cannot be read: the card says so', (tester) async {
      await start(tester, down: const {'data/topics.json'});
      reader(tester).open(ayah, Level.page);
      await tester.pumpAndSettle();
      await press(tester, 'tab-page-topics');
      expect((tester.widget<ContentCard>(find.byType(ContentCard)).body as CardWord).words, TopicsCard.failed);
    });
  });
}
