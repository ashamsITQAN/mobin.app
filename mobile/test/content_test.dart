// The content of the place window: which services each level offers and in what order, what a tab shows, the
// footnotes, the long texts, what is said when there is nothing or the content cannot be read, and how the site's
// files are kept on the device. (The lists of tabs are the web app's own, read off mobin.app on 18 Dec 2026.)
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/data/ayat.dart';
import 'package:mobin/data/content.dart';
import 'package:mobin/data/projects.dart';
import 'package:mobin/mushaf/reader_screen.dart';
import 'package:mobin/sheet/content_card.dart';
import 'package:mobin/sheet/ayah_block.dart';
import 'package:mobin/sheet/mut_card.dart';
import 'package:mobin/sheet/place_sheet.dart';
import 'package:mobin/sheet/rich_text.dart';
import 'package:mobin/sheet/word_rows.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

void main() {
  setUpAll(loadFonts);
  ReaderScreenState reader(WidgetTester tester) => tester.state<ReaderScreenState>(find.byType(ReaderScreen));
  PlaceSheetState sheet(WidgetTester tester) => tester.state<PlaceSheetState>(find.byType(PlaceSheet));
  RichTextViewState text(WidgetTester tester) => tester.state<RichTextViewState>(find.byType(RichTextView));
  const ayah = Place(page: 3, surah: 2, ayah: '2:7');
  final rabt = find.byWidgetPredicate((w) => w is Semantics && w.properties.label == 'الربط بين الآيات');

  Future<void> open(WidgetTester tester, {Level level = Level.ayah, Place place = ayah, Map<String, Object> more = const {}, ContentSource? content, AyatSource? ayat}) async {
    await pumpApp(tester, page: 3, more: more, content: content, ayat: ayat);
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
      // (the two books of the ghareeb, which the window sets out as one: gharib_books_test)
      expect(under(Level.ayah, 'اللغة'), ['الغريب', 'الغريب', 'المعاني', 'الإعراب', 'النهج القويم', 'الصرف']);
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

  group('where a service\'s content comes from, in one line', () {
    final all = fixtureProjects();
    String? line(String id) => all.all.firstWhere((p) => p.id == id).sourceLine;

    test('what Fanar feeds says so after its credit', () {
      expect(line('al-mokhtasar'), 'المصدر: المختصر في تفسير القرآن الكريم، دار المختصر، عبر نظام فنار');
      expect(line('tafsir-albaghawi'), 'المصدر: معالم التنزيل للبغوي، عبر نظام فنار');
    });

    test('another feeder is not named twice when the credit names it; the app\'s own services have no line', () {
      expect(line('sarf-word'), 'المصدر: تصريف كلمات القرآن، من موقع سورة');
      expect(line('surah-intro-names'), 'المصدر: موسوعة التفسير - موقع الدرر السنية');
      expect(line('mufassal-tajweed'), startsWith('المصدر: المفصل في تجويد كلام الله المنزل'));
      expect(line('mufassal-tajweed'), isNot(contains('عبر')));
      expect(line('page-topics'), isNull);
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
      // where the text comes from, in one line with Fanar named after it; no small tags over it
      final from = find.text('المصدر: المختصر في تفسير القرآن الكريم، دار المختصر، عبر نظام فنار');
      expect(from, findsOneWidget);
      expect(tester.getSize(from).height, 19);
      // the printed ayah's two lines, as large as a browser makes them (lengths cut to 64ths of a point) and drawn
      // from whole points of the window: what stands below counts from them
      final strips = find.descendant(of: find.byType(AyahBlock), matching: find.byWidgetPredicate((w) => w is CustomPaint && w.painter.runtimeType.toString() == '_StripPainter'));
      expect(tester.getSize(strips.at(0)), const Size(225.796875, 31.65625));
      expect(tester.getSize(strips.at(1)), const Size(225.59375, 36.484375));
      expect(tester.getTopLeft(strips.at(0)), const Offset(81, 309.5));
      expect(tester.getTopLeft(strips.at(1)), const Offset(81, 349.5));
      expect(find.text('نصي'), findsNothing);
      expect(find.text('فنار'), findsNothing);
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
      await open(tester, content: fixtureContent(empty: {'content/muyassar-of-ghareeb-al-quran/003.json', 'content/tafsir-ghareeb-quran-mukhtasar/003.json'}));
      final s = sheet(tester), gharib = s.widget.projects.gharib()!;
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
      expect(body.maxScrollExtent, 6490);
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

    testWidgets('the words of the ayah row by row: each with its meaning, and a touch on a row or on the printed word chooses it', (tester) async {
      await open(tester);
      await press(tester, 'tab-lugha');
      await press(tester, 'sub-word-meanings');
      final rows = tester.widget<WordRows>(find.byType(WordRows)).rows;
      expect([for (final r in rows) r.key], [for (var i = 1; i <= rows.length; i++) '2:7:$i']);
      expect(rows.length, 12);
      // (the word is written as the mushaf prints it, not as it is spelt for a search)
      expect(rows.first.word, 'خَتَمَ');
      expect(rows.every((r) => (r.text ?? '').isNotEmpty), isTrue);
      expect(sheet(tester).picked, isNull);

      await press(tester, 'word-row-2:7:3');
      expect(sheet(tester).picked, '2:7:3');
      expect(tester.widget<AyahBlock>(find.byType(AyahBlock)).word, '2:7:3');

      // a touch on a word of the printed ayah chooses its row and brings it to the middle of the window
      final body = tester.state<ScrollableState>(find.descendant(of: find.byKey(const ValueKey('sheet-body')), matching: find.byType(Scrollable)).first).position;
      body.jumpTo(0);
      await tester.pumpAndSettle();
      final block = tester.widget<AyahBlock>(find.byType(AyahBlock)), word = block.ink.words.firstWhere((w) => w['data-word-key'] == '2:7:8');
      final at = block.ink.strips.indexWhere((s) => s.fragments.any((f) => identical(word.closest('ayah-fragment'), f))), strip = block.ink.strips[at];
      final drawn = tester.getRect(
        find.descendant(of: find.byType(AyahBlock), matching: find.byWidgetPredicate((w) => w is CustomPaint && w.painter.runtimeType.toString() == '_StripPainter')).at(at),
      );
      await tester.tapAt(drawn.topLeft + (word.box!.center - strip.view.topLeft) * (drawn.width / strip.view.width));
      await tester.pumpAndSettle();
      expect(sheet(tester).picked, '2:7:8');
      expect(body.pixels, greaterThan(100));
      expect(tester.getRect(find.byKey(const ValueKey('word-row-2:7:8'))).center.dy, closeTo(tester.getRect(find.byKey(const ValueKey('sheet-body'))).center.dy, 60));

      // another service of the words: the choice does not follow there
      await press(tester, 'sub-sarf-word');
      expect(sheet(tester).picked, isNull);
      expect(find.byType(WordRows), findsOneWidget);
    });

    testWidgets('the readings: only the words the readers differ on, and a word\'s own window holds its readings alone', (tester) async {
      await open(tester);
      await press(tester, 'tab-qiraat-word');
      expect(find.text('تُعرض الكلمات التي فيها خلاف فقط؛ وبقية كلمات الآية لا خلاف فيها.'), findsOneWidget);
      final rows = tester.widget<WordRows>(find.byType(WordRows)).rows;
      expect(rows.length, inInclusiveRange(1, 12));
      expect(rows.every((r) => ContentSource.readings(r.text).isNotEmpty), isTrue);
      expect(find.descendant(of: find.byType(WordRows), matching: find.byType(QirText)), findsNWidgets(rows.length));
      await press(tester, 'sheet-close');

      await pumpApp(tester, page: 3, more: const {'iqra-touch': 'word'});
      final g = await tester.startGesture(reader(tester).whereIs('2:7:4')!);
      await tester.pump(const Duration(milliseconds: 460));
      await g.up();
      await tester.pumpAndSettle();
      await press(tester, 'tab-qiraat-word');
      expect(find.byType(WordRows), findsNothing);
      expect(find.byType(QirText), findsOneWidget);
      expect(find.text('المصدر: بيان القراءات على مستوى الكلمة، من موقع سورة'), findsOneWidget);
    });

    testWidgets('the phone\'s own size of writing does not change the window (the web app keeps its sizes too)', (tester) async {
      Future<(Rect, Rect, double)> measure() async {
        await open(tester);
        final body = tester.state<ScrollableState>(find.descendant(of: find.byKey(const ValueKey('sheet-body')), matching: find.byType(Scrollable)).first).position;
        return (tester.getRect(find.textContaining('عبر نظام فنار')), tester.getRect(find.byKey(const ValueKey('sub-tafsir-ibn-katheer'))), body.maxScrollExtent);
      }

      final usual = await measure();
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      expect(await measure(), usual);
    });

    testWidgets('the phrases that recur: each with its count and every ayah that holds it, its words marked; a touch goes to the ayah', (tester) async {
      await open(tester, ayat: wholeAyat());
      await press(tester, 'tab-mutashabihat');
      final list = tester.widget<MutList>(find.byType(MutList)), g = list.groups.single;
      // (the phrase as it stands in the window's own ayah, its 10th to 12th words)
      expect(g.phrase, 'وَلَهُمْ عَذَابٌ عَظِيمٌ');
      expect((g.times, g.ayat), (33, 33));
      expect(find.text('وردت هذه العبارة أو ما يشبهها ٣٣ مرة في ٣٣ آية.'), findsOneWidget);
      // every ayah that holds it, in the order of the mushaf, the window's own among them
      expect(g.rows.length, 33);
      expect([for (final r in g.rows.take(4)) r.ayah], ['2:7', '2:10', '2:174', '3:77']);
      int at(String ayah, int part) => int.parse(ayah.split(':')[part]);
      for (final (i, r) in g.rows.indexed.skip(1)) {
        final before = g.rows[i - 1].ayah;
        expect(at(before, 0) < at(r.ayah, 0) || (at(before, 0) == at(r.ayah, 0) && at(before, 1) < at(r.ayah, 1)), isTrue, reason: '$before before ${r.ayah}');
      }
      expect(g.rows.first.here, isTrue);
      expect(g.rows.first.where, 'سورة البقرة · الآية ٧ · الصفحة ٣ (هذه الآية)');
      expect(g.rows.first.marked, {9, 10, 11});
      expect(g.rows[1].where, 'سورة البقرة · الآية ١٠ · الصفحة ٣');
      expect([for (final i in g.rows[1].marked) g.rows[1].words[i]], ['وَلَهُمْ', 'عَذَابٌ', 'أَلِيمٌ']);
      expect(g.rows.where((r) => r.here).length, 1);
      // (where the line under a marked word is broken comes with the app: a word with a letter that goes under the line)
      expect(list.gaps['عَظِيمٌ'], isNotEmpty);
      // the source is named under the list, as on the web
      expect(find.text('المصدر: متشابهات القرآن (العبارات)، المكتبة القرآنية الشاملة QUL من ترتيل'), findsOneWidget);

      // the window's own ayah is not a way to anywhere; another ayah closes the window and is shaded on its page
      await press(tester, 'mut-2:7');
      expect(reader(tester).place, isNotNull);
      await press(tester, 'mut-2:10');
      expect(reader(tester).place, isNull);
      expect(reader(tester).page, 3);
      expect(reader(tester).lit.ayahs, {'2:10'});
    });

    testWidgets('the phrases that recur: an ayah with none has the tab dimmed; a list that cannot be read says so', (tester) async {
      await open(
        tester,
        place: const Place(page: 3, surah: 2, ayah: '2:6'),
        ayat: wholeAyat(),
      );
      final s = sheet(tester), mut = s.widget.projects.all.firstWhere((p) => p.mut);
      expect(s.isEmpty(mut), isTrue);
      await press(tester, 'tab-mutashabihat');
      expect(reader(tester).toastNow, 'لا يوجد محتوى متعلق بهذه الآية.');
      expect(find.byType(MutList), findsNothing);
      await press(tester, 'sheet-close');

      await pumpApp(
        tester,
        page: 3,
        content: fixtureContent(down: {'data/mutashabihat.json'}),
        ayat: wholeAyat(),
      );
      reader(tester).open(ayah, Level.ayah);
      await tester.pumpAndSettle();
      await press(tester, 'tab-mutashabihat');
      expect(find.text(CardWord.mutFailed.words), findsOneWidget);
    });

    test('the phrases of an ayah: each once, by where it begins; phrases that begin at one word keep the order of their numbers', () {
      final d = Mutashabihat.parse(
        jsonDecode(
          '{"p": {"100": [2, 2, ["1:1", 1, 3], {"1:1": [[1, 3]], "7:7": [[4, 6]]}], "3": [3, 2, ["1:1", 1, 2], {"1:1": [[1, 2], [6, 7]], "9:9": [[2, 3]]}], "20": [2, 2, ["1:1", 1, 4], {"1:1": [[1, 4]], "5:5": [[1, 2]]}]}}',
        ),
      );
      // (an ayah that holds a phrase twice lists it once, by the later place, as the web app's list does)
      expect([for (final r in d.of('1:1')) (r.id, r.from)], [('20', 1), ('100', 1), ('3', 6)]);
      expect(d.of('2:2'), isEmpty);
      expect(d.phrases['3']!.where['1:1'], [(1, 2), (6, 7)]);
    });

    testWidgets('«إبلاغ عن خطأ» opens its window over the place window', (tester) async {
      await open(tester);
      await press(tester, 'sheet-report');
      expect(reader(tester).reportOpen, isTrue);
      expect(reader(tester).place, isNotNull);
    });

    testWidgets('the reader\'s choices act: quotations in the mushaf\'s face, the «الربط» box, the ghareeb\'s words in red', (tester) async {
      await open(tester);
      await press(tester, 'sub-tafsir-ibn-katheer');
      expect(text(tester).doc.text.whereType<Quote>(), isNotEmpty);
      expect(reader(tester).marks.kind, 'gharib');
      expect(reader(tester).marks.words, containsAll(['2:7:1', '2:7:9']));
      await press(tester, 'sheet-close');

      await pumpApp(tester, page: 3, more: const {'iqra-ayat': '0', 'iqra-rabt': '0', 'iqra-wmark': ''});
      reader(tester).open(ayah, Level.ayah);
      await tester.pumpAndSettle();
      await press(tester, 'sub-al-mokhtasar');
      expect(rabt, findsOneWidget); // (always there since 30 Dec 2026, whatever an older copy kept: Ahmad)
      expect(reader(tester).marks.isEmpty, isTrue);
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

      // the site's data files: brought up to date behind once each time the app is opened
      File('${dir.path}/data/x.json')
        ..createSync(recursive: true)
        ..writeAsStringSync('{"d":1}')
        ..setLastModifiedSync(DateTime.now().subtract(const Duration(minutes: 1)));
      final again = SiteFiles(dir, fetch: fetch);
      answer = '{"d":2}';
      expect(await again.read('data/x.json'), '{"d":1}');
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(await again.read('data/x.json'), '{"d":2}');

      // the moments of words: asked of the site first, once each time the app is opened; the copy kept when it does not answer
      File('${dir.path}/timings/11/001.json')
        ..createSync(recursive: true)
        ..writeAsStringSync('{"t":1}')
        ..setLastModifiedSync(DateTime.now().subtract(const Duration(minutes: 1)));
      answer = '{"t":2}';
      fetched.clear();
      expect(await again.read('timings/11/001.json'), '{"t":2}');
      expect(await again.read('timings/11/001.json'), '{"t":2}');
      expect(fetched, ['https://mobin.app/timings/11/001.json']);
      File('${dir.path}/timings/11/001.json').setLastModifiedSync(DateTime.now().subtract(const Duration(minutes: 1)));
      expect(await SiteFiles(dir, fetch: (url) => throw const SocketException('no connection')).read('timings/11/001.json'), '{"t":2}');

      // what does not read as a file of the site's is shown to no one and not kept
      answer = '<html>not found</html>';
      expect(await files.read('content/y/001.json'), answer);
      expect(File('${dir.path}/content/y/001.json').existsSync(), isFalse);

      // with no connection and no copy, the reading fails
      await expectLater(SiteFiles(dir, fetch: (url) => throw const SocketException('no connection')).read('content/z/001.json'), throwsA(isA<SocketException>()));
    });

    test('a file that came with the app is shown from that copy first, and brought from the site behind', () async {
      final dir = Directory.systemTemp.createTempSync('mobin-seed'), fetched = <String>[];
      addTearDown(() => dir.deleteSync(recursive: true));
      Future<String?> seed(String path) async => path == 'data/waqf.json' ? '{"s":"carried"}' : null;
      Future<String> fetch(String url) async {
        fetched.add(url);
        return '{"s":"site"}';
      }

      // with no connection, from the first opening
      expect(await SiteFiles(dir, seed: seed, fetch: (url) => throw const SocketException('no connection')).read('data/waqf.json'), '{"s":"carried"}');
      expect(File('${dir.path}/data/waqf.json').existsSync(), isFalse);

      // with one: the copy that came with the app at once, the site's kept behind for the next time
      final files = SiteFiles(dir, seed: seed, fetch: fetch);
      expect(await files.read('data/waqf.json'), '{"s":"carried"}');
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(fetched, ['https://mobin.app/data/waqf.json']);
      expect(await files.read('data/waqf.json'), '{"s":"site"}');

      // a file the app does not carry is read from the site as before; the moments of words always are
      expect(await files.read('content/x/003.json'), '{"s":"site"}');
      Future<String?> all(String path) async => '{"s":"carried"}';
      expect(await SiteFiles(dir, seed: all, fetch: fetch).read('timings/11/001.json'), '{"s":"site"}');
      // nowhere to keep anything: still the copy that came with the app
      expect(await SiteFiles(null, seed: seed, fetch: fetch).read('data/waqf.json'), '{"s":"carried"}');
    });

    // (the files are put in assets/seed by tool/seed.py, from the site; a checkout that has not run it carries none)
    testWidgets('what colours the page is in the app\'s own bundle', (tester) async {
      expect(await tester.runAsync(() => SiteFiles.carried('content/no-such-service/001.json')), isNull);
      for (final path in const [
        'data/waqf.json',
        'data/mutashabihat.json',
        'data/qiraat.json',
        'data/tajweed-rules.json',
        'data/tajweed-schemes.json',
        'content/tajweed/604.json',
        'content/tajweed-schemes/001.json',
      ]) {
        final text = await tester.runAsync(() => SiteFiles.carried(path));
        expect(text, isNotNull, reason: path);
        expect(jsonDecode(text!), isNotNull, reason: path);
      }
    }, skip: !File('assets/seed/data~waqf.json').existsSync());
  });
}
