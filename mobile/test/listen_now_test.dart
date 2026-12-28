// «استماع» in the top bar, the ways of listening (the page, from the page on, a surah, a juz, a hizb or a quarter) and
// the index's listening buttons (Ahmad, 28 Dec 2026), held to the web app's #lisnow and its span functions.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobin/app.dart';
import 'package:mobin/audio/player.dart';
import 'package:mobin/audio/recitations.dart';
import 'package:mobin/audio/span.dart';
import 'package:mobin/data/mine.dart';
import 'package:mobin/data/store.dart';
import 'package:mobin/mushaf/reader_screen.dart';
import 'package:mobin/ui/bar_order.dart';
import 'package:mobin/ui/exact_text.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'audio_support.dart';
import 'support.dart';

void main() {
  final meta = fixtureMeta();

  group('the places of the mushaf', () {
    test('an ayah\'s place and the ayah at a place', () {
      expect([meta.placeOf('1:1'), meta.placeOf('2:1'), meta.placeOf('114:6')], [0, 7, 6235]);
      expect([meta.ayahAt(0), meta.ayahAt(6), meta.ayahAt(7), meta.ayahAt(6235)], [(1, 1), (1, 7), (2, 1), (114, 6)]);
    });

    test('a page, from a page on, and the parts, each up to the ayah before the next', () {
      (String, (int, int), (int, int)) of(Span s) => (s.name, meta.ayahAt(s.a), meta.ayahAt(s.b));
      expect(of(Span.page(meta, 3)), ('الصفحة ٣', (2, 6), (2, 16)));
      expect(of(Span.from(meta, 3)), ('من ص ٣', (2, 6), (2, 286)));
      expect(of(Span.from(meta, 604)), ('من ص ٦٠٤', (112, 1), (114, 6)));
      expect(of(Span.part(meta, 'الجزء ١', meta.juz, 0)), ('الجزء ١', (1, 1), (2, 141)));
      expect(of(Span.part(meta, 'الجزء ٣٠', meta.juz, 29)), ('الجزء ٣٠', (78, 1), (114, 6)));
      expect([Span.page(meta, 3).many(meta), Span.part(meta, '', meta.juz, 0).many(meta)], [false, true]);
    });
  });

  group('playing a stretch', () {
    late Store store;
    late FakeClock clock;
    late FakeOut out;
    late Recital r;
    final said = <String>[];
    Future<void> settle() async {
      for (var i = 0; i < 8; i++) {
        await Future<void>.delayed(Duration.zero);
      }
    }

    // to the end of what plays now
    Future<void> end() async {
      final a = r.asked!, i = '${a.surah} ${a.from} ${a.run} ${a.span?.run} ${a.span?.page}';
      clock.ms += 3600000;
      out.finish();
      out.onEnded?.call();
      await settle();
      if (r.asked != null) expect('${r.asked!.surah} ${r.asked!.from} ${r.asked!.run} ${r.asked!.span?.run} ${r.asked!.span?.page}', isNot(i));
    }

    setUp(() async {
      SharedPreferences.setMockInitialValues({'iqra-hifz': '{"reciter":"11"}'});
      store = await Store.open();
      clock = FakeClock();
      out = FakeOut(clock);
      said.clear();
      r = Recital(
        recitations: Recitations(fixtureContent(), store, api: 'https://fanar.test'),
        store: store,
        meta: meta,
        out: out,
        mine: Mine(store),
        say: said.add,
        clock: () => clock.ms,
        ticking: false,
      );
    });
    tearDown(() => r.dispose());
    List<int> now() => [r.asked!.surah, r.asked!.from, r.asked!.to];

    test('the page alone: its ayat, its name, once, and nothing said over the page', () async {
      await r.listenSpan(Span.page(meta, 3));
      await settle();
      expect(now(), [2, 6, 16]);
      expect([r.view!.step, r.view!.rep, r.view!.left.startsWith('الباقي من السورة')], ['الصفحة ٣', '', false]);
      await end();
      expect([r.on, said], [false, isEmpty]);
    });

    test('the page twice, then the pages after it', () async {
      await r.listenSpan(Span.page(meta, 2).asked(times: 2, next: true));
      await settle();
      expect([...now(), r.view!.rep], [2, 1, 5, 'المرة ١ من ٢']);
      await end();
      expect([r.view!.step, r.view!.rep], ['الصفحة ٢', 'المرة ٢ من ٢']);
      await end();
      expect([...now(), r.view!.step, r.view!.rep], [2, 6, 16, 'الصفحة ٣', 'المرة ١ من ٢']);
    });

    test('a stretch over two surahs: part after part, the whole of it again, then its end', () async {
      final span = Span('الجزء ١', meta.placeOf('1:5'), meta.placeOf('2:4'));
      await r.listenSpan(span.asked(times: 2));
      await settle();
      expect([...now(), r.view!.step, r.view!.rep], [1, 5, 7, 'الجزء ١ · الفاتحة', 'المرة ١ من ٢']);
      expect(r.view!.left, startsWith('الباقي من السورة'));
      await end();
      expect([...now(), r.view!.step], [2, 1, 4, 'الجزء ١ · البقرة']);
      await end();
      expect([...now(), r.view!.rep], [1, 5, 7, 'المرة ٢ من ٢']);
      await end();
      await end();
      expect([r.on, said], [false, isEmpty]);
    });

    test('from the page on, going on: the surah after it, as many times, then the next', () async {
      await r.listenSpan(Span.from(meta, 1).asked(next: true));
      await settle();
      expect([...now(), r.view!.step], [1, 1, 7, 'من ص ١']);
      await end();
      expect([...now(), r.asked!.span, r.asked!.next, r.view!.step], [2, 1, 286, null, true, 'استماع · سورة البقرة']);
    });

    test('some of a surah\'s ayat twice, then the rest of it and the next surah, once each', () async {
      await r.listenSpan(Span.ayat(meta, 1, 2, 4).asked(times: 2, next: true));
      await settle();
      expect([...now(), r.view!.step, r.view!.rep], [1, 2, 4, 'الفاتحة ٢–٤', 'المرة ١ من ٢']);
      await end();
      expect([...now(), r.view!.rep], [1, 2, 4, 'المرة ٢ من ٢']);
      await end();
      expect([...now(), r.asked!.span, r.asked!.times], [1, 5, 7, null, 1]);
      await end();
      expect([...now(), r.asked!.times, r.asked!.next], [2, 1, 286, 1, true]);
    });

    test('some of a surah\'s ayat without going on: heard, then it ends', () async {
      await r.listenSpan(Span.ayat(meta, 1, 2, 4));
      await settle();
      await end();
      expect([r.on, said], [false, isEmpty]);
    });

    test('a surah asked for from the window goes on or not by the window\'s own word', () async {
      store.set('lnext', '1');
      await r.listenSurah(1, next: false);
      await settle();
      await end();
      expect(r.on, isFalse);
    });

    test('a reciter without moments chosen meanwhile: the whole surah, and no stretch', () async {
      await r.listenSpan(Span('من ص ١', meta.placeOf('1:3'), meta.placeOf('1:7'), next: true));
      await settle();
      await r.changeReciter('135');
      await settle();
      expect([...now(), r.asked!.span, r.view!.step], [1, 1, 7, null, 'استماع · سورة الفاتحة كاملة']);
      await end();
      expect(r.on, isFalse);
    });
  });

  test('a bar order kept before «استماع» gains it after «تسميع», where there is room', () async {
    Future<BarOrder> read(List<String> on, List<String> off, {bool phone = true}) async {
      SharedPreferences.setMockInitialValues({
        'iqra-bar-${phone ? 'phone' : 'wide'}': jsonEncode({'on': on, 'off': off}),
      });
      return BarOrder.read(await Store.open(), phone: phone);
    }

    expect((await read(['ts-go', 'bar-idx', 'me-open', 'hifz-open', 'marks-go', 'theme-go', 'set-open'], ['find-open'])).on, [
      'ts-go',
      'lis-go',
      'bar-idx',
      'me-open',
      'hifz-open',
      'marks-go',
      'theme-go',
      'set-open',
    ]);
    expect((await read(['bar-idx', 'set-open'], ['ts-go', 'me-open'])).on, ['bar-idx', 'hifz-open', 'lis-go', 'marks-go', 'theme-go', 'set-open']);
    final o = await read(['bar-idx', 'set-open'], ['lis-go']);
    expect([o.on.contains('lis-go'), o.off.contains('lis-go')], [false, true]); // (put away by the reader)
  });

  group('the window', () {
    setUpAll(loadFonts);
    Finder key(String k) => find.byKey(ValueKey(k));
    ReaderScreenState reader(WidgetTester tester) => tester.state(find.byType(ReaderScreen));
    late FakeClock clock;
    late FakeOut out;
    Future<void> press(WidgetTester tester, String k) async {
      await Scrollable.ensureVisible(tester.element(key(k)), alignment: .5); // (not under a title that stays at the top)
      await tester.pumpAndSettle();
      await tester.tap(key(k));
      await tester.pumpAndSettle();
    }

    Future<void> open(
      WidgetTester tester, {
      int page = 3,
      String reciter = '11',
      Map<String, Object> more = const {},
      Size size = const Size(390, 844),
      Brightness brightness = Brightness.light,
    }) async {
      clock = FakeClock();
      out = FakeOut(clock);
      await pumpApp(tester, page: page, size: size, brightness: brightness, audio: out, clock: () => clock.ms, more: {'iqra-wmark': '', 'iqra-hifz': '{"reciter":"$reciter"}', ...more});
      reader(tester).recital.recitations; // (Fanar's answers come from the tests' own files)
      await press(tester, 'lis-go');
    }

    String sum(WidgetTester tester) => tester.widget<ExactText>(find.descendant(of: key('ln-sum'), matching: find.byType(ExactText))).text;
    String kept(WidgetTester tester) => reader(tester).widget.store.get('lnow', '');

    testWidgets('opens on the page\'s surah; each choice says what will be heard, and is kept', (tester) async {
      await open(tester);
      expect(reader(tester).listenNowOpen, isTrue);
      expect(sum(tester), matches(RegExp(r'^تُسمع سورة البقرة مرة واحدة \(.+\)\.$')));
      await press(tester, 'ln-page');
      expect(sum(tester), startsWith('تُسمع الصفحة ٣ مرة واحدة ('));
      await press(tester, 'ln-more');
      await press(tester, 'ln-next');
      expect(find.text('لكل صفحة'), findsOneWidget);
      expect(sum(tester), endsWith('، ثم الصفحة ٤ وما بعدها كذلك.'));
      expect(jsonDecode(kept(tester)), {'what': 'page', 'times': 2, 'next': true});
      await press(tester, 'ln-from');
      expect(sum(tester), startsWith('تُسمع التلاوة من ص ٣ إلى آخر سورة البقرة مرتين ('));
      expect(sum(tester), endsWith('، ثم سورة آل عمران وما بعدها كذلك.'));
      await press(tester, 'ln-play');
      final r = reader(tester);
      expect([r.listenNowOpen, r.playing, r.toastNow, r.recital.view!.step], [false, true, null, 'من ص ٣']);
      expect([r.recital.asked!.from, r.recital.asked!.to, r.recital.asked!.times], [6, 286, 2]);
    });

    testWidgets('some of the surah\'s ayat: the numbers follow the surah, are kept inside it, and are what is played', (tester) async {
      await open(tester);
      String field(String k) => tester.widget<TextField>(key(k)).controller!.text;
      Future<void> write(String k, String v) async {
        await Scrollable.ensureVisible(tester.element(key(k)), alignment: .5);
        await tester.pumpAndSettle();
        await tester.enterText(key(k), v);
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
      }

      expect([field('ln-fa'), field('ln-ta')], ['١', '٢٨٦']);
      expect(find.text('سورة البقرة كاملة'), findsOneWidget);
      await write('ln-fa', '255');
      await write('ln-ta', '٢٥٧');
      expect(sum(tester), startsWith('تُسمع سورة البقرة، الآيات ٢٥٥–٢٥٧، مرة واحدة ('));
      expect(jsonDecode(kept(tester)), {
        'what': 'surah',
        'rg': [2, 255, 257],
        'times': 1,
        'next': false,
      });
      await write('ln-ta', '999');
      expect([field('ln-fa'), field('ln-ta')], ['٢٥٥', '٢٨٦']);
      await write('ln-ta', '100'); // (before the beginning: the beginning gives way)
      expect([field('ln-fa'), field('ln-ta')], ['١', '١٠٠']);
      await press(tester, 'ln-pick');
      await tester.tap(key('choice-1'));
      await tester.pumpAndSettle();
      expect([field('ln-fa'), field('ln-ta'), jsonDecode(kept(tester))['rg']], ['١', '٧', null]);
      await write('ln-fa', '3');
      await press(tester, 'ln-more');
      await press(tester, 'ln-next');
      expect(find.text('للآيات المختارة وحدها'), findsOneWidget);
      await write('ln-ta', '5');
      expect(sum(tester), endsWith('، ثم ما بعدها.'));
      await press(tester, 'ln-play');
      final r = reader(tester).recital;
      expect([r.view!.step, r.view!.rep, r.asked!.surah, r.asked!.from, r.asked!.to], ['الفاتحة ٣–٥', 'المرة ١ من ٢', 1, 3, 5]);
    });

    testWidgets('another surah, from the list; and a page once with the pages after it is played as one', (tester) async {
      await open(tester);
      await press(tester, 'ln-pick');
      await tester.tap(key('choice-1'));
      await tester.pumpAndSettle();
      expect(sum(tester), startsWith('تُسمع سورة الفاتحة مرة واحدة'));
      await press(tester, 'ln-play');
      expect(reader(tester).recital.asked!.surah, 1);
      reader(tester).recital.stop();
      await tester.pumpAndSettle();
      await press(tester, 'lis-go');
      await press(tester, 'ln-page');
      await press(tester, 'ln-next');
      await press(tester, 'ln-play');
      expect([reader(tester).recital.view!.step, reader(tester).recital.asked!.span!.next], ['من ص ١', true]);
    });

    testWidgets('a reciter without moments: the page cannot be chosen, and it is said why', (tester) async {
      await open(tester, page: 1, reciter: '135', more: {'iqra-lnow': '{"what":"page"}'});
      expect(key('ln-untimed'), findsOneWidget);
      expect(sum(tester), startsWith('تُسمع سورة الفاتحة'));
      await press(tester, 'ln-from');
      expect(sum(tester), startsWith('تُسمع سورة الفاتحة'));
    });

    testWidgets('the index: a button beside each surah, juz, hizb and quarter plays at once', (tester) async {
      await open(tester);
      reader(tester).close();
      reader(tester).setIndex(true);
      await tester.pumpAndSettle();
      out.lengths['https://example.invalid/recitations/11/002.mp3'] = 8000000;
      await press(tester, 'hear-surah-2');
      final r = reader(tester);
      expect([r.indexOpen, r.recital.view!.step, r.recital.asked!.next], [false, 'استماع · سورة البقرة', false]);
      r
        ..recital.stop()
        ..setIndex(true);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('الأحزاب'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('استمع إلى الربع الثاني من الحزب ١'), findsOneWidget);
      await press(tester, 'hear-rub-1-2');
      expect([r.recital.view!.step, r.recital.asked!.surah, r.recital.asked!.from, r.recital.asked!.to], ['الربع ٢ من الحزب ١', 2, 26, 43]);
      // a reciter without moments is not asked for part of a surah
      r.recital
        ..stop()
        ..keep(r.recital.hz.copyWith(reciter: '135'));
      r.setIndex(true);
      await tester.pumpAndSettle();
      await press(tester, 'hear-hizb-1');
      expect([r.playing, r.toastNow], [false, matches('غير مزمّنة، فتُسمع منها السورة كاملة فقط')]);
      // a word said stands over the bar, not over the page
      expect(tester.getRect(find.text(r.toastNow!)).bottom, lessThan(80));
      await tester.pump(const Duration(seconds: 8));
    });

    for (final (name, size, dark) in const [
      ('listen-now', Size(390, 844), false),
      ('listen-now-dark', Size(390, 844), true),
      ('listen-now-narrow', Size(320, 640), false),
      ('listen-now-sideways', Size(844, 390), false),
    ]) {
      testWidgets(name, (tester) async {
        await open(tester, size: size, brightness: dark ? Brightness.dark : Brightness.light);
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/$name.png'));
      });
    }
  });
}
