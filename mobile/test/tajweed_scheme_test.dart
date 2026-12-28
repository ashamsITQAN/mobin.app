// «طريقة تلوين التجويد» (Ahmad, 24 Dec 2026): besides the app's own colours, the ways printed tajweed mushafs colour,
// as quran.ws publishes them (the web app's tjScheme, tjData, tjPaintScheme and the scheme's part of tajweedCard).
// The fixtures are the site's own files for pages 1 and 3, made by scripts/tajweed.sh.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show CheckedState, Color;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/data/place.dart';
import 'package:mobin/data/tajweed.dart';
import 'package:mobin/mushaf/reader_screen.dart';
import 'package:mobin/settings/settings_sheet.dart';
import 'package:mobin/sheet/tajweed_card.dart';
import 'package:mobin/ui/exact_text.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

void main() {
  setUpAll(loadFonts);
  ReaderScreenState reader(WidgetTester tester) => tester.state<ReaderScreenState>(find.byType(ReaderScreen));
  Finder key(String k) => find.byKey(ValueKey(k));
  Future<String?> kept(String k) async => (await SharedPreferences.getInstance()).getString('iqra-$k');
  final schemes = TjScheme.list(jsonDecode(File('test/fixtures/site/data/tajweed-schemes.json').readAsStringSync()));
  final dar = schemes.firstWhere((s) => s.id == 'dar-al-maarifa');
  final page3 = jsonDecode(File('test/fixtures/site/content/tajweed-schemes/003.json').readAsStringSync()) as Map<String, dynamic>;

  Future<void> start(WidgetTester tester, {Map<String, Object> more = const {}}) async {
    await pumpApp(tester, page: 3, more: more);
    await tester.pump(const Duration(seconds: 10)); // the floating tools have stepped aside
    await tester.pumpAndSettle();
  }

  Future<void> press(WidgetTester tester, String k) async {
    await tester.ensureVisible(key(k));
    await tester.pumpAndSettle();
    await tester.tap(key(k));
    await tester.pumpAndSettle();
  }

  group('the ways as the site names them', () {
    test('the five of quran.ws, each with its classes and its legend', () {
      expect([for (final s in schemes) s.id], unorderedEquals(['dar-al-maarifa', 'dar-al-maarifa-tahfeez', 'lafz-e-noor', 'tajweed-quran-16-line', 'qurancom']));
      expect(dar.short, 'دار المعرفة');
      expect(dar.legend, hasLength(8));
      expect(dar.legend.last.label, 'قلقلة');
      expect(dar.classes[dar.legend.last.classes.first], '#12a8f0');
      for (final s in schemes) {
        expect(s.legend, isNotEmpty);
        expect([for (final l in s.legend) ...l.classes], everyElement(lessThan(s.classes.length)));
      }
    });

    test('a draw colours the characters first..last of its word in its class\'s paper colour', () {
      // «وَعَلَىٰٓ» 2:7:8 in Dar al-Maarifa's: characters 2..3 in class 18, character 6 in class 3
      expect(dar.letters(page3['dar-al-maarifa']['2:7:8'] as List), {2: dar.classes[18], 3: dar.classes[18], 6: dar.classes[3]});
      expect(
        dar.letters(const [
          [0, 1, 99],
        ]),
        isEmpty,
      ); // (a class the list does not have colours nothing)
    });

    test('the lines of a legend switched off are kept by way, by their names; their classes colour nothing', () {
      expect(dar.off('{}'), isEmpty);
      expect(dar.off('not json'), isEmpty);
      final kept = dar.withOff('{"qurancom":["الغنة"]}', {'قلقلة', 'مدّ حركتان', 'gone'});
      expect(jsonDecode(kept), {
        'qurancom': ['الغنة'],
        'dar-al-maarifa': ['مدّ حركتان', 'قلقلة'],
      });
      expect(dar.off(kept), {'مدّ حركتان', 'قلقلة'});
      expect(dar.hidden(dar.off(kept)), {3, 4, 6, 18});
      expect(dar.letters(page3['dar-al-maarifa']['2:7:8'] as List, hidden: dar.hidden({'قلقلة'})), {6: dar.classes[3]});
      expect(jsonDecode(dar.withOff(kept, {})), {
        'qurancom': ['الغنة'],
      });
    });

    test('a paper colour by day is itself; by night it is lightened until it can be read', () {
      expect(tjColor('#264f86', dark: false), const Color(0xFF264F86));
      final night = tjColor('#264f86', dark: true)!;
      expect(night, isNot(const Color(0xFF264F86)));
      expect(night.computeLuminance(), greaterThanOrEqualTo(.29));
      expect(tjColor('#e8b830', dark: true), const Color(0xFFE8B830)); // (light enough as it is)
      expect(tjColor('#nothex', dark: false), isNull);
      expect(tjColor('madd-tabee', dark: false), const Color(0xFF9A6B00)); // (a category's name still reads the app's own)
    });

    test('the lines of the legend that colour something on an ayah or a word', () {
      final rows = page3['dar-al-maarifa'] as Map<String, dynamic>;
      expect(
        [for (final l in dar.here(rows, '2:7', word: false)) l.label],
        ['مدّواجب ٤ أو ٥ حركات', 'مدّ ٢ أو ٤ أو ٦ جوازاً', 'مدّ حركتان', 'ادغام ، ومالا يُلفَظ', 'إخفاء، ومواقع الغُنَّة (حركتان)', 'قلقلة'],
      );
      expect([for (final l in dar.here(rows, '2:7:12', word: true)) l.label], ['مدّ ٢ أو ٤ أو ٦ جوازاً']);
      expect(dar.here(rows, '2:7:1', word: true), isEmpty);
    });

    test('the hukums of quran.ws\'s newer list: the old numbers kept, the new topic and categories coloured', () {
      final old = TajweedRules.parse(jsonDecode(File('test/fixtures/site/data/tajweed-rules.json').readAsStringSync()));
      final now = TajweedRules.parse(jsonDecode(File('test/fixtures/tajweed-0.5.0/tajweed-rules.json').readAsStringSync()));
      expect([for (final h in now.all.take(old.all.length)) h.id], [for (final h in old.all) h.id]);
      expect(now.all.length, old.all.length + 5);
      expect([for (final t in now.topics) t.id], contains('silent-letters'));
      expect(now.byCat.keys, containsAll(['mutaqaribain-sagheer', 'hamzat-al-wasl', 'laam-al-tarif', 'letters-written-not-pronounced']));
      // (coloured until the reader chooses: the new madd with the madds; the letters not said are not among them)
      expect(now.suggested.difference(old.suggested), {'madd-silah-kubra'});
    });
  });

  test('of two madds on a letter the natural one gives way (the app\'s own colours)', () {
    // (a note Ahmad received, 24 Dec 2026: madds lengthened for a hamz or a sukoon wore the natural madd's colour)
    final rules = TajweedRules.parse(jsonDecode(File('test/fixtures/site/data/tajweed-rules.json').readAsStringSync()));
    final n = {for (final (i, h) in rules.all.indexed) h.id: i};
    final chars = [
      [3, n['madd-tabee-kalimi'], n['madd-munfasil']],
      [5, n['madd-tabee-kalimi'], n['madd-arid-lissukoon']],
      [7, n['madd-tabee-kalimi']],
      [9, n['madd-tabee-kalimi'], n['qalqalah-sughra']],
    ];
    final all = {for (final h in rules.hukums) h.id};
    expect(rules.letters(chars, all), {3: 'madd-far-hamz', 5: 'madd-arid', 7: 'madd-tabee', 9: 'madd-tabee'});
    // (only what the reader chose colours: with the other madd not chosen, the natural one shows)
    expect(rules.letters(chars, {'madd-tabee-kalimi'}), {3: 'madd-tabee', 5: 'madd-tabee', 7: 'madd-tabee', 9: 'madd-tabee'});
  });

  group('on the page', () {
    testWidgets('a way chosen colours the letters that mushaf colours, whatever hukums were chosen', (tester) async {
      await start(tester, more: const {'iqra-wmark': 'tj', 'iqra-tjscheme': 'dar-al-maarifa', 'iqra-tjrules': '{}'});
      final marks = reader(tester).marks;
      expect(marks.kind, 'tj');
      expect(marks.letters['2:7:8'], {2: '#12a8f0', 3: '#12a8f0', 6: '#e8b830'});
      expect(marks.letters.length, (page3['dar-al-maarifa'] as Map).length);
    });

    testWidgets('a way the list no longer has leaves the app\'s own colours', (tester) async {
      await start(tester, more: const {'iqra-wmark': 'tj', 'iqra-tjscheme': 'gone'});
      expect(reader(tester).marks.letters['2:7:4'], {4: 'madd-tabee', 9: 'izhar-shafawi', 10: 'izhar-shafawi'});
    });
  });

  group('«طريقة تلوين التجويد» in the settings', () {
    Future<void> look(WidgetTester tester, {Map<String, Object> more = const {}}) async {
      await start(tester, more: more);
      reader(tester).setSettings(true);
      await tester.pumpAndSettle();
      await tester.tap(find.text(settingsTabNames[SettingsTab.look]!));
      await tester.pumpAndSettle();
    }

    bool on(WidgetTester tester, String k) => tester.getSemantics(key(k)).flagsCollection.isChecked == CheckedState.isTrue;

    testWidgets('it is there while the page is coloured by tajweed, and only then', (tester) async {
      await look(tester);
      expect(key('opt-tjscheme'), findsNothing);
      await press(tester, 'wm-tj');
      await tester.pumpAndSettle();
      expect(key('opt-tjscheme'), findsOneWidget);
      // the app's own colours until the reader chooses, with the hukums to choose under it; the ways folded to a row
      expect(find.descendant(of: key('tjs-open'), matching: find.text('ألوان مبين')), findsOneWidget);
      expect(key('tjs-qurancom'), findsNothing);
      await press(tester, 'tjs-open');
      expect(on(tester, 'tjs-'), isTrue);
      expect([for (final s in schemes) key('tjs-${s.id}').evaluate().length], everyElement(1));
      expect(key('tjs-legend'), findsNothing);
      expect(key('opt-tjrules'), findsOneWidget);
    });

    testWidgets('a way chosen: kept, the page follows at once, its legend is written out, and the hukums to choose leave', (tester) async {
      await look(tester, more: const {'iqra-wmark': 'tj'});
      await press(tester, 'tjs-open');
      await press(tester, 'tjs-dar-al-maarifa');
      expect(await kept('tjscheme'), 'dar-al-maarifa');
      expect(key('tjs-qurancom'), findsNothing); // (chosen, the ways fold away)
      expect(find.descendant(of: key('tjs-open'), matching: find.text(dar.short)), findsOneWidget);
      await press(tester, 'tjs-open');
      expect(on(tester, 'tjs-dar-al-maarifa'), isTrue);
      expect(on(tester, 'tjs-'), isFalse);
      expect(reader(tester).marks.letters['2:7:8'], {2: '#12a8f0', 3: '#12a8f0', 6: '#e8b830'});
      expect(key('opt-tjrules'), findsNothing);
      // every line of the legend by its name beside its colour (never the colour alone)
      expect(find.descendant(of: key('tjs-legend'), matching: find.text(dar.name)), findsOneWidget);
      for (final l in dar.legend) {
        expect(
          find.descendant(of: key('tjs-legend'), matching: find.text(l.label)),
          findsOneWidget,
          reason: l.label,
        );
      }
      expect(find.textContaining('كما هو مطبوع فيه'), findsOneWidget);

      await press(tester, 'tjs-');
      expect(await kept('tjscheme'), '');
      expect(key('tjs-legend'), findsNothing);
      expect(key('opt-tjrules'), findsOneWidget);
      expect(reader(tester).marks.letters['2:7:4'], {4: 'madd-tabee', 9: 'izhar-shafawi', 10: 'izhar-shafawi'});
    });

    testWidgets('a colour of the way is switched off and on: kept by way, and the page wears only what is left on', (tester) async {
      await look(tester, more: const {'iqra-wmark': 'tj', 'iqra-tjscheme': 'dar-al-maarifa'});
      expect(find.byWidgetPredicate((w) => w is ExactText && w.text == 'اختر ما يُلوَّن من ألوان هذه الطريقة، أو لونًا واحدًا كالقلقلة لتتدرّب على تتبّعه.'), findsOneWidget);
      expect([for (final (n, _) in dar.legend.indexed) on(tester, 'tjs-l-$n')], everyElement(isTrue));
      // «قلقلة» alone, to follow it: nothing, then that one
      await press(tester, 'tjs-none');
      expect(jsonDecode((await kept('tjsoff'))!), {
        'dar-al-maarifa': [for (final l in dar.legend) l.label],
      });
      expect(reader(tester).marks.letters, isEmpty);
      await press(tester, 'tjs-l-${dar.legend.length - 1}');
      expect(on(tester, 'tjs-l-${dar.legend.length - 1}'), isTrue);
      expect(on(tester, 'tjs-l-0'), isFalse);
      // «وَعَلَىٰٓ» 2:7:8: its qalqalah keeps its colour, its madd is ink again
      expect(reader(tester).marks.letters['2:7:8'], {2: '#12a8f0', 3: '#12a8f0'});
      expect(reader(tester).marks.letters.values.expand((w) => w.values).toSet(), {'#12a8f0'});
      // another way is as it was, and this one's choice is found again
      await press(tester, 'tjs-open');
      await press(tester, 'tjs-qurancom');
      expect(reader(tester).marks.letters.values.expand((w) => w.values).toSet().length, greaterThan(3));
      await press(tester, 'tjs-open');
      await press(tester, 'tjs-dar-al-maarifa');
      expect(reader(tester).marks.letters.values.expand((w) => w.values).toSet(), {'#12a8f0'});
      await press(tester, 'tjs-all');
      expect(await kept('tjsoff'), '{}');
      expect(reader(tester).marks.letters['2:7:8'], {2: '#12a8f0', 3: '#12a8f0', 6: '#e8b830'});
    });

    testWidgets('a legend printed in another language, and one that is not printed, say so', (tester) async {
      await look(tester, more: const {'iqra-wmark': 'tj', 'iqra-tjscheme': 'lafz-e-noor'});
      expect(find.textContaining('دليله المطبوع بغير العربية'), findsOneWidget);
      await press(tester, 'tjs-open');
      await press(tester, 'tjs-qurancom');
      expect(find.textContaining('لا دليل مطبوع له'), findsOneWidget);
    });

    testWidgets('the list of ways that cannot be read: the app\'s own colours stay, and it is said', (tester) async {
      await pumpApp(
        tester,
        page: 3,
        more: const {'iqra-wmark': 'tj'},
        content: fixtureContent(down: {'data/tajweed-schemes.json'}),
      );
      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();
      reader(tester).setSettings(true);
      await tester.pumpAndSettle();
      await tester.tap(find.text(settingsTabNames[SettingsTab.look]!));
      await tester.pumpAndSettle();
      await press(tester, 'tjs-open');
      expect(find.text('تعذّر تحميل طرق التلوين الأخرى.'), findsOneWidget);
      expect(key('opt-tjrules'), findsOneWidget);
    });
  });

  group('«ألوان التجويد» in the place\'s window, with a way chosen', () {
    const ayah = Place(page: 3, surah: 2, ayah: '2:7');
    Future<void> colours(WidgetTester tester, {Map<String, Object> more = const {}}) async {
      await start(tester, more: more);
      reader(tester).open(ayah, Level.ayah);
      await tester.pumpAndSettle();
      await press(tester, 'tab-tajweed');
      await press(tester, 'sub-tajweed-colors');
    }

    testWidgets('first the mushaf\'s own legend for the ayah, then every hukum by its name', (tester) async {
      await colours(tester, more: const {'iqra-wmark': 'tj', 'iqra-tjscheme': 'dar-al-maarifa'});
      final card = tester.widget<TajweedCard>(find.byType(TajweedCard));
      expect(card.scheme?.id, 'dar-al-maarifa');
      expect([for (final l in card.schemeLines) l.label], contains('قلقلة'));
      expect(find.text(TajweedCard.schemeHeading(false, 'دار المعرفة')), findsOneWidget);
      expect(find.text(TajweedCard.allHeading(false)), findsOneWidget);
      expect(find.text(TajweedCard.heading(false)), findsNothing);
      expect(find.text('قلقلة'), findsOneWidget);
      expect(find.text('القلقلة الصغرى'), findsOneWidget);
      expect(find.textContaining('الآن)'), findsNothing); // (the hukums are only named: the page wears the print's colours)
      expect(find.text(TajweedCard.schemeNote(dar.name)), findsOneWidget);
      expect(card.lines, hasLength(10));
      expect(key('tj-sw-madd-tabee'), findsNothing);
      expect(key('tj-sw-#12a8f0'), findsOneWidget);
    });

    testWidgets('a colour of the way that is switched off says so beside its name', (tester) async {
      await colours(tester, more: const {'iqra-wmark': 'tj', 'iqra-tjscheme': 'dar-al-maarifa', 'iqra-tjsoff': '{"dar-al-maarifa":["قلقلة"]}'});
      final card = tester.widget<TajweedCard>(find.byType(TajweedCard));
      expect(card.schemeOff, {'قلقلة'});
      expect(find.text('قلقلة${TajweedCard.notNow}'), findsOneWidget);
    });

    testWidgets('«اختيار طريقة التلوين» opens the settings at the ways', (tester) async {
      await colours(tester, more: const {'iqra-wmark': 'tj', 'iqra-tjscheme': 'dar-al-maarifa'});
      expect(find.text(TajweedCard.chooseWay), findsOneWidget);
      await press(tester, 'tj-rules');
      await tester.pumpAndSettle();
      expect(reader(tester).place, isNull);
      final card = key('opt-tjscheme'), body = find.ancestor(of: card, matching: find.byType(Scrollable)).first;
      expect(card.hitTestable(), findsOneWidget);
      expect(tester.getRect(card).top, moreOrLessEquals(tester.getRect(body).top, epsilon: .5));
    });

    testWidgets('a way\'s page file that cannot be read leaves the hukums as with the app\'s colours', (tester) async {
      await pumpApp(
        tester,
        page: 3,
        more: const {'iqra-wmark': 'tj', 'iqra-tjscheme': 'dar-al-maarifa'},
        content: fixtureContent(down: {'content/tajweed-schemes/003.json'}),
      );
      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();
      reader(tester).open(ayah, Level.ayah);
      await tester.pumpAndSettle();
      await press(tester, 'tab-tajweed');
      await press(tester, 'sub-tajweed-colors');
      expect(tester.widget<TajweedCard>(find.byType(TajweedCard)).scheme, isNull);
      expect(find.text(TajweedCard.heading(false)), findsOneWidget);
    });
  });
}
