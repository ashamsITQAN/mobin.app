// «تمييز الكلمات في صفحة المصحف»: the words the page colours (the ghareeb, the recurring phrases, the words the
// readers differ on, the hukums of tajweed), what a press on a coloured word opens, the hukums chosen in the
// settings, and the names of the colours in the place's window. (The web app's markGharib, markMut, markQir,
// markTajweed, tjPaintTree and tajweedCard, read off mobin.app on 18 Dec 2026.)
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show CheckedState;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/data/tajweed.dart';
import 'package:mobin/mushaf/reader_screen.dart';
import 'package:mobin/settings/settings_sheet.dart';
import 'package:mobin/sheet/content_card.dart';
import 'package:mobin/sheet/mut_card.dart';
import 'package:mobin/sheet/place_sheet.dart';
import 'package:mobin/sheet/tajweed_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

void main() {
  setUpAll(loadFonts);
  ReaderScreenState reader(WidgetTester tester) => tester.state<ReaderScreenState>(find.byType(ReaderScreen));
  PlaceSheetState sheet(WidgetTester tester) => tester.state<PlaceSheetState>(find.byType(PlaceSheet));
  Finder key(String k) => find.byKey(ValueKey(k));
  Future<String?> kept(String k) async => (await SharedPreferences.getInstance()).getString('iqra-$k');
  final rules = TajweedRules.parse(jsonDecode(File('test/fixtures/site/data/tajweed-rules.json').readAsStringSync()));
  final page3 = jsonDecode(File('test/fixtures/site/content/tajweed/003.json').readAsStringSync()) as Map<String, dynamic>;

  Future<void> start(WidgetTester tester, {Map<String, Object> more = const {}, bool whole = false}) async {
    await pumpApp(tester, page: 3, more: more, ayat: whole ? wholeAyat() : null);
    await tester.pump(const Duration(seconds: 10)); // the floating tools have stepped aside
    await tester.pumpAndSettle();
  }

  /// A finger kept on a word until its window opens.
  Future<void> hold(WidgetTester tester, String word) async {
    final at = reader(tester).whereIs(word);
    expect(at, isNotNull, reason: '$word is on the page');
    final g = await tester.startGesture(at!);
    await tester.pump(const Duration(milliseconds: 460));
    await g.up();
    await tester.pumpAndSettle();
  }

  Future<void> press(WidgetTester tester, String k) async {
    await tester.ensureVisible(key(k));
    await tester.pumpAndSettle();
    await tester.tap(key(k));
    await tester.pumpAndSettle();
  }

  group('the hukums of tajweed as the site names them', () {
    test('the categories that have a colour, their hukums, and the ones suggested', () {
      expect(rules.cats, hasLength(26));
      expect(rules.hukums, hasLength(59));
      expect([for (final t in rules.topics) t.name], ['المد', 'القلقلة', 'النون والتنوين', 'الميم الساكنة', 'المشددتان', 'علاقات الحروف', 'التفخيم والترقيق']);
      expect([for (final h in rules.ofTopic('qalqalah')) h.id], ['qalqalah-sughra', 'qalqalah-mutatarrifa', 'qalqalah-kubra']);
      // «المقترح»: all but the relations of letters and the heavy and light
      expect(rules.suggested, hasLength(59 - 4 - 18));
      expect(rules.suggested, isNot(contains('raa-tafkheem')));
      expect(rules.suggested, contains('madd-arid-lissukoon'));
    });

    test('the reader\'s choice is kept as the web app keeps it, and nothing kept means the suggested', () {
      expect(rules.chosen('null'), rules.suggested);
      expect(rules.chosen('not json'), rules.suggested);
      expect(rules.chosen('{}'), isEmpty);
      expect(rules.chosen('{"qalqalah-kubra":1,"raa-tarqeeq":0}'), {'qalqalah-kubra'});
      expect(jsonDecode(TajweedRules.keep({'qalqalah-kubra', 'noon-mushaddadah'})), {'qalqalah-kubra': 1, 'noon-mushaddadah': 1});
      expect(rules.chosen(TajweedRules.keep(rules.suggested)), rules.suggested);
    });

    test('a character under several hukums takes the colour of the topic that comes first, among those chosen', () {
      // «خَتَمَ ٱللَّهُ»'s word 4: a light lam of the Name (not suggested), a madd, an izhar of the meem with a heavy rank
      final chars = page3['2:7:4'] as List;
      expect(rules.letters(chars, rules.suggested), {4: 'madd-tabee', 9: 'izhar-shafawi', 10: 'izhar-shafawi'});
      final all = {for (final h in rules.hukums) h.id};
      expect(rules.letters(chars, all), {0: 'tafkheem-ranks', 1: 'tafkheem-ranks', 4: 'madd-tabee', 9: 'izhar-shafawi', 10: 'izhar-shafawi'});
      expect(rules.letters(chars, {'tafkheem-rank-3-jazari'}), {0: 'tafkheem-ranks', 1: 'tafkheem-ranks'});
      expect(rules.letters(chars, const {}), isEmpty);
    });

    test('the categories found on an ayah and on a word, in the order of their topics', () {
      final ayah = rules.here(page3, '2:7', word: false, chosen: rules.suggested);
      expect(
        [for (final l in ayah) l.name],
        ['المدالطبيعي', 'المد العارض للسكون', 'مراتب القلقلة', 'الإظهار الحلقي', 'الإدغام بغنة', 'الإدغام الناقص', 'الإظهار الشفوي', 'المتماثلين الصغير', 'مراتب التفخيم', 'أحكام الراء'],
      );
      expect([for (final l in ayah) l.on], [true, true, true, true, true, true, true, false, false, false]);
      expect(ayah[0].kinds, 'المد الطبيعي الكلمي');
      expect(ayah[1].kinds, isEmpty); // (its one hukum bears the category's own name)
      expect(ayah[7].kinds, 'الإدغام الكامل، الإظهار');
      expect(ayah[9].kinds, 'ترقيق الراء');
      // the ayah 2:7 only: not 2:70's words
      expect(rules.here({'2:70:1': page3['2:7:2']}, '2:7', word: false, chosen: rules.suggested), isEmpty);

      final word = rules.here(page3, '2:7:3', word: true, chosen: rules.suggested);
      expect([for (final l in word) (l.name, l.kinds, l.on)], [('المدالطبيعي', 'المد الطبيعي الكلمي', true)]);
      expect(rules.here(page3, '2:7:3', word: true, chosen: const {}).single.on, isFalse);
    });
  });

  group('the page\'s colours', () {
    // one kind at a time, as «تمييز الكلمات» says; nothing when it says «بلا»
    testWidgets('until the reader chooses: the ghareeb', (tester) async {
      await start(tester);
      expect(reader(tester).marks.kind, 'gharib');
      expect(reader(tester).marks.words, containsAll(['2:7:1', '2:7:9']));
    });

    testWidgets('the phrases that recur', (tester) async {
      await start(tester, more: const {'iqra-wmark': 'mut'});
      expect(reader(tester).marks.kind, 'mut');
      expect(reader(tester).marks.words.where((w) => w.startsWith('2:7:')), unorderedEquals(['2:7:10', '2:7:11', '2:7:12']));
    });

    testWidgets('the words the readers differ on', (tester) async {
      await start(tester, more: const {'iqra-wmark': 'qir'});
      expect(reader(tester).marks.kind, 'qir');
      expect(reader(tester).marks.words.where((w) => w.startsWith('2:7:')), unorderedEquals(['2:7:8', '2:7:9']));
      expect(reader(tester).marks.words, containsAll(['2:6:4', '2:6:5', '2:6:6', '2:6:11', '2:10:12']));
    });

    testWidgets('the hukums of tajweed, letter by letter', (tester) async {
      await start(tester, more: const {'iqra-wmark': 'tj'});
      expect(reader(tester).marks.kind, 'tj');
      expect(reader(tester).marks.words, isEmpty); // (letters, not whole words)
      expect(reader(tester).marks.letters['2:7:4'], {4: 'madd-tabee', 9: 'izhar-shafawi', 10: 'izhar-shafawi'});
      expect(reader(tester).lit.marks, same(reader(tester).marks));
    });

    testWidgets('the colours of the pages beside are read ahead, so a turned page comes with them', (tester) async {
      await start(tester, more: const {'iqra-wmark': 'tj'});
      expect(reader(tester).marksOf(1).kind, 'tj'); // (two pages back; the fixtures hold pages 1 and 3)
      expect(reader(tester).marksOf(1).letters, isNotEmpty);
    });

    testWidgets('«بلا»', (tester) async {
      await start(tester, more: const {'iqra-wmark': ''});
      expect(reader(tester).marks.isEmpty, isTrue);
    });

    for (final (kept, kind) in [
      ({'iqra-qir': '1'}, 'qir'),
      ({'iqra-gharib': '0', 'iqra-mut': '1'}, 'mut'),
      ({'iqra-gharib': '0'}, ''),
    ]) {
      testWidgets('the older switches are read when «تمييز الكلمات» was never chosen: $kept', (tester) async {
        await start(tester, more: kept);
        expect(reader(tester).marks.kind, kind);
      });
    }

    testWidgets('tajweed colours only the hukums the reader chose', (tester) async {
      await start(
        tester,
        more: {
          'iqra-wmark': 'tj',
          'iqra-tjrules': TajweedRules.keep({'qalqalah-sughra'}),
        },
      );
      final letters = reader(tester).marks.letters;
      expect(letters.values.expand((m) => m.values).toSet(), {'qalqalah-ranks'});
      expect(letters['2:7:8'], {2: 'qalqalah-ranks', 3: 'qalqalah-ranks'});
      expect(letters.containsKey('2:7:4'), isFalse);
    });

    testWidgets('and nothing when none is chosen', (tester) async {
      await start(tester, more: const {'iqra-wmark': 'tj', 'iqra-tjrules': '{}'});
      expect(reader(tester).marks.letters, isEmpty);
    });

    testWidgets('a service hidden in the settings colours nothing', (tester) async {
      await start(tester, more: const {'iqra-wmark': 'qir', 'iqra-hidden': '["qiraat-word"]'});
      expect(reader(tester).marks.words, isEmpty);
    });
  });

  group('a press on a coloured word opens what its colour stands for', () {
    testWidgets('a word the readers differ on opens by itself on its readings, though the touch takes ayat', (tester) async {
      await start(tester, more: const {'iqra-wmark': 'qir'});
      await hold(tester, '2:7:8');
      expect(reader(tester).level, Level.word);
      expect(reader(tester).place?.word, '2:7:8');
      expect(sheet(tester).shown?.id, 'qiraat-word');
      expect(reader(tester).lit.word, '2:7:8'); // the word shaded, not its ayah
      expect(reader(tester).lit.ayahs, isEmpty);
      await press(tester, 'sheet-close');

      // a word of the same ayah they do not differ on opens the ayah, as ever
      await hold(tester, '2:7:2');
      expect(reader(tester).level, Level.ayah);
      expect(reader(tester).place?.word, isNull);
    });

    testWidgets('a word of a recurring phrase opens its ayah on «المتشابهات», its own phrases first', (tester) async {
      await start(tester, more: const {'iqra-wmark': 'mut', 'iqra-touch': 'word'}, whole: true);
      await hold(tester, '2:7:11');
      expect(reader(tester).level, Level.ayah); // though the touch takes words
      expect(reader(tester).place?.ayah, '2:7');
      expect(reader(tester).mutFocus, '2:7:11');
      expect(sheet(tester).shown?.id, 'mutashabihat');
      expect(find.byType(MutList), findsOneWidget);
      expect(reader(tester).lit.ayahs, {'2:7'});
      await press(tester, 'sheet-close');

      // a word outside every phrase opens by itself, as the touch says
      await hold(tester, '2:7:2');
      expect(reader(tester).level, Level.word);
    });

    testWidgets('a word of the ghareeb opens its ayah on «الغريب», whatever was open last', (tester) async {
      await start(tester, more: const {'iqra-touch': 'word'});
      await hold(tester, '2:7:2'); // (not of the ghareeb: the word's own window)
      expect(reader(tester).level, Level.word);
      await press(tester, 'sheet-close');
      reader(tester).open(const Place(page: 3, surah: 2, ayah: '2:7'), Level.ayah);
      await tester.pumpAndSettle();
      await press(tester, 'tab-mutashabihat');
      await press(tester, 'sheet-close');

      await hold(tester, '2:7:1');
      expect(reader(tester).level, Level.ayah);
      expect(sheet(tester).shown?.id, reader(tester).widget.projects.gharib()!.id);
    });
  });

  group('«أحكام التجويد الملوّنة» in the settings', () {
    final card = key('opt-tjrules');
    Future<void> look(WidgetTester tester, {Map<String, Object> more = const {}}) async {
      await start(tester, more: more);
      reader(tester).setSettings(true);
      await tester.pumpAndSettle();
      await tester.tap(find.text(settingsTabNames[SettingsTab.look]!));
      await tester.pumpAndSettle();
    }

    CheckedState box(WidgetTester tester, String k) => tester.getSemantics(key(k)).flagsCollection.isChecked;
    Set<String> chosen(String? kept) => rules.chosen(kept ?? 'null');

    testWidgets('it is there while the page is coloured by tajweed, and only then', (tester) async {
      await look(tester);
      expect(card, findsNothing);
      await press(tester, 'wm-tj');
      await tester.pumpAndSettle();
      expect(await kept('wmark'), 'tj');
      expect(card, findsOneWidget);
      expect(reader(tester).marks.kind, 'tj');
      expect(find.text('الأحكام الملوّنة'), findsOneWidget);
      // folded to its row, which says what is chosen
      expect(find.descendant(of: card, matching: find.text('المقترح')), findsOneWidget);
      expect(key('tj-topic-madd'), findsNothing);
      await press(tester, 'tj-open');
      // the seven topics, closed; nothing chosen yet means the suggested
      expect([for (final t in rules.topics) key('tj-topic-${t.id}').evaluate().length], everyElement(1));
      expect(key('tj-c-madd-tabee'), findsNothing);
      expect(await kept('tjrules'), isNull);
    });

    testWidgets('the three buttons: the suggested, all, none; the page follows at once', (tester) async {
      await look(tester, more: const {'iqra-wmark': 'tj'});
      await press(tester, 'tj-open');
      await press(tester, 'tj-none');
      expect(await kept('tjrules'), '{}');
      expect(find.descendant(of: key('tj-open'), matching: find.text('لا شيء')), findsOneWidget);
      expect(reader(tester).marks.letters, isEmpty);
      await press(tester, 'tj-all');
      expect(chosen(await kept('tjrules')), {for (final h in rules.hukums) h.id});
      expect(reader(tester).marks.letters['2:7:4']!.keys, containsAll([0, 1])); // the heavy rank, now coloured too
      await press(tester, 'tj-def');
      expect(chosen(await kept('tjrules')), rules.suggested);
      expect(reader(tester).marks.letters['2:7:4']!.keys, isNot(contains(0)));
    });

    testWidgets('a topic\'s box chooses all of it, a category\'s box its kinds, a kind by itself; a box partly chosen says so', (tester) async {
      await look(tester, more: const {'iqra-wmark': 'tj', 'iqra-tjrules': '{}'});
      await press(tester, 'tj-open');
      // the topic's row opens it; its box chooses it
      await press(tester, 'tj-topic-madd');
      expect(key('tj-c-madd-tabee'), findsOneWidget);
      expect(key('tj-h-madd-iwad'), findsNothing);
      await press(tester, 'tj-t-madd');
      expect(chosen(await kept('tjrules')), {for (final h in rules.ofTopic('madd')) h.id});
      expect(key('tj-c-madd-tabee'), findsOneWidget); // (the box did not close the topic)

      // a category of several kinds shows them under «أنواعه»; one of one kind has no such button
      expect(key('tj-more-madd-arid'), findsNothing);
      await press(tester, 'tj-more-madd-tabee');
      expect(key('tj-h-madd-iwad'), findsOneWidget);
      await press(tester, 'tj-h-madd-iwad');
      expect(chosen(await kept('tjrules')), isNot(contains('madd-iwad')));
      expect(chosen(await kept('tjrules')), contains('seven-alefs'));
      expect(box(tester, 'tj-c-madd-tabee'), CheckedState.mixed);
      expect(box(tester, 'tj-t-madd'), CheckedState.mixed);
      expect(box(tester, 'tj-h-madd-iwad'), CheckedState.isFalse);
      expect(box(tester, 'tj-h-seven-alefs'), CheckedState.isTrue);
      // a press on a box partly full fills it; on a full one empties it
      await press(tester, 'tj-c-madd-tabee');
      expect(chosen(await kept('tjrules')), contains('madd-iwad'));
      await press(tester, 'tj-c-madd-tabee');
      expect(chosen(await kept('tjrules')).intersection({for (final h in rules.of(rules.byCat['madd-tabee']!)) h.id}), isEmpty);
      await press(tester, 'tj-more-madd-tabee');
      expect(key('tj-h-madd-iwad'), findsNothing);
    });

    testWidgets('its explanation opens under its name', (tester) async {
      await look(tester, more: const {'iqra-wmark': 'tj'});
      final words = find.byWidgetPredicate((w) => w.runtimeType.toString() == 'ExactText' && (w as dynamic).text.toString().startsWith('اختر ما يُلوَّن من الأحكام'));
      expect(words, findsNothing);
      await press(tester, 'i-tjrules');
      expect(words, findsOneWidget);
      expect(tester.getRect(words).bottom, lessThan(tester.getRect(card).bottom));
    });

    testWidgets('when the list of hukums cannot be read it says so, and asks again the next time', (tester) async {
      await pumpApp(
        tester,
        page: 3,
        more: const {'iqra-wmark': 'tj'},
        content: fixtureContent(down: {'data/tajweed-rules.json'}),
      );
      reader(tester).setSettings(true);
      await tester.pumpAndSettle();
      await tester.tap(find.text(settingsTabNames[SettingsTab.look]!));
      await tester.pumpAndSettle();
      await press(tester, 'tj-open');
      expect(find.text('تعذّر تحميل الأحكام.'), findsOneWidget);
      expect(reader(tester).marks.isEmpty, isTrue);
    });
  });

  group('«ألوان التجويد» in the place\'s window', () {
    const ayah = Place(page: 3, surah: 2, ayah: '2:7');
    Future<void> colours(WidgetTester tester, {Map<String, Object> more = const {}}) async {
      await start(tester, more: more);
      reader(tester).open(ayah, Level.ayah);
      await tester.pumpAndSettle();
      await press(tester, 'tab-tajweed');
      await press(tester, 'sub-tajweed-colors');
    }

    TajweedCard shown(WidgetTester tester) => tester.widget<TajweedCard>(find.byType(TajweedCard));

    testWidgets('the ayah\'s hukums by category, each with its colour and its name; one not coloured now says so in words', (tester) async {
      await colours(tester, more: const {'iqra-wmark': 'tj'});
      final card = shown(tester);
      expect(card.word, isFalse);
      expect(card.marking, isTrue);
      expect(card.lines, hasLength(10));
      expect(find.text(TajweedCard.heading(false)), findsOneWidget);
      expect(find.text('المد العارض للسكون'), findsOneWidget);
      expect(find.text('القلقلة الصغرى'), findsOneWidget); // (the kinds found, under the category's name)
      // (a long name takes two lines, each drawn by itself: «المتماثلين الصغير (غير» / «ملوّن الآن)»)
      expect(find.textContaining('الآن)'), findsNWidgets(3));
      expect(find.text(TajweedCard.order), findsOneWidget);
      expect(find.text(TajweedCard.off), findsNothing);
      // two columns: the first at the start (the right), the second beside it at the same height
      final first = tester.getRect(key('tj-sw-madd-tabee')), second = tester.getRect(key('tj-sw-madd-arid')), third = tester.getRect(key('tj-sw-qalqalah-ranks'));
      expect(first.top, second.top);
      expect(first.right - second.right, moreOrLessEquals(173, epsilon: .01));
      expect(third.right, first.right);
      expect(third.top - first.top, moreOrLessEquals(53, epsilon: .01)); // name 22, kinds 2 under it and 19, then 10
    });

    testWidgets('the reader\'s choice of hukums shows here', (tester) async {
      await colours(
        tester,
        more: {
          'iqra-wmark': 'tj',
          'iqra-tjrules': TajweedRules.keep({'raa-tarqeeq'}),
        },
      );
      expect(
        [
          for (final l in shown(tester).lines)
            if (l.on) l.name,
        ],
        ['أحكام الراء'],
      );
    });

    testWidgets('while the page is not coloured by tajweed it says how to turn that on', (tester) async {
      await colours(tester);
      expect(shown(tester).marking, isFalse);
      expect(find.text(TajweedCard.off), findsOneWidget);
      expect(find.text(TajweedCard.order), findsNothing);
    });

    testWidgets('a word has its own', (tester) async {
      await start(tester, more: const {'iqra-wmark': 'tj', 'iqra-touch': 'word'});
      reader(tester).open(const Place(page: 3, surah: 2, ayah: '2:7', word: '2:7:3', text: 'عَلَىٰ'), Level.word);
      await tester.pumpAndSettle();
      await press(tester, 'tab-tajweed');
      final card = shown(tester);
      expect(card.word, isTrue);
      expect([for (final l in card.lines) l.name], ['المدالطبيعي']);
      expect(find.text(TajweedCard.heading(true)), findsOneWidget);
    });

    testWidgets('«اختيار الأحكام الملوّنة» closes the window and opens the settings at the hukums coloured', (tester) async {
      await colours(tester, more: const {'iqra-wmark': 'tj'});
      await press(tester, 'tj-rules');
      await tester.pumpAndSettle();
      final r = reader(tester);
      expect(r.place, isNull);
      expect(r.lit.ayahs, isEmpty);
      expect(tester.widget<SettingsSheet>(find.byType(SettingsSheet)).tab, SettingsTab.look);
      final card = key('opt-tjrules'), body = find.ancestor(of: card, matching: find.byType(Scrollable)).first;
      expect(card.hitTestable(), findsOneWidget);
      expect(key('tj-topic-madd'), findsOneWidget); // (and open)
      expect(tester.getRect(card).top, moreOrLessEquals(tester.getRect(body).top, epsilon: .5)); // brought to the top of what scrolls
    });

    testWidgets('the same button while the page is not coloured by tajweed opens the settings\' «المظهر والتلوين»', (tester) async {
      await colours(tester);
      await press(tester, 'tj-rules');
      await tester.pumpAndSettle();
      expect(reader(tester).place, isNull);
      expect(tester.widget<SettingsSheet>(find.byType(SettingsSheet)).tab, SettingsTab.look);
      expect(key('opt-tjrules'), findsNothing);
      expect(key('opt-wmark').hitTestable(), findsOneWidget);
    });

    testWidgets('nothing on the place, and a file that cannot be read, are said', (tester) async {
      await pumpApp(
        tester,
        page: 3,
        more: const {'iqra-wmark': 'tj'},
        content: fixtureContent(down: {'content/tajweed/003.json'}),
      );
      reader(tester).open(ayah, Level.ayah);
      await tester.pumpAndSettle();
      await press(tester, 'tab-tajweed');
      await press(tester, 'sub-tajweed-colors');
      expect(find.text(CardWord.tajweedFailed.words), findsOneWidget);
      expect(find.byType(TajweedCard), findsNothing);
      expect(TajweedCard.none(false), 'لا حكم مسجّل على هذه الآية في البيانات.');
      expect(TajweedCard.none(true), 'لا حكم مسجّل على هذه الكلمة في البيانات.');
    });
  });
}
