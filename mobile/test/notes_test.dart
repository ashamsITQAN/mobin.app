// «تعليقاتي وتدبراتي»: the reader's own notes on a word, an ayah, a surah and a page, kept as the web app keeps them
// (its notesCard, rawNotes, noteDates, itemText and askName, read off mobin.app on 18 Dec 2026).
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:mobin/media/sound_bar.dart';
import 'package:mobin/media/sounds.dart';
import 'package:mobin/ui/exact_text.dart';

import 'recite_support.dart' show FakeSounds;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobin/data/dates.dart';
import 'package:mobin/data/mine.dart';
import 'package:mobin/data/store.dart';
import 'package:mobin/mushaf/reader_screen.dart';
import 'package:mobin/sheet/name_window.dart';
import 'package:mobin/sheet/note_card.dart';
import 'package:mobin/sheet/place_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'notes_data.dart';
import 'support.dart';

void main() {
  setUpAll(loadFonts);
  ReaderScreenState reader(WidgetTester tester) => tester.state<ReaderScreenState>(find.byType(ReaderScreen));
  NoteCardState card(WidgetTester tester) => tester.state<NoteCardState>(find.byType(NoteCard));
  Finder key(String k) => find.byKey(ValueKey(k));
  Future<Map<String, dynamic>> kept() async => jsonDecode((await SharedPreferences.getInstance()).getString('iqra-notes') ?? '{}') as Map<String, dynamic>;
  Future<String?> said(String k) async => (await SharedPreferences.getInstance()).getString('iqra-$k');
  const ayah = Place(page: 3, surah: 2, ayah: '2:7');
  const word = Place(page: 3, surah: 2, ayah: '2:8', word: '2:8:3', text: 'يَقُولُ');
  const asked = {'iqra-wmark': '', 'iqra-author-asked': '1'}; // (a reader who was already asked for a name)

  Future<void> open(WidgetTester tester, {Place place = ayah, Level level = Level.ayah, Map<String, Object> more = asked, int page = 3, Sounds? sounds, SoundFiles? soundFiles}) async {
    await pumpApp(tester, page: page, more: more, sounds: sounds, soundFiles: soundFiles);
    await tester.pump(const Duration(seconds: 10)); // the floating tools have stepped aside
    await tester.pumpAndSettle();
    reader(tester).open(place, level);
    await tester.pumpAndSettle();
    tester.widget<GestureDetector>(key('tab-my-notes-${level.name}')).onTap!();
    await tester.pumpAndSettle();
  }

  Future<void> press(WidgetTester tester, String k) async {
    await tester.ensureVisible(key(k));
    await tester.pumpAndSettle();
    await tester.tap(key(k));
    await tester.pumpAndSettle();
  }

  Future<void> write(WidgetTester tester, String k, String words) async {
    await tester.ensureVisible(key(k));
    await tester.pumpAndSettle();
    await tester.enterText(key(k), words);
    await tester.pump(const Duration(milliseconds: 450)); // (kept by itself a little after the last letter)
    await tester.pumpAndSettle();
  }

  group('the notes as they are kept', () {
    late Store store;
    setUp(() async {
      SharedPreferences.setMockInitialValues(withNotes());
      store = await Store.open();
    });

    test('a note is kept under the name of its place, with the time of its writing and of its last change', () async {
      final mine = Mine(store);
      expect(mine.notes.keys, someNotes.keys);
      mine.setNote('ayah:2:9', {'t': 'جديد', 'page': 3, 'surah': 2}, now: 1000);
      mine.setNote('ayah:2:9', {'t': 'معدّل', 'page': 3, 'surah': 2}, now: 5000);
      final raw = jsonDecode(store.get('notes', '{}')) as Map<String, dynamic>;
      expect(raw['ayah:2:9'], {'t': 'معدّل', 'page': 3, 'surah': 2, 'u': 5000, 'c': 1000});
      // (a new reading of the phone finds them as they were left)
      expect(Mine(store).note('ayah:2:9')!['t'], 'معدّل');
    });

    test('a note taken away leaves its mark and its time, so the taking away reaches the other devices', () async {
      final mine = Mine(store)..setNote('ayah:2:12', null, now: 7000);
      expect(mine.note('ayah:2:12'), isNull);
      expect(mine.notes.keys, isNot(contains('ayah:2:12')));
      expect((jsonDecode(store.get('notes', '{}')) as Map)['ayah:2:12'], {'del': true, 'u': 7000});
      expect(mine.noted.keys, isNot(contains('ayah:2:12')));
    });

    test('a note is highlighted in its own colour, else in its first coloured tag\'s, else in yellow', () {
      final mine = Mine(store);
      expect(mine.colourOfNote(mine.note('ayah:2:7')!), '#3fae5a'); // its own (though «القلب» has one)
      expect(mine.colourOfNote(mine.note('ayah:2:14')!), '#e0569b'); // the tag's
      expect(mine.colourOfNote(mine.note('ayah:2:12')!), noteYellow);
      expect(mine.noted, {
        'ayah:2:7': const Color(0xFF3FAE5A),
        'word:2:8:3': const Color(0xFFF2C200),
        'ayah:2:12': const Color(0xFFF2C200),
        'ayah:2:14': const Color(0xFFE0569B),
        'page:3': const Color(0xFFF2C200),
        'surah:2': const Color(0xFFF2C200),
        'page:2': const Color(0xFF3B8FE0),
      });
      expect(mine.allTags, ['القلب', 'تدبر']); // the most used first
      expect(colourOf('red'), isNull);
    });

    test('what is not a note is not read as one', () async {
      SharedPreferences.setMockInitialValues({'iqra-notes': 'not json', 'iqra-activity': '[]'});
      final mine = Mine(await Store.open());
      expect(mine.notes, isEmpty);
      expect(mine.tagColours, isEmpty);
      expect(mine.author, '');
      expect(mine.authorAsked, isFalse);
    });

    test('the days of a note, and the note as plain writing', () {
      final first = someNotes['ayah:2:7']!, same = someNotes['ayah:2:12']!;
      expect(noteDates(same), 'كُتب ${fmtDate(written)}');
      expect(noteDates(first), 'كُتب ${fmtDate(written)} · عُدّل ${fmtDate(changed)}');
      expect(fmtDate(written, local: DateTime(2026, 12, 17, 12)), 'الخميس ٨ رجب ١٤٤٨ هـ · ١٧ ديسمبر ٢٠٢٦ م');
      String name(int s) => 'سورة البقرة';
      expect(noteText('ayah:2:7', first, ayah: 'نص الآية', surahName: name, author: 'أحمد'), '﴿نص الآية﴾ [سورة البقرة: 7]\n\nتدبر في الختم\n\n${first['t']}\n\n— أحمد · ${noteDates(first)}');
      expect(
        noteText('word:2:8:3', someNotes['word:2:8:3']!, ayah: 'نص', surahName: name, author: ''),
        '﴿نص﴾ [سورة البقرة: 8 · الكلمة «يَقُولُ»]\n\n${someNotes['word:2:8:3']!['t']}\n\n— ${noteDates(someNotes['word:2:8:3']!)}',
      );
      expect(noteText('page:3', someNotes['page:3']!, ayah: '', surahName: name, author: ''), startsWith('[الصفحة 3]\n\nتعليق على الصفحة.'));
      expect(noteText('surah:2', someNotes['surah:2']!, ayah: '', surahName: name, author: ''), startsWith('[سورة البقرة]\n\n'));
    });
  });

  group('writing a note', () {
    testWidgets('what is written is kept by itself, shades its ayah, and puts a dot on the tab and «مشاركة» at the foot', (tester) async {
      await open(tester);
      expect(find.text(NoteCard.kept), findsOneWidget);
      expect(card(tester).note, isNull);
      expect(key('sheet-share'), findsNothing);
      expect(key('note-copy'), findsNothing);
      expect(reader(tester).ground.noted, isEmpty);

      await write(tester, 'note-text', '  تدبر أول  ');
      final v = (await kept())['ayah:2:7'] as Map<String, dynamic>;
      expect((v['t'], v['page'], v['surah'], v.containsKey('title'), v.containsKey('tags'), v.containsKey('col')), ('تدبر أول', 3, 2, false, false, false));
      expect(v['c'], v['u']);
      expect(reader(tester).ground.noted, {'ayah:2:7': const Color(0xFFF2C200)});
      expect(tester.getSemantics(key('tab-my-notes-ayah')).label, contains('فيها تعليق لك'));
      expect(key('sheet-share'), findsOneWidget);
      expect(key('note-copy'), findsOneWidget);
      expect(key('note-delete'), findsOneWidget);
      expect(find.text(NoteCard.kept), findsNothing); // (its days stand there now)

      // a title alone is a note too; with neither, the note is taken away
      await write(tester, 'note-title', 'عنوان');
      expect(((await kept())['ayah:2:7'] as Map)['title'], 'عنوان');
      await write(tester, 'note-text', '');
      expect(((await kept())['ayah:2:7'] as Map)['t'], '');
      expect(card(tester).note, isNotNull);
      await write(tester, 'note-title', ' ');
      expect(((await kept())['ayah:2:7'] as Map)['del'], true);
      expect(card(tester).note, isNull);
      expect(reader(tester).ground.noted, isEmpty);
      expect(tester.getSemantics(key('tab-my-notes-ayah')).label, isNot(contains('فيها تعليق لك')));
      expect(key('sheet-share'), findsNothing);
    });

    // (the device's files answer outside the test's own clock)
    // (real files are written and read outside the test's clock: waited for until [done], however slow the machine)
    Future<void> files(WidgetTester tester, bool Function() done) async {
      for (var i = 0; i < 100 && !done(); i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
        await tester.pump();
      }
      await tester.pumpAndSettle();
    }

    testWidgets('a voice comment is recorded, kept with the note even with no words, heard, and taken away', (tester) async {
      final dir = Directory.systemTemp.createTempSync('vn'), sounds = FakeSounds();
      addTearDown(() => dir.deleteSync(recursive: true));
      await open(tester, sounds: sounds, soundFiles: SoundFiles(dir));
      await tester.ensureVisible(key('note-voice'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('تعليق صوتي (٣ دقائق)'), findsOneWidget);
      await tester.tap(key('note-voice'));
      // (the recording begins once the device answers, however slowly; then it goes on for more than the shortest kept)
      for (var i = 0, after = 0; after < 4 && i < 60; i++) {
        if (find.bySemanticsLabel('■ إيقاف التسجيل').evaluate().isNotEmpty) after++;
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
        await tester.pump(const Duration(milliseconds: 300));
      }
      expect(find.bySemanticsLabel('■ إيقاف التسجيل'), findsOneWidget);
      expect(tester.widget<ExactText>(key('note-voice-said')).text, startsWith('● يسجّل الآن: '));
      await tester.tap(key('note-voice'));
      await files(tester, () => find.byType(SoundBar).evaluate().isNotEmpty && reader(tester).mine.note('ayah:2:7')?['voice'] != null);
      final v = (await kept())['ayah:2:7']['voice'] as Map<String, dynamic>;
      expect(v['type'], 'audio/mp4');
      expect(v['ms'], greaterThan(700));
      expect(File('${dir.path}/voice/${v['id']}.m4a').existsSync(), isTrue);
      expect(tester.widget<ExactText>(key('note-voice-said')).text, startsWith('تعليق صوتي · '));
      expect(find.bySemanticsLabel('تسجيل جديد بدل هذا'), findsOneWidget);
      expect(find.byType(SoundBar), findsOneWidget);
      await tester.ensureVisible(key('note-voice-del'));
      await tester.pumpAndSettle();
      await tester.tap(key('note-voice-del'));
      await files(tester, () => find.byType(SoundBar).evaluate().isEmpty && !File('${dir.path}/voice/${v['id']}.m4a').existsSync());
      expect((await kept())['ayah:2:7']['del'], isTrue); // (nothing else was written: the note goes with its voice)
      expect(File('${dir.path}/voice/${v['id']}.m4a').existsSync(), isFalse);
    });

    testWidgets('what was written is kept as the window closes, before its moment has come', (tester) async {
      await open(tester);
      await tester.enterText(key('note-text'), 'على عجل');
      await tester.pump(const Duration(milliseconds: 100));
      expect(await kept(), isEmpty);
      reader(tester).close();
      await tester.pumpAndSettle();
      expect(((await kept())['ayah:2:7'] as Map)['t'], 'على عجل');
      expect(reader(tester).mine.note('ayah:2:7'), isNotNull);
      expect(reader(tester).ground.noted.keys, ['ayah:2:7']); // (and its ayah is shaded on the page)
    });

    testWidgets('a word\'s note keeps the word; a surah\'s and a page\'s are kept under their numbers', (tester) async {
      await open(tester, place: word, level: Level.word);
      await write(tester, 'note-text', 'على الكلمة');
      final w = (await kept())['word:2:8:3'] as Map<String, dynamic>;
      expect((w['t'], w['text'], w['page'], w['surah']), ('على الكلمة', 'يَقُولُ', 3, 2));
      expect(reader(tester).ground.noted.keys, ['word:2:8:3']);
      reader(tester).close();
      await tester.pumpAndSettle();

      for (final (level, id, at) in const [(Level.surah, 'surah:2', 'surah:2'), (Level.page, 'page:3', 'page:3')]) {
        reader(tester).open(ayah, level);
        await tester.pumpAndSettle();
        tester.widget<GestureDetector>(key('tab-my-notes-${level.name}')).onTap!();
        await tester.pumpAndSettle();
        await write(tester, 'note-text', 'هنا');
        expect(((await kept())[id] as Map).containsKey('text'), isFalse);
        expect(reader(tester).ground.noted.keys, contains(at));
        reader(tester).close();
        await tester.pumpAndSettle();
      }
    });

    testWidgets('a note there already is shown as it was left, with its days', (tester) async {
      await open(tester, more: withNotes());
      final c = card(tester);
      expect(tester.widget<TextField>(key('note-title')).controller!.text, 'تدبر في الختم');
      expect(tester.widget<TextField>(key('note-text')).controller!.text, startsWith('الختم على القلب'));
      expect(c.tags, ['تدبر', 'القلب']);
      expect(c.colour, '#3fae5a');
      expect(noteDates(c.note!), contains('عُدّل'));
      // (written in again as it stands: nothing changes, not even its time)
      c.flush();
      expect(((await kept())['ayah:2:7'] as Map)['u'], changed);
    });
  });

  group('colour and tags', () {
    testWidgets('the colour is chosen from a list that says which is chosen; «تلقائي» gives the choice back', (tester) async {
      await open(tester);
      await write(tester, 'note-text', 'ملوّن');
      expect(key('note-col-3fae5a'), findsNothing);
      await press(tester, 'note-colour');
      expect(tester.getSemantics(key('note-col-auto')).flagsCollection.isSelected, Tristate.isTrue);
      expect(tester.getSemantics(key('note-col-3fae5a')).flagsCollection.isSelected, Tristate.isFalse);
      await press(tester, 'note-col-3fae5a');
      expect(key('note-col-3fae5a'), findsNothing); // (the list closes on the choice)
      expect(((await kept())['ayah:2:7'] as Map)['col'], '#3fae5a');
      expect(reader(tester).ground.noted['ayah:2:7'], const Color(0xFF3FAE5A));
      expect((tester.widget<Container>(key('note-patch')).decoration! as BoxDecoration).color, const Color(0xFF3FAE5A).withValues(alpha: .55));
      expect(tester.getSemantics(key('note-colour')).value, 'أخضر');

      await press(tester, 'note-colour');
      await press(tester, 'note-col-auto');
      expect(((await kept())['ayah:2:7'] as Map).containsKey('col'), isFalse);
      expect(reader(tester).ground.noted['ayah:2:7'], const Color(0xFFF2C200));
      expect(tester.getSemantics(key('note-colour')).value, NoteCard.auto);
    });

    testWidgets('a tag is added without its # and its extra spaces, once; it waits for the note\'s writing', (tester) async {
      await open(tester);
      await tester.enterText(key('note-tag'), '##تدبر   عميق ');
      await press(tester, 'note-add-tag');
      expect(card(tester).tags, ['تدبر عميق']);
      expect(reader(tester).toastNow, NoteCard.tagWaits);
      expect(await kept(), isEmpty);
      expect(tester.widget<TextField>(key('note-tag')).controller!.text, '');

      await write(tester, 'note-text', 'موسوم');
      expect(((await kept())['ayah:2:7'] as Map)['tags'], ['تدبر عميق']);
      await tester.enterText(key('note-tag'), 'تدبر عميق');
      await tester.testTextInput.receiveAction(TextInputAction.done); // (the keyboard's own «تم» adds it too)
      await tester.pumpAndSettle();
      expect(card(tester).tags, ['تدبر عميق']);
      await tester.enterText(key('note-tag'), 'ثانٍ');
      await press(tester, 'note-add-tag');
      expect(((await kept())['ayah:2:7'] as Map)['tags'], ['تدبر عميق', 'ثانٍ']);

      await press(tester, 'note-untag-تدبر عميق');
      expect(((await kept())['ayah:2:7'] as Map)['tags'], ['ثانٍ']);
      await press(tester, 'note-untag-ثانٍ');
      expect(((await kept())['ayah:2:7'] as Map).containsKey('tags'), isFalse);
    });

    testWidgets('a tag takes its colour, and gives it to a note with no colour of its own', (tester) async {
      await open(
        tester,
        place: const Place(page: 3, surah: 2, ayah: '2:14'),
        more: withNotes(),
      );
      expect(reader(tester).ground.noted['ayah:2:14'], const Color(0xFFE0569B));
      expect((tester.widget<Container>(key('note-tag-القلب')).decoration! as BoxDecoration).color, const Color(0xFFE0569B).withValues(alpha: .35));
      await press(tester, 'note-untag-القلب');
      expect(reader(tester).ground.noted['ayah:2:14'], const Color(0xFFF2C200));
    });

    testWidgets('while a tag is being written, the reader\'s own tags are offered, and a touch takes one', (tester) async {
      await open(
        tester,
        place: const Place(page: 3, surah: 2, ayah: '2:12'),
        more: withNotes(),
      );
      expect(key('note-known-القلب'), findsNothing);
      await tester.ensureVisible(key('note-tag'));
      await tester.tap(key('note-tag'));
      await tester.pumpAndSettle();
      expect(key('note-known-القلب'), findsOneWidget);
      expect(key('note-known-تدبر'), findsOneWidget);
      await tester.enterText(key('note-tag'), 'الق');
      await tester.pumpAndSettle();
      expect(key('note-known-تدبر'), findsNothing);
      await press(tester, 'note-known-القلب');
      expect(card(tester).tags, ['القلب']);
      expect(((await kept())['ayah:2:12'] as Map)['tags'], ['القلب']);
      expect(reader(tester).ground.noted['ayah:2:12'], const Color(0xFFE0569B));
    });
  });

  group('what is done with a note', () {
    testWidgets('«نسخ النص» copies the ayah, the place, the title, the note and who wrote it and when', (tester) async {
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String;
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      await open(tester, more: withNotes());
      await tester.ensureVisible(key('note-copy'));
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await card(tester).copy();
      });
      await tester.pumpAndSettle();
      final v = someNotes['ayah:2:7']!;
      expect(copied, startsWith('﴿'));
      expect(copied, contains('﴾ [سورة البقرة: 7]\n\nتدبر في الختم\n\n${v['t']}\n\n— أحمد · ${noteDates(v)}'));
      expect(copied!.indexOf('﴾'), greaterThan(20)); // (the ayah itself is there)
      expect(reader(tester).toastNow, 'نُسخ النص.');
    });

    testWidgets('«حذف» takes the note away: the boxes are empty, the ayah is no longer shaded', (tester) async {
      await open(tester, more: withNotes());
      expect(reader(tester).ground.noted.keys, contains('ayah:2:7'));
      await press(tester, 'note-delete');
      expect(((await kept())['ayah:2:7'] as Map)['del'], true);
      expect(tester.widget<TextField>(key('note-title')).controller!.text, '');
      expect(tester.widget<TextField>(key('note-text')).controller!.text, '');
      expect(card(tester).tags, isEmpty);
      expect(card(tester).colour, '');
      expect(reader(tester).ground.noted.keys, isNot(contains('ayah:2:7')));
      expect(key('note-delete'), findsNothing);
      expect(key('sheet-share'), findsNothing);
    });

    testWidgets('with «تمييز مواضع التعليقات» off, the page is not shaded for the notes', (tester) async {
      await open(tester, more: withNotes({'iqra-nhl': '0'}));
      expect(reader(tester).ground.noted, isEmpty);
      expect(card(tester).note, isNotNull);
    });
  });

  group('whose name signs the notes', () {
    testWidgets('asked once, as the first note is about to be written; the name is kept and said', (tester) async {
      await open(tester, more: const {'iqra-wmark': ''});
      expect(find.byType(NameWindow), findsNothing);
      await tester.ensureVisible(key('note-text'));
      await tester.tap(key('note-text'));
      await tester.pumpAndSettle();
      expect(find.byType(NameWindow), findsOneWidget);
      expect(await said('author-asked'), '1');
      expect(tester.testTextInput.isVisible, isTrue); // (the name's box is ready to be written in)

      // no name written: the window waits
      await tester.tap(key('name-keep'));
      await tester.pumpAndSettle();
      expect(find.byType(NameWindow), findsOneWidget);

      await tester.enterText(key('name-box'), '  أحمد شمس ');
      await tester.tap(key('name-keep'));
      await tester.pumpAndSettle();
      expect(find.byType(NameWindow), findsNothing);
      expect(await said('author'), 'أحمد شمس');
      expect(reader(tester).mine.author, 'أحمد شمس');
      expect(reader(tester).toastNow, NameWindow.kept('أحمد شمس'));
      // back in the box that was about to be written in, and not asked again
      expect(FocusManager.instance.primaryFocus, tester.widget<TextField>(key('note-text')).focusNode);
      await write(tester, 'note-title', 'عنوان');
      expect(find.byType(NameWindow), findsNothing);
    });

    for (final way in ['name-later', 'name-close', 'back']) {
      testWidgets('the question is put off for good ($way), and the note is written all the same', (tester) async {
        await open(tester, more: const {'iqra-wmark': ''});
        await tester.ensureVisible(key('note-title'));
        await tester.tap(key('note-title'));
        await tester.pumpAndSettle();
        expect(find.byType(NameWindow), findsOneWidget, reason: way);
        if (way == 'back') {
          await tester.binding.handlePopRoute();
        } else {
          await tester.tap(key(way));
        }
        await tester.pumpAndSettle();
        expect(find.byType(NameWindow), findsNothing, reason: way);
        expect(find.byType(PlaceSheet), findsOneWidget, reason: way); // (the note's window stays)
        expect(await said('author'), isNull);
        expect(await said('author-asked'), '1');
        await write(tester, 'note-title', 'بلا اسم');
        expect(find.byType(NameWindow), findsNothing);
        expect(((await kept())['ayah:2:7'] as Map)['title'], 'بلا اسم');
      });
    }

    testWidgets('a reader who has a name is not asked', (tester) async {
      await open(tester, more: const {'iqra-wmark': '', 'iqra-author': 'أحمد'});
      await tester.ensureVisible(key('note-text'));
      await tester.tap(key('note-text'));
      await tester.pumpAndSettle();
      expect(find.byType(NameWindow), findsNothing);
      expect(await said('author-asked'), isNull);
    });
  });

  group('the keyboard', () {
    testWidgets('the window stands in the middle of what the keyboard leaves, never taller than that less 10', (tester) async {
      await open(tester);
      final whole = tester.getRect(find.byType(PlaceSheet));
      expect(whole.height, moreOrLessEquals(844 * .84, epsilon: .01));
      expect(whole.center.dy, moreOrLessEquals(422, epsilon: .01));

      tester.view.viewInsets = const FakeViewPadding(bottom: 600); // (300 points of keyboard on this screen)
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      final up = tester.getRect(find.byType(PlaceSheet));
      expect((up.height, up.top, up.bottom), (534, 5, 539));
      expect(up.width, whole.width);

      // a small keyboard-like inset (a bar of the system) moves nothing
      tester.view.viewInsets = const FakeViewPadding(bottom: 200);
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byType(PlaceSheet)), whole);
    });

    testWidgets('the box being written in is brought to the middle of the window', (tester) async {
      await open(tester, more: withNotes());
      final body = tester.state<ScrollableState>(find.descendant(of: key('sheet-body'), matching: find.byType(Scrollable)).first).position;
      expect(body.pixels, 0);
      tester.view.viewInsets = const FakeViewPadding(bottom: 600);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      body.jumpTo(body.maxScrollExtent);
      await tester.pumpAndSettle();
      await tester.tap(key('note-tag'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      final box = tester.getRect(key('note-tag')), room = tester.getRect(key('sheet-body'));
      // (in the middle, or as near it as the end of what scrolls allows)
      expect(body.pixels == body.maxScrollExtent || (box.center.dy - room.center.dy).abs() < 1, isTrue);
      expect(box.top, greaterThan(room.top));
      expect(box.bottom, lessThan(room.bottom));
    });
  });
}
