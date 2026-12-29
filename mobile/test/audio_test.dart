// Listening and memorising as the reader meets them: «استماع» in a place's window and its own window, the player at
// the foot of the page, the list of reciters, and the window of «الحفظ بالتكرار المتقاطع» with its guide (the web
// app's lisGo, #lisbox, #player, #recpick, #hifz and #hzguide), with a player that makes no sound.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobin/audio/hifz_window.dart';
import 'package:mobin/audio/listen_window.dart';
import 'package:mobin/audio/player_bar.dart';
import 'package:mobin/audio/recitations.dart';
import 'package:mobin/audio/tikrar.dart';
import 'package:mobin/data/store.dart';
import 'package:mobin/mushaf/reader_screen.dart';
import 'package:mobin/sheet/place_sheet.dart';
import 'package:mobin/space/space_window.dart';
import 'package:mobin/ui/colors.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'audio_support.dart';
import 'support.dart';

void main() {
  setUpAll(loadFonts);
  ReaderScreenState reader(WidgetTester tester) => tester.state<ReaderScreenState>(find.byType(ReaderScreen));
  late FakeClock clock;
  late FakeOut out;

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> start(WidgetTester tester, {int page = 1, Size size = const Size(390, 844), Map<String, Object> more = const {}}) async {
    clock = FakeClock();
    out = FakeOut(clock);
    await pumpApp(tester, page: page, size: size, audio: out, clock: () => clock.ms, more: {'iqra-hifz': '{"reciter":"11"}', ...more});
  }

  // Time passes, [step] thousandths of a second at a look (the session's own ticker looks every 40).
  Future<void> run(WidgetTester tester, int ms, {int step = 40}) async {
    for (var t = 0; t < ms; t += step) {
      clock.ms += step;
      if (out.playing && out.ended) out.finish();
      reader(tester).recital.tick();
      await tester.pump();
    }
  }

  Finder key(String k) => find.byKey(ValueKey(k));
  Future<void> press(WidgetTester tester, String k) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300)); // (a box that took the writing has come into view)
    await tester.ensureVisible(key(k));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(key(k));
    await settle(tester);
  }

  Future<void> write(WidgetTester tester, String k, String words) async {
    await tester.ensureVisible(key(k));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(key(k));
    await tester.pump();
    await tester.enterText(find.descendant(of: key(k), matching: find.byType(EditableText)), words);
    FocusManager.instance.primaryFocus?.unfocus(); // (the web app reads a box when it is left)
    await settle(tester);
  }

  String kept(WidgetTester tester, String k, [String or = '']) => reader(tester).recital.store.get(k, or);
  String url(String reciter, int surah) => 'https://example.invalid/recitations/$reciter/${'$surah'.padLeft(3, '0')}.mp3';

  const ayah = Place(page: 1, surah: 1, ayah: '1:2');
  Future<void> listen(WidgetTester tester, {Place place = ayah, Level level = Level.ayah}) async {
    reader(tester).open(place, level);
    await tester.pumpAndSettle();
    await press(tester, 'sheet-listen');
  }

  group('what may be heard of a place', () {
    late Reciter timed, bare;
    final meta = fixtureMeta();
    setUpAll(() async {
      SharedPreferences.setMockInitialValues({});
      final list = await Recitations(fixtureContent(), await Store.open(), api: 'https://fanar.test').reciters();
      timed = list.firstWhere((r) => r.id == '11');
      bare = list.firstWhere((r) => r.id == '135');
    });
    List<String> said(List<ListenEntry> l) => [for (final e in l) '${e.label} ${e.surah}:${e.from}-${e.to}${e.main ? ' main' : ''}${e.off ? ' off' : ''}${e.hifz ? ' hifz' : ''} [${e.kind}]'];

    test('an ayah: the ayah, from it to the end of its surah, the surah, and memorising five ayat from it', () {
      final (l, untimed) = listenEntries(
        level: Level.ayah,
        place: const Place(page: 3, surah: 2, ayah: '2:7'),
        meta: meta,
        reciter: timed,
      );
      expect(untimed, isFalse);
      expect(said(l), ['استمع إلى الآية 2:7-7 main [ayah]', 'استمع من هنا إلى آخر السورة 2:7-286 [toEnd]', 'استمع إلى السورة كاملة 2:1-286 [surah]', 'احفظ ابتداءً من هذه الآية 2:7-11 hifz []']);
      // (a word is heard as its ayah)
      final (w, _) = listenEntries(
        level: Level.word,
        place: const Place(page: 3, surah: 2, ayah: '2:7', word: '2:7:3'),
        meta: meta,
        reciter: timed,
      );
      expect(said(w), said(l));
    });

    test('the last ayah of a surah: nothing comes after it, and the two buttons say why', () {
      final (l, _) = listenEntries(
        level: Level.ayah,
        place: const Place(page: 1, surah: 1, ayah: '1:7'),
        meta: meta,
        reciter: timed,
      );
      expect(said(l), ['استمع إلى الآية 1:7-7 main [ayah]', 'استمع من هنا إلى آخر السورة 1:7-7 off [toEnd]', 'استمع إلى السورة كاملة 1:1-7 [surah]', 'احفظ ابتداءً من هذه الآية 1:7-7 off hifz []']);
      expect([l[1].why, l[3].why], ['هذه آخر آية في السورة.', 'هذه آخر آية في السورة.']);
      // (memorising near the end stops at the end)
      final (near, _) = listenEntries(
        level: Level.ayah,
        place: const Place(page: 1, surah: 1, ayah: '1:5'),
        meta: meta,
        reciter: timed,
      );
      expect([near[3].from, near[3].to], [5, 7]);
    });

    test('a recitation without the ayat\'s moments: the whole surah only', () {
      final (l, untimed) = listenEntries(
        level: Level.ayah,
        place: const Place(page: 3, surah: 2, ayah: '2:7'),
        meta: meta,
        reciter: bare,
      );
      expect(untimed, isTrue);
      expect(said(l), [
        'استمع إلى الآية 2:7-7 off [ayah]',
        'استمع من هنا إلى آخر السورة 2:7-286 off [toEnd]',
        'استمع إلى السورة كاملة 2:1-286 main [surah]',
        'احفظ ابتداءً من هذه الآية 2:7-11 off hifz []',
      ]);
      final (s, _) = listenEntries(level: Level.surah, place: const Place(page: 3, surah: 2), meta: meta, reciter: bare);
      expect(said(s), ['استمع إلى السورة 2:1-286 main [surah]', 'احفظ من هذه السورة 2:1-5 off hifz []']);
    });

    test('a surah: the surah, and memorising its first five ayat (fewer in a shorter surah)', () {
      final (l, untimed) = listenEntries(level: Level.surah, place: const Place(page: 604, surah: 112), meta: meta, reciter: timed);
      expect(untimed, isFalse);
      expect(said(l), ['استمع إلى السورة 112:1-4 main [surah]', 'احفظ من هذه السورة 112:1-4 hifz []']);
    });

    test('a page of one surah: the page, from its top to the end of the surah, the surah', () {
      final (l, _) = listenEntries(level: Level.page, place: const Place(page: 3, surah: 2), meta: meta, reciter: timed);
      expect(said(l), ['استمع إلى الصفحة 2:6-16 main [page]', 'استمع من أول الصفحة إلى آخر السورة 2:6-286 [toEnd]', 'استمع إلى السورة كاملة 2:1-286 [surah]']);
      // (a page that ends with its surah)
      final (f, _) = listenEntries(level: Level.page, place: const Place(page: 1, surah: 1), meta: meta, reciter: timed);
      expect(said(f)[1], 'استمع من أول الصفحة إلى آخر السورة 1:1-7 off [toEnd]');
      expect(f[1].why, 'الصفحة تنتهي بآخر السورة.');
      final (b, untimed) = listenEntries(level: Level.page, place: const Place(page: 3, surah: 2), meta: meta, reciter: bare);
      expect(untimed, isTrue);
      expect(said(b), ['استمع إلى الصفحة 2:6-16 off [page]', 'استمع من أول الصفحة إلى آخر السورة 2:6-286 off [toEnd]', 'استمع إلى السورة كاملة 2:1-286 main [surah]']);
    });

    test('a page that holds several surahs: a button for what it holds of each', () {
      expect(pagePieces(meta, 106), {4: (176, 176), 5: (1, 2)});
      final (l, _) = listenEntries(level: Level.page, place: const Place(page: 106, surah: 4), meta: meta, reciter: timed);
      expect(said(l), ['استمع إلى ما في الصفحة من سورة النساء 4:176-176 main [page]', 'استمع إلى ما في الصفحة من سورة المائدة 5:1-2 []']);
      final (e, _) = listenEntries(level: Level.page, place: const Place(page: 604, surah: 112), meta: meta, reciter: timed);
      expect(said(e), ['استمع إلى سورة الإخلاص 112:1-4 main [page]', 'استمع إلى سورة الفلق 113:1-5 []', 'استمع إلى سورة الناس 114:1-6 []']);
    });
  });

  group('«استماع» in a place\'s window', () {
    testWidgets('opens its own window over the place\'s, on the place; its ×, a touch beside it and the device\'s back close it alone', (tester) async {
      await start(tester);
      await listen(tester);
      expect(reader(tester).listenOpen, isTrue);
      expect(find.byType(ListenWindow), findsOneWidget);
      expect(tester.widget<ListenWindow>(find.byType(ListenWindow)).level, Level.ayah);
      expect(
        [
          for (final k in ['ayah', 'toEnd', 'surah', 'hifz']) key('lis-$k').evaluate().length,
        ],
        [1, 1, 1, 1],
      );
      expect(key('lis-untimed'), findsNothing);
      await press(tester, 'lis-close');
      expect([reader(tester).listenOpen, reader(tester).place], [false, ayah]);

      await press(tester, 'sheet-listen');
      await tester.tapAt(const Offset(195, 12)); // (beside the window)
      await settle(tester);
      expect([reader(tester).listenOpen, reader(tester).place], [false, ayah]);

      await press(tester, 'sheet-listen');
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect([reader(tester).listenOpen, reader(tester).place], [false, ayah]);
      expect(reader(tester).playing, isFalse);
    });

    testWidgets('a button plays what it says: the windows close, the player stands at the foot of the page and the reader\'s choice is kept', (tester) async {
      await start(tester);
      await listen(tester);
      await press(tester, 'lis-ayah');
      final r = reader(tester);
      expect([r.listenOpen, r.place, r.playing], [false, null, true]);
      expect(find.byType(PlayerBar), findsOneWidget);
      final c = r.recital.asked!;
      expect([c.surah, c.from, c.to, c.reciter, c.listen, c.times], [1, 2, 2, '11', true, 1]);
      expect(out.log.first, 'open ${url('11', 1)}');
      expect(out.playing, isTrue);
      expect(kept(tester, 'lact'), 'ayah');
      expect(r.recital.view!.phase, 'استمع');
      // the search button stands over the player, and the page gave the player its room
      final bar = tester.getRect(key('player'));
      expect(bar.bottom, lessThanOrEqualTo(844));
      expect(bar.height, greaterThan(60));

      // it ends by itself at the end of the ayah, and the foot of the page is the page's again
      await run(tester, 30000, step: 200);
      await settle(tester);
      expect(r.playing, isFalse);
      expect(find.byType(PlayerBar), findsNothing);
    });

    // Ahmad, 26 Dec 2026, with a picture of the player under an upright leaf, grey round it: «انظر كذلك للون المحيط للمشغل
    // في وضعية شكل الكتاب».
    testWidgets('in «شكل الكتاب» the player stands on the table, as the leaf does; without it, on the app\'s ground', (tester) async {
      Color ground() => tester.widget<ColoredBox>(key('foot-ground')).color;
      await start(tester, more: {'iqra-book': '1'});
      await listen(tester);
      await press(tester, 'lis-ayah');
      expect(find.byType(PlayerBar), findsOneWidget);
      expect(ground(), MobinColors.light.table);
      expect(tester.getRect(key('foot-ground')).bottom, 844);
      expect(tester.getRect(key('foot-ground')).top, lessThanOrEqualTo(tester.getRect(key('player')).top));
      await expectLater(find.byType(ReaderScreen), matchesGoldenFile('goldens/leaf-001-player.png'));

      await start(tester);
      await listen(tester);
      await press(tester, 'lis-ayah');
      expect(ground(), MobinColors.light.bg);
    });

    // Ahmad, 26 Dec 2026, a picture of two pages held sideways with the player on a grey band: «لا تنس المشغل في الوضع الأفقي».
    testWidgets('two pages of the book on a phone held sideways: the player stands on the table there too', (tester) async {
      tester.view.padding = const FakeViewPadding(top: 48, left: 94, bottom: 40);
      tester.view.viewPadding = const FakeViewPadding(top: 48, left: 94, bottom: 40);
      addTearDown(tester.view.reset);
      await start(tester, size: const Size(844, 390), more: {'iqra-book': '1', 'iqra-mode': '2'});
      await listen(tester);
      await press(tester, 'lis-ayah');
      expect(find.byType(PlayerBar), findsOneWidget);
      expect(tester.widget<ColoredBox>(key('foot-ground')).color, MobinColors.light.table);
      await expectLater(find.byType(ReaderScreen), matchesGoldenFile('goldens/book-side-player.png'));
    });

    testWidgets('the player\'s own buttons: a pause and going on, and the stop', (tester) async {
      await start(tester);
      await listen(tester);
      await press(tester, 'lis-surah');
      final r = reader(tester);
      expect([r.recital.asked!.from, r.recital.asked!.to], [1, 7]);
      await run(tester, 2000);
      await press(tester, 'pl-toggle');
      expect([out.playing, r.recital.paused, r.recital.view!.phase], [false, true, 'متوقف مؤقتًا']);
      await press(tester, 'pl-toggle');
      expect([out.playing, r.recital.paused], [true, false]);
      await press(tester, 'pl-stop');
      expect([out.playing, r.playing], [false, false]);
    });

    testWidgets('«التكرار»: the switch, and the count written beside it (under two switches it off)', (tester) async {
      await start(tester);
      await listen(tester);
      expect(kept(tester, 'lrep', '1'), '1');
      await press(tester, 'lis-repeat');
      expect(kept(tester, 'lrep'), '2');
      await write(tester, 'lis-times', '٥');
      expect([kept(tester, 'lrep'), kept(tester, 'lrepn')], ['5', '5']);
      await press(tester, 'lis-ayah');
      expect(reader(tester).recital.asked!.times, 5);
      expect(reader(tester).recital.view!.rep, 'المرة ١ من ٥');
      await press(tester, 'pl-stop');

      // the count is still there when the window is opened again; one switches the repeating off and keeps the count
      await listen(tester);
      await write(tester, 'lis-times', '1');
      expect([kept(tester, 'lrep'), kept(tester, 'lrepn')], ['1', '5']);
      await press(tester, 'lis-repeat');
      expect(kept(tester, 'lrep'), '5');
    });

    testWidgets('the speed is chosen from a list over the window, kept, and the recitation runs at it', (tester) async {
      await start(tester);
      await listen(tester);
      await press(tester, 'lis-speed');
      expect(reader(tester).listOpen, isTrue);
      // (the device's back closes the list alone)
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect([reader(tester).listOpen, reader(tester).listenOpen], [false, true]);
      await press(tester, 'lis-speed');
      await press(tester, 'choice-1.25');
      expect([reader(tester).listOpen, kept(tester, 'lspeed')], [false, '1.25']);
      await press(tester, 'lis-ayah');
      expect(out.speed, 1.25);
      // (memorising keeps its own speed)
      expect(reader(tester).recital.hz.speed, '1');
    });

    testWidgets('a reciter without the ayat\'s moments: the window says so, and only the whole surah can be heard', (tester) async {
      await start(tester);
      await listen(tester);
      await press(tester, 'lis-reciter');
      expect(reader(tester).listOpen, isTrue);
      await press(tester, 'rp-135');
      expect(reader(tester).listOpen, isFalse);
      expect(reader(tester).recital.hz.reciter, '135');
      expect(jsonDecode(kept(tester, 'hifz'))['reciter'], '135');
      expect(key('lis-untimed'), findsOneWidget);
      await press(tester, 'lis-ayah'); // (dimmed: it does nothing)
      expect([reader(tester).listenOpen, reader(tester).playing], [true, false]);
      await press(tester, 'lis-surah');
      final c = reader(tester).recital.asked!;
      expect([reader(tester).playing, c.reciter, c.from, c.to], [true, '135', 1, 7]);
      expect(reader(tester).recital.view!.left, startsWith('تلاوة غير مزمّنة'));
    });

    testWidgets('«تذكّر إعداداتي»: the button then plays at once the reader\'s last choice, and a small button beside it opens the window', (tester) async {
      await start(tester);
      reader(tester).open(ayah, Level.ayah);
      await tester.pumpAndSettle();
      expect(key('sheet-listen-set'), findsNothing);
      await press(tester, 'sheet-listen');
      await press(tester, 'lis-remember');
      expect(kept(tester, 'lmem'), '1');
      expect(key('sheet-listen-set'), findsOneWidget);
      await press(tester, 'lis-toEnd');
      expect(kept(tester, 'lact'), 'toEnd');
      await press(tester, 'pl-stop');

      reader(tester).open(const Place(page: 1, surah: 1, ayah: '1:4'), Level.ayah);
      await tester.pumpAndSettle();
      await press(tester, 'sheet-listen');
      final r = reader(tester);
      expect([r.listenOpen, r.place, r.playing], [false, null, true]);
      expect(r.toastNow, isNull); // (the player says what plays)
      expect([r.recital.asked!.from, r.recital.asked!.to], [4, 7]);
      await press(tester, 'pl-stop');

      // where the last choice cannot be had (the surah's last ayah), the window's first choice
      reader(tester).open(const Place(page: 1, surah: 1, ayah: '1:7'), Level.ayah);
      await tester.pumpAndSettle();
      await press(tester, 'sheet-listen');
      expect(reader(tester).toastNow, isNull); // (the player says what plays)
      expect([reader(tester).recital.asked!.from, reader(tester).recital.asked!.to], [7, 7]);
      await press(tester, 'pl-stop');

      // the small button opens the window, where the switch can be put back
      reader(tester).open(ayah, Level.ayah);
      await tester.pumpAndSettle();
      await press(tester, 'sheet-listen-set');
      expect([reader(tester).listenOpen, reader(tester).playing], [true, false]);
      await press(tester, 'lis-remember');
      expect(kept(tester, 'lmem'), '0');
      expect(key('sheet-listen-set'), findsNothing);
    });

    testWidgets('«استمرار التلاوة» is kept as the web app keeps it', (tester) async {
      await start(tester);
      await listen(tester);
      await press(tester, 'lis-next');
      expect(kept(tester, 'lnext'), '1');
      await press(tester, 'lis-next');
      expect(kept(tester, 'lnext'), '0');
    });

    testWidgets('a page of several surahs has a button for each', (tester) async {
      await start(tester, page: 604);
      await listen(tester, place: const Place(page: 604, surah: 112), level: Level.page);
      expect(
        [
          for (final k in ['page', 'in-113', 'in-114', 'toEnd', 'surah', 'hifz']) key('lis-$k').evaluate().length,
        ],
        [1, 1, 1, 0, 0, 0],
      );
    });

    testWidgets('«احفظ ابتداءً من هذه الآية» opens the memorising window on five ayat from it', (tester) async {
      await start(tester);
      await listen(tester);
      await press(tester, 'lis-hifz');
      final r = reader(tester);
      expect([r.listenOpen, r.place, r.hifzOpen, r.guideOpen], [false, null, true, false]);
      final c = tester.state<HifzWindowState>(find.byType(HifzWindow)).settings;
      expect([c.surah, c.from, c.to], [1, 2, 6]);
    });
  });

  testWidgets('«أكمل من حيث توقفت»: under the place listened to last stands the one before it, and a press goes on from there', (tester) async {
    clock = FakeClock();
    out = FakeOut(clock);
    final more = {'iqra-hifz': '{"reciter":"11"}', 'iqra-activity': '{"s":{},"lk":{"last":0,"start":0,"end":6,"prev":[3],"done":[[0,2]],"n":0,"t":1}}'};
    await pumpApp(tester, audio: out, clock: () => clock.ms, more: more, ayat: wholeAyat());
    reader(tester).openSpace(SpaceTab.home);
    await settle(tester);
    expect(key('resume-listen'), findsOneWidget);
    expect(find.descendant(of: key('resume-listen-3'), matching: find.text('أكمل السماع السابق')), findsOneWidget);
    expect(find.descendant(of: key('resume-listen-3'), matching: find.textContaining('سورة الفاتحة · الآية ٤')), findsOneWidget);
    await press(tester, 'resume-listen-3');
    expect([reader(tester).recital.asked?.surah, reader(tester).recital.asked?.from, reader(tester).recital.asked?.to], [1, 4, 7]);
    reader(tester).recital.stop();
    await tester.pumpAndSettle();
  });

  group('while a recitation goes', () {
    testWidgets('the page follows the reciter with no turning, and the reciter can be changed from the player: he goes on from the ayah being heard', (tester) async {
      await start(tester, page: 2);
      out.lengths[url('11', 2)] = 1 << 30;
      await listen(tester, place: const Place(page: 2, surah: 2, ayah: '2:4'));
      await press(tester, 'lis-toEnd');
      final r = reader(tester);
      expect([r.page, r.recital.following.value.now], [2, '2:4']);
      for (var i = 0; i < 400 && r.recital.following.value.now != '2:6'; i++) {
        await run(tester, 500, step: 500);
      }
      await settle(tester);
      expect([r.recital.following.value.now, r.page], ['2:6', 3]);
      expect(kept(tester, 'page'), '3');

      // the reciter's name in the player opens the list on the reciter heard
      await press(tester, 'pl-rec');
      expect(r.listOpen, isTrue);
      await press(tester, 'rp-close');
      expect([r.listOpen, r.playing], [false, true]);
    });

    testWidgets('a phone held sideways: the page scrolls to keep the ayah heard in sight', (tester) async {
      clock = FakeClock();
      out = FakeOut(clock);
      await pumpApp(tester, page: 3, size: const Size(844, 390), audio: out, clock: () => clock.ms, more: {'iqra-hifz': '{"reciter":"11"}'});
      out.lengths[url('11', 2)] = 1 << 30;
      await listen(tester, place: const Place(page: 3, surah: 2, ayah: '2:13'));
      await press(tester, 'lis-toEnd');
      final r = reader(tester);
      double scrolled() => tester
          .state<ScrollableState>(
            find.descendant(of: find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('stage-scroll')), matching: find.byType(Scrollable)).first,
          )
          .position
          .pixels;
      await settle(tester);
      expect(scrolled(), greaterThan(100)); // (the ayah is low on the page: the page went up to show it)
      final at = scrolled();
      for (var i = 0; i < 400 && r.recital.following.value.now != '2:14'; i++) {
        await run(tester, 500, step: 500);
      }
      await settle(tester);
      expect(scrolled(), greaterThanOrEqualTo(at));
      final mid = tester.getRect(find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('stage-scroll')));
      final word = r.whereIs('2:14:1')!;
      expect(word.dy, inInclusiveRange(mid.top, mid.bottom));
    });

    testWidgets('another reciter chosen in the player goes on from the ayah being heard, and is kept', (tester) async {
      await start(tester);
      await listen(tester);
      await press(tester, 'lis-surah');
      final r = reader(tester);
      for (var i = 0; i < 400 && r.recital.following.value.now != '1:3'; i++) {
        await run(tester, 200, step: 200);
      }
      expect(r.recital.following.value.now, '1:3');
      // (the player stays and the page over it does not move; Ahmad, 28 Dec 2026)
      final bar = tester.getRect(key('player')), foot = tester.getRect(key('foot-ground')), stood = <bool>{};
      void look() => stood.add(r.playing && r.recital.view != null);
      r.recital.addListener(look);
      await press(tester, 'pl-rec');
      await press(tester, 'rp-131');
      r.recital.removeListener(look);
      expect(
        [stood, tester.getRect(key('player')), tester.getRect(key('foot-ground'))],
        [
          {true},
          bar,
          foot,
        ],
      );
      expect([r.listOpen, r.playing, r.recital.asked!.reciter, r.recital.asked!.from, r.recital.asked!.to], [false, true, '131', 3, 7]);
      expect(out.url, isNot(url('11', 1)));
      expect(r.recital.hz.reciter, '131');
      expect(r.toastNow, isNull); // (the player shows who reads)
    });
  });

  group('«الحفظ بالتكرار المتقاطع»', () {
    HifzWindowState form(WidgetTester tester) => tester.state<HifzWindowState>(find.byType(HifzWindow));
    Future<void> hifz(WidgetTester tester, {Map<String, Object> more = const {}}) async {
      await start(tester, more: more);
      reader(tester).openHifz();
      await settle(tester);
    }

    testWidgets('from the bar the method is explained the first time only; «؟» shows it again; the device\'s back closes the guide, then the window', (tester) async {
      await start(tester);
      final r = reader(tester);
      r.openHifz(first: true);
      await settle(tester);
      expect([r.hifzOpen, r.guideOpen, kept(tester, 'hzguide')], [true, true, '1']);
      await press(tester, 'hzg-ok');
      expect([r.hifzOpen, r.guideOpen], [true, false]);
      await press(tester, 'hz-close');
      expect(r.hifzOpen, isFalse);

      r.openHifz(first: true);
      await settle(tester);
      expect([r.hifzOpen, r.guideOpen], [true, false]);
      await press(tester, 'hz-help');
      expect(r.guideOpen, isTrue);
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect([r.hifzOpen, r.guideOpen], [true, false]);
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(r.hifzOpen, isFalse);
    });

    testWidgets('the line under the form says how long the session is, as the web app counts it', (tester) async {
      await hifz(tester, more: {'iqra-hifz': '{"reciter":"11","surah":1,"from":1,"to":7}'});
      // (the web app's own words for this passage and reciter, 18 Dec 2026)
      expect([form(tester).estimateNow, form(tester).ready], ['١٤ خطوة · ٦٨ مرة · نحو ٣٢ دقيقة', true]);
      await press(tester, 'hz-gap');
      await press(tester, 'choice-manual');
      expect(form(tester).estimateNow, endsWith(' غير زمن ترديدك'));
      expect(form(tester).settings.manual, isTrue);
    });

    testWidgets('the passage is held within its surah, and no count leaves nothing to do', (tester) async {
      await hifz(tester, more: {'iqra-hifz': '{"reciter":"11","surah":1,"from":1,"to":7}'});
      await write(tester, 'hz-from', '٥');
      await write(tester, 'hz-to', '3');
      expect([form(tester).settings.from, form(tester).settings.to], [5, 5]);
      await write(tester, 'hz-to', '40');
      expect([form(tester).settings.from, form(tester).settings.to], [5, 7]);
      await write(tester, 'hz-from', '');
      expect(form(tester).settings.from, 1);
      expect(jsonDecode(kept(tester, 'hifz'))['to'], 7);

      for (final k in ['r1', 'r2', 'r3']) {
        await write(tester, 'hz-$k', '0');
      }
      expect([form(tester).estimateNow, form(tester).ready], ['اجعل أحد أعداد التكرار أكبر من صفر.', false]);
      await press(tester, 'hz-start'); // (dimmed)
      expect([reader(tester).hifzOpen, reader(tester).playing], [true, false]);
      await write(tester, 'hz-r1', '99');
      expect([form(tester).settings.r1, form(tester).ready], [50, true]);
    });

    testWidgets('another surah is taken whole; the kinds of repetition and their example', (tester) async {
      await hifz(tester, more: {'iqra-hifz': '{"reciter":"11","surah":2,"from":20,"to":30}'});
      expect(find.descendant(of: key('hz-max'), matching: find.byType(RichText)), findsWidgets);
      await press(tester, 'hz-surah');
      await press(tester, 'choice-1');
      expect([form(tester).settings.surah, form(tester).settings.from, form(tester).settings.to], [1, 1, 7]); // (the whole of the new surah, as the web app has it)
      await press(tester, 'hz-link');
      await press(tester, 'choice-plain');
      expect(form(tester).settings.link, TikrarKind.plain);
      await press(tester, 'hz-link');
      await press(tester, 'choice-deep');
      expect(form(tester).settings.link, TikrarKind.deep);
      expect(jsonDecode(kept(tester, 'hifz'))['link'], 'deep');
      // the fifth kind, «تراكمي بالربط» (Tikrar 2.1; Ahmad, 26 Dec 2026: «أضيف مستوى جديد من التكرار»): each new passage
      // joined to the one before it only, then the whole; the joinings are counted, as in «بالوصل»
      await press(tester, 'hz-link');
      await press(tester, 'choice-chained');
      expect(form(tester).settings.link, TikrarKind.chained);
      expect(jsonDecode(kept(tester, 'hifz'))['link'], 'chained');
      expect(find.textContaining('١، ٢، ١–٢، ٣، ٢–٣، ثم ١–٣', findRichText: true), findsOneWidget);
      await expectLater(find.byType(ReaderScreen), matchesGoldenFile('goldens/hifz-chained.png'));
      final o = form(tester).settings.tikrar;
      expect(
        [
          for (final s in tikrarPlan(const [TikrarUnit(0, 1000), TikrarUnit(1000, 2500), TikrarUnit(2500, 4000)], o)) '${s.kind}:${s.from}-${s.to}',
        ],
        ['talqin:0-0', 'talqin:1-1', 'wasl:0-1', 'talqin:2-2', 'wasl:1-2', 'sard:0-2'],
      );
    });

    testWidgets('«بالتناوب» has no timed pause (the turn ends when the learner has recited), and listening only hides nothing', (tester) async {
      await hifz(tester, more: {'iqra-hifz': '{"reciter":"11","surah":1,"from":1,"to":7}'});
      await press(tester, 'hz-mode');
      await press(tester, 'choice-turns');
      expect(form(tester).settings.mode, 'turns');
      expect(jsonDecode(kept(tester, 'hifz'))['mode'], 'turns');
      expect(form(tester).estimateNow, contains('غير زمن ترديدك'));
      // (the pause's length is not the learner's to choose here; hiding the passage still is)
      await tester.tap(key('hz-gap'), warnIfMissed: false);
      await settle(tester);
      expect(reader(tester).listOpen, isFalse);
      await press(tester, 'hz-hide');
      expect(form(tester).settings.hide, isTrue);
      await press(tester, 'hz-hide');

      await press(tester, 'hz-mode');
      await press(tester, 'choice-listen');
      expect(form(tester).settings.mode, 'listen');
      // (listening only: no pause to choose, nothing hidden)
      await press(tester, 'hz-hide');
      expect(form(tester).settings.hide, isFalse);
      expect(form(tester).estimateNow, isNot(contains('غير زمن ترديدك')));
    });

    testWidgets('the named sets: kept under a name, applied (the passage stays), and deleted', (tester) async {
      await hifz(tester, more: {'iqra-hifz': '{"reciter":"11","surah":1,"from":2,"to":6,"r1":2,"r2":3,"r3":1,"link":"deep"}'});
      await press(tester, 'hz-set-save');
      expect(reader(tester).toastNow, 'اكتب اسمًا للإعداد أولًا.');
      expect(kept(tester, 'hzsets', '[]'), '[]');

      await tester.enterText(find.descendant(of: key('hz-set-name'), matching: find.byType(EditableText)), ' مراجعة سريعة ');
      await press(tester, 'hz-set-save');
      expect(reader(tester).toastNow, 'حُفظ إعداد «مراجعة سريعة».');
      final sets = jsonDecode(kept(tester, 'hzsets')) as List;
      expect(sets, [
        {'name': 'مراجعة سريعة', 'reciter': '11', 'unit': 1, 'r1': 2, 'r2': 3, 'r3': 1, 'link': 'deep', 'mode': 'repeat', 'gap': '1', 'speed': '1', 'hide': false},
      ]);
      expect(key('hz-set-del'), findsOneWidget);

      // other settings, then the set again: its counts come back and the passage stays
      await write(tester, 'hz-r1', '9');
      await write(tester, 'hz-from', '3');
      // (as in the web app's list, the set already chosen is applied again by leaving it first)
      await press(tester, 'hz-set');
      await press(tester, 'choice-');
      expect(key('hz-set-del'), findsNothing);
      await press(tester, 'hz-set');
      await press(tester, 'choice-0');
      expect(reader(tester).toastNow, 'طُبّق إعداد «مراجعة سريعة».');
      final c = form(tester).settings;
      expect([c.r1, c.r2, c.r3, c.link, c.from, c.to], [2, 3, 1, TikrarKind.deep, 3, 6]);

      // the same name again replaces it
      await write(tester, 'hz-r3', '4');
      await press(tester, 'hz-set-save');
      expect([(jsonDecode(kept(tester, 'hzsets')) as List).length, (jsonDecode(kept(tester, 'hzsets')) as List)[0]['r3']], [1, 4]);

      await press(tester, 'hz-set-del');
      expect(reader(tester).toastNow, 'حُذف إعداد «مراجعة سريعة».');
      expect(kept(tester, 'hzsets'), '[]');
      expect(key('hz-set-del'), findsNothing);
    });

    testWidgets('«ابدأ الحفظ» closes the window and the session begins with its first step', (tester) async {
      await hifz(tester, more: {'iqra-hifz': '{"reciter":"11","surah":1,"from":1,"to":7}'});
      await press(tester, 'hz-start');
      final r = reader(tester);
      expect([r.hifzOpen, r.playing], [false, true]);
      expect(r.recital.steps.length, 14);
      expect([r.recital.asked!.listen, r.recital.view!.phase], [false, 'استمع']);
      expect(r.recital.view!.left, startsWith('الخطوة ١ من ١٤ · الباقي '));
      expect(r.recital.following.value.segWords, isNotEmpty); // (this recitation has its words' moments: the passage is its words)
      await press(tester, 'pl-next');
      expect(r.recital.stepIndex, 1);
      await press(tester, 'pl-prev');
      expect(r.recital.stepIndex, 0);
    });

    testWidgets('a recitation without moments cannot be memorised with: the line says so, and the surah can be heard', (tester) async {
      await hifz(tester, more: {'iqra-hifz': '{"reciter":"135","surah":1,"from":2,"to":4}'});
      expect([form(tester).estimateNow, form(tester).ready], [Recitations.untimed, false]);
      expect(key('hz-listen'), findsOneWidget);
      await press(tester, 'hz-listen');
      final c = reader(tester).recital.asked!;
      expect([reader(tester).hifzOpen, reader(tester).playing, c.listen, c.from, c.to], [false, true, true, 1, 7]);
    });

    testWidgets('the reciters cannot be read: the window says so', (tester) async {
      clock = FakeClock();
      out = FakeOut(clock);
      await pumpApp(
        tester,
        audio: out,
        clock: () => clock.ms,
        content: fixtureContent(down: {'data/recitations.json'}),
      );
      reader(tester).openHifz();
      await settle(tester);
      expect(form(tester).estimateNow, 'تعذّر الاتصال بفنار لجلب القرّاء. تحقق من الاتصال ثم أعد فتح النافذة.');
      expect(form(tester).ready, isFalse);
    });
  });
}
