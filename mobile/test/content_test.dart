// The content of the place window: which services each level offers and in what order, what a tab shows, the
// footnotes, the long texts, what is said when there is nothing or the content cannot be read, and how the site's
// files are kept on the device. (The lists of tabs are the web app's own, read off mobin.app on 18 Dec 2026.)
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/data/content.dart';
import 'package:mobin/data/projects.dart';
import 'package:mobin/mushaf/reader_screen.dart';
import 'package:mobin/sheet/content_card.dart';
import 'package:mobin/sheet/place_sheet.dart';
import 'package:mobin/sheet/rich_text.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

void main() {
  setUpAll(loadFonts);
  ReaderScreenState reader(WidgetTester tester) => tester.state<ReaderScreenState>(find.byType(ReaderScreen));
  PlaceSheetState sheet(WidgetTester tester) => tester.state<PlaceSheetState>(find.byType(PlaceSheet));
  RichTextViewState text(WidgetTester tester) => tester.state<RichTextViewState>(find.byType(RichTextView));
  const ayah = Place(page: 3, surah: 2, ayah: '2:7');
  final rabt = find.byWidgetPredicate((w) => w is Semantics && w.properties.label == 'الربط بين الآيات');

  Future<void> open(WidgetTester tester, {Level level = Level.ayah, Place place = ayah, Map<String, Object> more = const {}, ContentSource? content}) async {
    await pumpApp(tester, page: 3, more: more, content: content);
    reader(tester).open(place, level);
    await tester.pumpAndSettle();
  }

  Future<void> press(WidgetTester tester, String key) async {
    await tester.ensureVisible(find.byKey(ValueKey(key)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey(key)));
    await tester.pumpAndSettle();
  }

  group('the services of each level, as the web app lists them', () {
    final all = fixtureProjects();
    List<String> tabs(Level level, {bool byAyah = true}) => [for (final g in Projects.groups(all.listFor(level, byAyah: byAyah, hidden: const {}, lang: 'ar'))) g.name];
    List<String> under(Level level, String tab, {bool byAyah = true}) {
      final list = all.listFor(level, byAyah: byAyah, hidden: const {}, lang: 'ar');
      return [for (final p in Projects.groups(list).firstWhere((g) => g.name == tab).items) Projects.subName(p, list)];
    }

    test('an ayah', () {
      expect(tabs(Level.ayah), ['التفسير', 'اللغة', 'التجويد', 'المتشابهات', 'القراءات', 'تعليقاتي']);
      expect(under(Level.ayah, 'التفسير'), ['المختصر', 'الميسر', 'الوجيز', 'السعدي', 'ابن كثير', 'البغوي', 'الطبري']);
      // (a touch takes the whole ayah: the services of its words stand with the ayah's)
      expect(under(Level.ayah, 'اللغة'), ['الغريب', 'المعاني', 'الإعراب', 'النهج القويم', 'الصرف']);
      expect(under(Level.ayah, 'التجويد'), ['أحكام التجويد', 'المفصّل', 'ألوان التجويد']);
    });

    test('a word', () {
      expect(tabs(Level.word, byAyah: false), ['اللغة', 'القراءات', 'التجويد', 'تعليقاتي']);
      expect(under(Level.word, 'اللغة', byAyah: false), ['المعاني', 'الإعراب', 'الصرف']);
    });

    test('a surah and a page', () {
      expect(tabs(Level.surah), ['مقدمة السورة', 'مقاصد السورة', 'علوم السورة', 'تعليقاتي']);
      expect(under(Level.surah, 'مقدمة السورة'), ['الأسماء', 'الفضائل', 'المكي والمدني', 'المقاصد', 'الموضوعات']);
      expect(tabs(Level.page), ['موضوعات الصفحة', 'فوائد الصفحة', 'تعليقاتي']);
    });

    test('a service the reader hid in the settings is not offered', () {
      final list = all.listFor(Level.ayah, byAyah: true, hidden: const {'tafsir-altabari'}, lang: 'ar');
      expect([for (final p in list) p.id], isNot(contains('tafsir-altabari')));
    });
  });

  group('a text as the web app reads it', () {
    test('footnotes are numbered in the text and listed under it; page marks and quotations are set apart', () {
      final doc = parseRich('قال¬ رواه مسلم ¥ تعالى ﴿ختم الله﴾ ج1 ص109 ثم¬نظر¥.', quotes: true, noteQuotes: true);
      expect([for (final p in doc.text) p.runtimeType], containsAllInOrder([Plain, NoteRef, Plain, Quote, Plain, NoteRef, Plain]));
      expect([for (final p in doc.text.whereType<NoteRef>()) p.n], [1, 2]);
      expect([for (final n in doc.notes) n.n], [1, 2]);
      expect(plainOf(doc.notes.first.body).trim(), 'رواه مسلم');
      expect(doc.text.whereType<Quote>().single.text, '﴿ختم الله﴾');
    });

    test('with the quotations switched off in the settings the words stay in the line', () {
      final doc = parseRich('قال ﴿ختم الله﴾ و{على قلوبهم}', quotes: false, noteQuotes: false);
      expect(doc.text.whereType<Quote>(), isEmpty);
      expect(plainOf(doc.text), 'قال ﴿ختم الله﴾ و{على قلوبهم}');
    });

    test('curly brackets hold a quotation only when Arabic letters stand in them', () {
      expect(withAyat('{2/15} ثم {ختم الله}', true).whereType<Quote>().map((q) => q.text), ['{ختم الله}']);
    });

    test('a text of more than 700 letters is cut, a shorter one is not', () {
      expect(shortOf('كلمة ' * 100), isNull);
      final cut = shortOf('كلمة ' * 300)!;
      expect(cut.length, lessThanOrEqualTo(701));
      expect(cut.endsWith('…'), isTrue);
    });

    test('a value that begins with a figure is set from the left, one that begins with a letter of ours from the right', () {
      expect(directionOf('109'), TextDirection.ltr);
      expect(directionOf('المجلد الأول'), TextDirection.rtl);
      expect(directionOf('(1) قال'), TextDirection.rtl);
    });

    test('every word is shaped by itself, as a browser shapes it', () {
      // (Amiri draws a kaf nearer to the word before it when the two are shaped together; Chrome gives the pair
      // 57.27 points at 18, the sum of its three parts)
      const style = TextStyle(fontFamily: 'Amiri', fontSize: 18);
      double wide(InlineSpan s) => (TextPainter(text: s, textDirection: TextDirection.rtl, locale: const Locale('ar'))..layout()).width;
      expect(wide(apart('ليلةٍ كفَتاه', style: style)), closeTo(57.27, .05));
      expect(wide(const TextSpan(text: 'ليلةٍ كفَتاه', style: style)), lessThan(54));
    });
  });

  group('the window', () {
    testWidgets('opens on the Mukhtasar, with the web app\'s tabs and the ayah as printed', (tester) async {
      await open(tester);
      final s = sheet(tester);
      expect(s.tabNames, ['التفسير', 'اللغة', 'التجويد', 'المتشابهات', 'القراءات', 'تعليقاتي']);
      expect(s.tabOpen, 'التفسير');
      expect(s.active?.id, 'al-mokhtasar');
      expect(s.shown?.id, 'al-mokhtasar');
      expect(find.text('المصدر: المختصر في تفسير القرآن الكريم، دار المختصر'), findsOneWidget);
      expect(rabt, findsOneWidget);
      expect(text(tester).cut, isFalse);
    });

    testWidgets('a choice under a tab is kept: for the next ayah, and for the next time the app opens', (tester) async {
      await open(tester);
      await press(tester, 'sub-tafsir-ibn-katheer');
      expect(sheet(tester).shown?.id, 'tafsir-ibn-katheer');
      await press(tester, 'nav-next');
      expect(reader(tester).place?.ayah, '2:8');
      expect(sheet(tester).shown?.id, 'tafsir-ibn-katheer');
      // (the web app's key: sub-<group>)
      expect((await SharedPreferences.getInstance()).getString('iqra-sub-tafsir'), 'tafsir-ibn-katheer');
      await press(tester, 'sheet-close');
      await open(tester, more: const {'iqra-sub-tafsir': 'tafsir-ibn-katheer'});
      expect(sheet(tester).shown?.id, 'tafsir-ibn-katheer');
    });

    testWidgets('the tab last opened at a level is opened again while the app is open', (tester) async {
      await open(tester);
      await press(tester, 'tab-lugha');
      expect(sheet(tester).shown?.id, 'ghareeb');
      await press(tester, 'sheet-close');
      reader(tester).open(const Place(page: 3, surah: 2, ayah: '2:8'), Level.ayah);
      await tester.pumpAndSettle();
      expect(sheet(tester).tabOpen, 'اللغة');
    });

    testWidgets('a service with nothing for the place keeps its tab, dimmed, and a touch says so', (tester) async {
      await open(tester, content: fixtureContent(empty: {'content/muyassar-of-ghareeb-al-quran/003.json'}));
      final s = sheet(tester), gharib = s.widget.projects.gharib!;
      expect(s.isEmpty(gharib), isTrue);
      await press(tester, 'tab-lugha');
      expect(s.shown?.id, isNot('ghareeb')); // the tab opens on the first of its services that has something
      await press(tester, 'sub-ghareeb');
      expect(reader(tester).toastNow, 'لا يوجد محتوى متعلق بهذه الآية.');
      expect(s.shown?.id, isNot('ghareeb'));
    });

    testWidgets('a long text is cut with a button that shows it whole; a footnote\'s number goes to the note and back', (tester) async {
      await open(tester);
      await press(tester, 'sub-tafsir-ibn-katheer');
      expect(text(tester).cut, isTrue);
      final shortNotes = text(tester).doc.notes.length;
      await press(tester, 'more');
      expect(text(tester).cut, isFalse);
      expect(find.byKey(const ValueKey('more')), findsNothing);
      expect(text(tester).doc.notes.length, greaterThan(shortNotes));
      // to the note: it comes into view and is lit for 3 seconds
      final body = tester.state<ScrollableState>(find.descendant(of: find.byKey(const ValueKey('sheet-body')), matching: find.byType(Scrollable)).first).position;
      await press(tester, 'ref-2');
      final atNote = body.pixels;
      expect(atNote, greaterThan(1000));
      expect(tester.getRect(find.byKey(const ValueKey('back-2'))).center.dy, inInclusiveRange(250, 760));
      // and back to its place in the text
      await tester.tap(find.byKey(const ValueKey('back-2')));
      await tester.pumpAndSettle();
      expect(body.pixels, lessThan(atNote - 500));
      expect(tester.getRect(find.byKey(const ValueKey('ref-2'))).center.dy, inInclusiveRange(250, 760));
      await tester.pump(const Duration(seconds: 4)); // (the light goes out)
    });

    testWidgets('a whole text is set a few paragraphs with every frame, its top at once; a touch on a footnote\'s number does not wait for the rest', (tester) async {
      await open(tester);
      await press(tester, 'sub-tafsir-ibn-katheer');
      await tester.ensureVisible(find.byKey(const ValueKey('more')));
      await tester.pumpAndSettle();
      final body = tester.state<ScrollableState>(find.descendant(of: find.byKey(const ValueKey('sheet-body')), matching: find.byType(Scrollable)).first).position;
      final from = body.pixels, cutExtent = body.maxScrollExtent;
      await tester.tap(find.byKey(const ValueKey('more')));
      await tester.pump();
      // the first frame: the button is gone, some screens of the text stand, the reader's place has not moved
      expect(find.byKey(const ValueKey('more')), findsNothing);
      expect(text(tester).complete, isFalse);
      final first = body.maxScrollExtent;
      expect(first, greaterThan(cutExtent + 844));
      expect(body.pixels, from);
      await tester.pump();
      expect(body.maxScrollExtent, greaterThan(first));
      expect(text(tester).complete, isFalse);
      expect(find.byKey(const ValueKey('back-1')), findsNothing); // (the notes come after the text)
      // a touch on a number whose note is not set yet: all is set, and the note comes to the middle
      Scrollable.ensureVisible(tester.element(find.byKey(const ValueKey('ref-1'))), alignment: .5);
      await tester.pump();
      expect(text(tester).complete, isFalse);
      await tester.tap(find.byKey(const ValueKey('ref-1')));
      await tester.pump();
      expect(text(tester).complete, isTrue);
      await tester.pumpAndSettle();
      expect(body.maxScrollExtent, 6496);
      expect(tester.getRect(find.byKey(const ValueKey('back-1'))).center.dy, inInclusiveRange(250, 760));
      await tester.pump(const Duration(seconds: 4));
    });

    testWidgets('a finger that lands beside a footnote\'s small number still touches it; one farther off does not', (tester) async {
      await open(tester);
      await press(tester, 'sub-tafsir-ibn-katheer');
      await press(tester, 'more');
      final body = tester.state<ScrollableState>(find.descendant(of: find.byKey(const ValueKey('sheet-body')), matching: find.byType(Scrollable)).first).position;
      await tester.ensureVisible(find.byKey(const ValueKey('ref-2')));
      await tester.pumpAndSettle();
      final number = tester.getRect(find.byKey(const ValueKey('ref-2'))), from = body.pixels;
      expect(number.height, lessThan(12));
      await tester.tapAt(number.center + const Offset(40, 0));
      await tester.pumpAndSettle();
      expect(body.pixels, from);
      await tester.tapAt(number.centerLeft + const Offset(-6, 5));
      await tester.pumpAndSettle();
      expect(body.pixels, greaterThan(from + 500));
      await tester.pump(const Duration(seconds: 4));
    });

    testWidgets('content that cannot be read, and a place with none', (tester) async {
      await open(tester, content: fixtureContent(down: {'content/al-mokhtasar/003.json'}));
      expect(find.text(CardWord.failed.words), findsOneWidget);
      await press(tester, 'sheet-close');
      await pumpApp(tester, page: 3, content: fixtureContent(empty: {'content/al-mokhtasar/003.json', 'content/tafseer-muyassar/003.json'}));
      reader(tester).open(ayah, Level.ayah);
      await tester.pumpAndSettle();
      // (the Mukhtasar is dimmed, and the first tafsir that has the ayah is shown in its place)
      expect(sheet(tester).shown?.id, 'al-jami-al-wajeez');
    });

    testWidgets('the parts this trial does not have yet say so', (tester) async {
      await open(tester);
      await press(tester, 'tab-mutashabihat');
      expect(find.text(CardWord.later.words), findsOneWidget);
      await press(tester, 'sheet-listen');
      expect(reader(tester).toastNow, PlaceSheet.later);
    });

    testWidgets('the reader\'s choices act: quotations in the mushaf\'s face, the «الربط» box, the ghareeb\'s words in red', (tester) async {
      await open(tester);
      await press(tester, 'sub-tafsir-ibn-katheer');
      expect(text(tester).doc.text.whereType<Quote>(), isNotEmpty);
      expect(reader(tester).gharibWords, containsAll(['2:7:1', '2:7:9']));
      await press(tester, 'sheet-close');

      await pumpApp(tester, page: 3, more: const {'iqra-ayat': '0', 'iqra-rabt': '0', 'iqra-wmark': ''});
      reader(tester).open(ayah, Level.ayah);
      await tester.pumpAndSettle();
      expect(rabt, findsNothing);
      expect(reader(tester).gharibWords, isEmpty);
      await press(tester, 'sub-tafsir-ibn-katheer');
      expect(text(tester).doc.text.whereType<Quote>(), isEmpty);
    });

    testWidgets('the surah and the page have their own services', (tester) async {
      await open(tester, level: Level.surah);
      expect(sheet(tester).tabNames, ['مقدمة السورة', 'مقاصد السورة', 'علوم السورة', 'تعليقاتي']);
      expect(sheet(tester).shown?.id, 'surah-intro-names');
      await press(tester, 'tab-objectives');
      expect(sheet(tester).shown?.id, 'surah-objectives');
      await press(tester, 'sheet-close');
      reader(tester).open(ayah, Level.page);
      await tester.pumpAndSettle();
      await press(tester, 'tab-page-benefits');
      expect(sheet(tester).shown?.id, 'page-benefits');
      expect(find.text(CardWord.none.words), findsNothing);
    });
  });

  group('the site\'s files', () {
    test('a file is asked for once while the app is open; one that failed is asked for again', () async {
      final asked = <String>[];
      var fail = true;
      final c = ContentSource((path) async {
        asked.add(path);
        if (fail) throw const FileSystemException('down');
        return '{"2:7":{"النص":"نص"}}';
      });
      await expectLater(c.json('content/x/003.json'), throwsA(isA<FileSystemException>()));
      fail = false;
      expect((await c.json('content/x/003.json') as Map)['2:7'], isNotNull);
      await c.json('content/x/003.json');
      expect(asked.length, 2);
    });

    test('a place is filed by its level', () {
      const p = Place(page: 3, surah: 2, ayah: '2:7', word: '2:7:3');
      expect([for (final l in Level.values) ContentSource.keyFor(l, p)], ['2:7:3', '2:7', '2', '3']);
    });

    test('a file read from the site is kept on the device and read from there afterwards', () async {
      final dir = Directory.systemTemp.createTempSync('mobin-site'), fetched = <String>[];
      addTearDown(() => dir.deleteSync(recursive: true));
      var answer = '{"a":1}';
      Future<String> fetch(String url) async {
        fetched.add(url);
        return answer;
      }

      final files = SiteFiles(dir, fetch: fetch);
      expect(await files.read('content/x/003.json'), '{"a":1}');
      expect(fetched, ['https://mobin.app/content/x/003.json']);
      expect(File('${dir.path}/content/x/003.json').readAsStringSync(), '{"a":1}');
      // again, and by an app opened anew: from the device, nothing asked of the site
      expect(await files.read('content/x/003.json'), '{"a":1}');
      expect(await SiteFiles(dir, fetch: (url) => throw const SocketException('no connection')).read('content/x/003.json'), '{"a":1}');
      expect(fetched.length, 1);

      // a copy older than a week is shown at once and brought up to date behind
      answer = '{"a":2}';
      File('${dir.path}/content/x/003.json').setLastModifiedSync(DateTime.now().subtract(const Duration(days: 8)));
      expect(await files.read('content/x/003.json'), '{"a":1}');
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(jsonDecode(File('${dir.path}/content/x/003.json').readAsStringSync()), {'a': 2});

      // what does not read as a file of the site's is shown to no one and not kept
      answer = '<html>not found</html>';
      expect(await files.read('content/y/001.json'), answer);
      expect(File('${dir.path}/content/y/001.json').existsSync(), isFalse);

      // with no connection and no copy, the reading fails
      await expectLater(SiteFiles(dir, fetch: (url) => throw const SocketException('no connection')).read('content/z/001.json'), throwsA(isA<SocketException>()));
    });
  });
}
