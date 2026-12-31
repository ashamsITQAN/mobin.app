// The recitation heard in the app (lib/audio/player.dart), with a player that makes no sound and a clock the test
// moves: listening and the memorising session as the web app runs them (its startSession, act, tick, togglePlay,
// jumpStep, the reciter changed in the player, and the listening khatma).
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobin/audio/player.dart';
import 'package:mobin/audio/recitations.dart';
import 'package:mobin/audio/tikrar.dart';
import 'package:mobin/data/mine.dart';
import 'package:mobin/data/stats.dart';
import 'package:mobin/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'audio_support.dart';
import 'support.dart';

void main() {
  late Store store;
  late FakeClock clock;
  late FakeOut out;
  late Recital r;
  final said = <String>[], ayat = <String>[], pages = <int>[], awake = <bool>[], down = <String>{};

  Future<void> settle() async {
    for (var i = 0; i < 6; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  // Time passes, 40 thousandths of a second at a look, as the session's own ticker has it.
  Future<void> run(int ms) async {
    for (var t = 0; t < ms; t += 40) {
      clock.ms += 40;
      if (out.playing && out.ended) out.finish();
      r.tick();
      await settle();
    }
  }

  Future<void> make([Map<String, Object> kept = const {}]) async {
    SharedPreferences.setMockInitialValues(kept);
    store = await Store.open();
    clock = FakeClock();
    out = FakeOut(clock);
    said.clear();
    ayat.clear();
    pages.clear();
    awake.clear();
    down.clear();
    r = Recital(
      recitations: Recitations(fixtureContent(down: down), store, api: 'https://fanar.test'),
      store: store,
      meta: fixtureMeta(),
      out: out,
      mine: Mine(store),
      say: said.add,
      onAyah: (s, a) => ayat.add('$s:$a'),
      onPage: pages.add,
      awake: awake.add,
      clock: () => clock.ms,
      ticking: false,
    );
  }

  setUp(make);
  tearDown(() => r.dispose());

  const fatiha = Hz(surah: 1, from: 1, to: 7, reciter: '11');
  Hz listen(int from, int to, {int surah = 1, String reciter = '11', int times = 1}) => Hz(surah: surah, from: from, to: to, reciter: reciter, mode: 'listen', listen: true, times: times);
  String track(String reciter, int surah) => 'https://fanar.test/recitations/$reciter/?page=$surah&page_size=1';

  group('the settings', () {
    test('are the web app\'s own, under its key and in its shape', () async {
      expect(jsonEncode(const Hz().toJson()), '{"surah":1,"from":1,"to":7,"reciter":"","unit":1,"r1":5,"r2":5,"r3":3,"link":"linked","mode":"repeat","gap":"1","speed":"1","hide":false}');
      await make({'iqra-hifz': '{"surah":2,"from":3,"to":9,"reciter":"11","unit":"g","r1":2,"r2":0,"r3":1,"link":"deep","mode":"listen","gap":"manual","speed":"1.25","hide":true}'});
      final c = r.hz;
      expect([c.surah, c.from, c.to, c.reciter, c.unit, c.r1, c.r2, c.r3], [2, 3, 9, '11', 0, 2, 0, 1]);
      expect([c.link, c.mode, c.gap, c.speed, c.hide], [TikrarKind.deep, 'listen', 'manual', '1.25', true]);
      r.keep(c.copyWith(reciter: '131', unit: 3));
      expect(jsonDecode(store.get('hifz', '{}')), {...c.toJson(), 'reciter': '131', 'unit': 3});
    });

    test('the names kept before the four kinds of repetition, and taking turns when it was a pause, are still read', () {
      expect(
        [
          for (final v in ['plain', 'cumulative', 'linked', 'deep', 'chained', 'none', 'prev', 'cum', 'x', null]) Hz.kindOf(v).name,
        ],
        ['plain', 'cumulative', 'linked', 'deep', 'chained', 'plain', 'linked', 'linked', 'linked', 'linked'],
      );
      final c = Hz.parse('{"gap":"ql","link":"prev"}');
      expect([c.mode, c.gap, c.link, c.manual], ['turns', '1', TikrarKind.linked, true]);
      expect(Hz.parse('not json').toJson(), const Hz().toJson());
    });

    test('the pause, the speed and the counts reach the method', () {
      final o = const Hz(r1: 2, r2: 3, r3: 4, link: TikrarKind.deep, gap: '1.5', speed: '0.75').tikrar;
      expect([o.talqin, o.wasl, o.sard, o.kind, o.gap, o.speed, o.listen], [2, 3, 4, TikrarKind.deep, 1.5, .75, false]);
      expect(const Hz(gap: 'manual').tikrar.manual, isTrue);
      expect(const Hz(mode: 'turns').tikrar.manual, isTrue);
      expect(const Hz(mode: 'listen').tikrar.listen, isTrue);
    });

    test('how many times to hear: 1 to 99, in either kind of figures', () {
      expect(
        [
          for (final v in ['3', '٧', '١٢', '0', '', 'x', '250', ' 4 ', '2.9']) timesOf(v),
        ],
        [3, 7, 12, 1, 1, 1, 99, 4, 2],
      );
    });

    test('a length of time is said to the minute', () {
      expect(
        [
          for (final ms in [0, 29999, 30000, 89999, 90000, 3 * 60000, 10 * 60000, 11 * 60000, 59 * 60000, 60 * 60000, 135 * 60000]) clockWords(ms),
        ],
        ['أقل من دقيقة', 'أقل من دقيقة', 'دقيقة واحدة', 'دقيقة واحدة', '٢ دقيقة', '٣ دقائق', '١٠ دقائق', '١١ دقيقة', '٥٩ دقيقة', '١ س ٠ د', '٢ س ١٥ د'],
      );
    });
  });

  group('the passages of a session', () {
    late Track t1, t2;
    late Fine f1, f2;
    setUp(() async {
      final rec = Recitations(fixtureContent(), store, api: 'https://fanar.test');
      t1 = await rec.track('11', 1);
      t2 = await rec.track('11', 2);
      f1 = (await rec.fine('11', 1))!;
      f2 = (await rec.fine('11', 2))!;
    });

    test('whole ayat, one or several at a time; the last holds what is left', () {
      final one = SessionPlan(fatiha.copyWith(from: 2, to: 4), t1, null).steps(fatiha.tikrar);
      expect(
        [for (final s in one) '${s.kind} ${s.label} x${s.reps} ${s.st}-${s.en}'],
        [
          'talqin الآية ٢ x5 10500-14720',
          'talqin الآية ٣ x5 15450-18530',
          'wasl الآيات ٢–٣ x5 10500-18530',
          'talqin الآية ٤ x5 19210-22540',
          'wasl الآيات ٢–٤ x5 10500-22540',
          'sard الآيات ٢–٤ x3 10500-22540',
        ],
      );
      final three = SessionPlan(fatiha.copyWith(unit: 3), t1, null).steps(const Hz(r2: 0, r3: 0).tikrar);
      expect([for (final s in three) '${s.label} ${s.a}-${s.b}'], ['الآيات ١–٣ 1-3', 'الآيات ٤–٦ 4-6', 'الآية ٧ 7-7']);
    });

    test('the first ayah of a surah is heard from the start of its file, with the basmalah before it', () {
      expect([withBasmala(2, 1), withBasmala(1, 1), withBasmala(9, 1), withBasmala(2, 2)], [true, false, false, false]);
      final c = const Hz(surah: 2, from: 1, to: 2, reciter: '11');
      expect([for (final u in SessionPlan(c, t2, null).units) '${u.start}-${u.end}'], ['0-12250', '12990-18750']);
      expect(SessionPlan(fatiha, t1, null).units.first.start, 5610); // (al-Fatihah's basmalah is its first ayah)
    });

    test('the reciter\'s own stops, each named by its place in its ayah', () {
      final c = const Hz(surah: 2, from: 6, to: 7, reciter: '11', unit: 0, r1: 1, r2: 1, r3: 1);
      final steps = SessionPlan(c, t2, f2).steps(c.tikrar);
      expect(
        [for (final s in steps) '${s.kind} ${s.label}'],
        [
          'talqin الآية ٦ · الجملة ١ من ١',
          'talqin الآية ٧ · الجملة ١ من ٢',
          'wasl من الآية ٦ إلى الآية ٧',
          'talqin الآية ٧ · الجملة ٢ من ٢',
          'wasl من الآية ٦ إلى الآية ٧',
          'sard من الآية ٦ إلى الآية ٧',
        ],
      );
      final seven = const Hz(surah: 2, from: 7, to: 7, reciter: '11', unit: 0, r1: 1, r2: 1, r3: 0);
      expect([for (final s in SessionPlan(seven, t2, f2).steps(seven.tikrar)) s.label], ['الآية ٧ · الجملة ١ من ٢', 'الآية ٧ · الجملة ٢ من ٢', 'الآية ٧ · الجمل ١–٢']);
      // the first stop of a surah's first ayah starts with the file; without the words' moments, stops are ayat
      expect(SessionPlan(const Hz(surah: 2, from: 1, to: 1, unit: 0), t2, f2).units.first.start, 0);
      expect(SessionPlan(fatiha.copyWith(unit: 0), t1, null).phrases, isFalse);
      expect(f1.groups.length, 7);
    });
  });

  test('Fateh\'s prompt: the phrase that begins with the word, from it to the phrase\'s end, once; nothing when it is not ready', () async {
    var ready = false, still = true;
    out.lengths['https://example.invalid/recitations/11/002.mp3'] = 200000;
    await r.phrase(2, 7, 3, ready: () => ready, still: () => still);
    expect(out.log, ['open https://example.invalid/recitations/11/002.mp3']); // (the file is made ready, no sound)
    ready = true;
    out.log.clear();
    final going = r.phrase(2, 7, 3, ready: () => ready, still: () => still);
    await Future<void>.delayed(const Duration(milliseconds: 60));
    // the reciter chosen has none, so the first timed word by word in the surah: from word 3 to the end of its phrase
    expect(out.log, ['seek 69640', 'play']);
    // (and a hundred past it; from the middle of a phrase it starts on the word itself)
    clock.ms += 73140 - 69640 - 100;
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(out.playing, isTrue);
    clock.ms += 300;
    await going;
    expect(out.playing, isFalse);
    expect(out.log.last, 'pause@73340');
    // the last phrase of an ayah, and one stopped by the sitting's end
    out.log.clear();
    final next = r.phrase(2, 7, 7, ready: () => true, still: () => still);
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(out.log, ['seek 73530', 'play']); // (this word begins its phrase: a hundred before it)
    still = false;
    await next;
    expect(out.playing, isFalse);
    expect(r.on, isFalse);
  });

  group('the room round a passage', () {
    const at = {1: (5000, 9000), 2: (9500, 12000), 3: (12120, 15000), 4: (15000, 18000), 5: (17950, 20000)};

    test('a hundred each way, at most half the silence beside it, and none where the voices touch or overlap', () {
      expect(padRound(at, null, 9500, 12000), (100, 60));
      expect(padRound(at, null, 12120, 15000), (60, 0));
      expect(padRound(at, null, 15000, 18000), (0, 0));
      expect(padRound(at, null, 17950, 20000), (0, 100)); // (nothing after the last)
      expect(padRound(at, null, 9500, 15000), (100, 0)); // (what lies inside the passage is not beside it)
    });

    test('before the first ayah, where the surah\'s opening lies, 50; from the start of the file, and without moments, none', () {
      expect(padRound(at, null, 5000, 9000), (50, 100));
      expect(padRound(at, null, 0, 9000), (0, 100));
      expect(padRound(null, null, 0, 9000), (0, 0));
    });

    test('a phrase looks to the phrases beside it, within its ayah too', () {
      final fine = Fine(words: const {}, count: const {}, groups: [Breath(9500, 10500, 2, 2, 1), Breath(10540, 11200, 2, 2, 2), Breath(11200, 12000, 2, 2, 3)]);
      expect(padRound(at, fine, 9500, 10500), (100, 20));
      expect(padRound(at, fine, 10540, 11200), (20, 0));
      expect(padRound(at, fine, 11200, 12000), (0, 60));
    });
  });

  group('listening', () {
    test('to one ayah: the bar\'s words, the ayah, the breath and the word lit, and its end', () async {
      await r.start(listen(2, 2));
      await settle();
      expect(r.on, isTrue);
      expect(out.log, ['open https://example.invalid/recitations/11/001.mp3', 'seek 10400', 'play']);
      expect(awake, [true]);
      final v = r.view!;
      expect([v.step, v.phase, v.say, v.rep, v.left], ['استماع · الآية ٢', 'استمع', false, '', 'الباقي أقل من دقيقة']);
      expect([v.button, v.sign, v.reciting, v.first, v.last], ['إيقاف مؤقت', 'pause', false, true, true]);
      expect(v.reciter, 'بدر التركي');
      expect(out.said, ('سورة الفاتحة', 'بدر التركي · الآية ٢'));
      // at its start: the ayah, its first word, and the whole of the reciter's breath
      var f = r.following.value;
      expect([f.now, f.word, f.seg, f.segWords, f.hide], ['1:2', '1:2:1', isEmpty, isEmpty, false]);
      expect(f.breath, {'1:2:1', '1:2:2', '1:2:3', '1:2:4'});
      expect(ayat, ['1:2']);
      await run(1520); // 11920: the third word
      f = r.following.value;
      expect([f.now, f.word], ['1:2', '1:2:3']);
      expect(r.fill.value, closeTo(1420 / 4220, .001));
      await run(2920); // to a hundred past 14720 (looked at every 40, so up to 30 early)
      expect(r.on, isFalse);
      expect(said, isEmpty);
      expect(awake, [true, false]);
      expect(r.following.value.isEmpty, isTrue);
      expect(out.playing, isFalse);
      expect(out.log.last, 'pause@14800');
    });

    test('from an ayah to the end of the surah: the ayah lit moves on, and the page is told', () async {
      await r.start(listen(5, 7));
      await settle();
      expect(r.view!.step, 'استماع · الآيات ٥–٧');
      await run(6000); // 29270
      expect(r.following.value.now, '1:6');
      await run(5000); // 34270
      expect(r.following.value.now, '1:7');
      expect(ayat, ['1:5', '1:6', '1:7']);
      await run(13000);
      expect(r.on, isFalse);
    });

    test('between two ayat the one just heard stays lit, with no word of a breath', () async {
      await r.start(listen(1, 2));
      await settle();
      await run(4240); // 9800: after ayah 1 (to 9570), before ayah 2 (from 10500)
      final f = r.following.value;
      expect([f.now, f.breath, f.word], ['1:1', isEmpty, '1:1:4']);
    });

    test('is counted: each ayah once a session, and the time of sound; memorising is a sitting of its own', () async {
      final st = stats = Stats(store, MockClient((_) async => http.Response('', 200)), letters: () async => const []);
      addTearDown(() => stats = null);
      num count(String k) => (((jsonDecode(store.get('statq', '{}')) as Map).values.single as Map)['e'] as Map)[k] as num? ?? 0;
      await r.start(listen(1, 2, times: 2));
      final from = clock.ms;
      await run(60000);
      expect(r.on, isFalse);
      expect(count('ah'), 2);
      expect(count('ls'), greaterThan(4));
      expect(count('ls'), lessThan((clock.ms - from) / 1000));
      expect(count('rp'), 0);
      await r.start(fatiha.copyWith(from: 2, to: 3));
      expect(count('rp'), 1);
      expect(st.system, '');
    });

    test('several times: «المرة ٢ من ٣», the same file from the passage\'s start', () async {
      await r.start(listen(2, 2, times: 3).copyWith(run: 1));
      await settle();
      expect(r.view!.rep, 'المرة ١ من ٣');
      await run(4440);
      expect([r.on, r.view!.rep], [true, 'المرة ٢ من ٣']);
      expect(out.log.where((l) => l.startsWith('seek')), ['seek 10400', 'seek 10400']);
      await run(4440);
      expect(r.view!.rep, 'المرة ٣ من ٣');
      await run(4440);
      expect(r.on, isFalse);
      expect(said, isEmpty);
      expect(out.log.where((l) => l.startsWith('open')).length, 1);
    });

    test('several times, when the file ends within the room after the passage: no hearing is passed over', () async {
      out.lengths['https://example.invalid/recitations/11/001.mp3'] = 14740;
      await r.start(listen(2, 2, times: 3));
      await settle();
      await run(4400);
      expect([r.on, r.view!.rep], [true, 'المرة ٢ من ٣']);
      out.onEnded?.call(); // (the phone's word of the end, come late)
      await settle();
      expect(r.view!.rep, 'المرة ٢ من ٣');
    });

    test('listening has its own speed, apart from memorising', () async {
      await make({'iqra-lspeed': '1.5'});
      await r.start(listen(2, 2).copyWith(speed: '0.75'));
      await settle();
      expect([out.speed, r.asked!.speed], [1.5, '1.5']);
      await run(2960); // 4220 and the room round it, at one and a half
      expect(r.on, isFalse);
    });

    test('«استمرار التلاوة»: when a surah ends the next begins, from its file\'s start', () async {
      await make({'iqra-lnext': '1'});
      out.lengths['https://example.invalid/recitations/11/001.mp3'] = 47000;
      await r.start(listen(7, 7));
      await settle();
      await run(12700);
      await settle();
      expect(said, isEmpty); // (listening says nothing: the player shows it)
      expect([r.on, r.asked!.surah, r.asked!.from, r.asked!.to, r.view!.step], [true, 2, 1, 286, 'استماع · سورة البقرة']);
      expect(out.log.sublist(out.log.length - 3), ['open https://example.invalid/recitations/11/002.mp3', 'seek 0', 'play']);
      expect(out.said, ('سورة البقرة', 'بدر التركي'));
    });

    test('not when it is off, nor when what was heard did not reach the surah\'s end', () async {
      await r.start(listen(7, 7));
      await settle();
      await run(12700);
      expect([r.on, said], [false, isEmpty]);
      await make({'iqra-lnext': '1'});
      await r.start(listen(2, 2));
      await settle();
      await run(4500);
      expect([r.on, said], [false, isEmpty]);
    });

    test('a recitation without moments: the whole surah only, the page shown, nothing followed', () async {
      await r.start(listen(3, 3, reciter: '135'));
      await settle();
      expect(said, isEmpty);
      expect(pages, [1]);
      final v = r.view!;
      expect([v.step, v.left, v.phase], ['استماع · سورة الفاتحة كاملة', 'تلاوة غير مزمّنة · الباقي دقيقة واحدة', 'استمع']);
      expect(out.log, ['open https://example.invalid/recitations/135/001.mp3', 'seek 0', 'play']);
      await run(26000);
      expect(r.fill.value, closeTo(.5, .01));
      expect([r.view!.left, r.following.value.isEmpty, ayat], ['تلاوة غير مزمّنة · الباقي دقيقة واحدة', true, isEmpty]);
      await run(26000);
      expect([r.on, said], [false, isEmpty]);
    });

    test('a recitation whose moments are the app\'s own is followed like any other', () async {
      await r.start(listen(2, 3, reciter: '131'));
      await settle();
      expect(out.log.sublist(1), ['seek 11395', 'play']); // (his ayat run end to start: no room is added)
      await run(6000);
      expect(r.following.value.now, '1:3');
    });

    test('a file shorter than its last ayah is said to be ends the passage when it ends', () async {
      out.lengths['https://example.invalid/recitations/11/001.mp3'] = 40000;
      await r.start(listen(7, 7));
      await settle();
      await run(6200);
      expect([r.on, said], [false, isEmpty]);
    });
  });

  group('memorising', () {
    const two = Hz(surah: 1, from: 2, to: 3, reciter: '11', r1: 2, r2: 1, r3: 0);

    test('the basmala before a surah\'s first ayah is heard once, the first time; then the ayah from its own start', () async {
      await r.start(const Hz(surah: 2, from: 1, to: 2, reciter: '11', r1: 2, r2: 1, r3: 0));
      await settle();
      expect([for (final s in r.steps) '${s.kind} ${s.a}-${s.b} @${s.st}'], ['talqin 1-1 @0', 'talqin 2-2 @12990', 'wasl 1-2 @0']);
      await run(120000);
      expect(out.log.where((l) => l.startsWith('seek')).toList(), ['seek 0', 'seek 5510', 'seek 12890', 'seek 12890', 'seek 5510']); // (2:1 begins at 5560)
    });

    test('hear, then the pause to recite back, as long as the passage; the bar says which', () async {
      await r.start(two);
      await settle();
      expect([for (final s in r.steps) '${s.kind} ${s.label} x${s.reps}'], ['talqin الآية ٢ x2', 'talqin الآية ٣ x2', 'wasl الآيات ٢–٣ x1']);
      var v = r.view!;
      expect([v.step, v.phase, v.say, v.rep, v.left], ['تلقين · الآية ٢', 'استمع', false, 'المرة ١ من ٢', 'الخطوة ١ من ٣ · الباقي دقيقة واحدة']);
      expect([v.first, v.last, v.reciting], [true, false, false]);
      // the passage worked on is set apart by its words (this recitation has their moments), the ayah recited is lit
      var f = r.following.value;
      expect(
        [f.now, f.seg, f.segWords, f.hide],
        [
          '1:2',
          isEmpty,
          {'1:2:1', '1:2:2', '1:2:3', '1:2:4'},
          false,
        ],
      );
      await run(4400);
      v = r.view!;
      expect([v.phase, v.say, v.reciting, v.button, v.sign, v.rep], ['ردّد الآن', true, true, 'إيقاف مؤقت', 'pause', 'المرة ١ من ٢']);
      f = r.following.value;
      expect([f.now, f.word, f.breath, f.segWords.length], [null, null, isEmpty, 4]);
      expect(out.playing, isFalse);
      await run(2110);
      expect(r.fill.value, closeTo(.5, .02)); // the line empties as the pause goes
      await run(2150);
      expect([r.view!.phase, r.view!.rep, r.stepIndex], ['استمع', 'المرة ٢ من ٢', 0]);
      expect(out.log.where((l) => l.startsWith('seek')), ['seek 10400', 'seek 10400']);
      await run(8700);
      expect([r.stepIndex, r.view!.step, r.view!.left], [1, 'تلقين · الآية ٣', 'الخطوة ٢ من ٣ · الباقي أقل من دقيقة']);
    });

    test('the very last hearing says so, and the session ends with a word', () async {
      await r.start(two.copyWith(r1: 1, to: 2));
      await settle();
      expect(r.view!.rep, ''); // (heard once: no count)
      await run(4440);
      expect([r.view!.phase, r.phase], ['ردّد الآن، وهي الأخيرة', 'gap']);
      await run(4300);
      expect(
        [r.on, said, awake],
        [
          false,
          ['تمّت الجلسة. بارك الله في حفظك.'],
          [true, false],
        ],
      );
    });

    test('a pause by hand: the learner is waited for, «التالي» goes on and «تم» ends', () async {
      await r.start(two.copyWith(r1: 1, r2: 0, gap: 'manual'));
      await settle();
      expect(r.view!.left, 'الخطوة ١ من ٢ · الباقي أقل من دقيقة');
      await run(4440);
      var v = r.view!;
      expect([v.phase, v.say, v.button, v.sign], ['ردّد ثم اضغط «التالي»', true, 'التالي', 'go']);
      expect(r.fill.value, 1);
      await run(60000); // however long the learner takes
      expect(r.phase, 'wait');
      r.toggle();
      await settle();
      expect([r.stepIndex, r.view!.phase], [1, 'استمع']);
      await run(3300);
      v = r.view!;
      expect([v.phase, v.button], ['ردّد ثم اضغط «تم»', 'تم']);
      r.toggle();
      await settle();
      expect(
        [r.on, said],
        [
          false,
          ['تمّت الجلسة. بارك الله في حفظك.'],
        ],
      );
    });

    test('taking turns waits for the learner by hand until the app can listen', () async {
      await r.start(two.copyWith(r1: 1, r2: 0, mode: 'turns'));
      await settle();
      await run(4440);
      expect([r.phase, r.view!.button], ['wait', 'التالي']);
    });

    test('hearing only: no pause, one hearing after the other', () async {
      await r.start(two.copyWith(mode: 'listen'));
      await settle();
      await run(4440);
      expect([r.phase, r.view!.rep, r.view!.phase], ['play', 'المرة ٢ من ٢', 'استمع']);
    });

    test('«إخفاء الآيات وقت الترديد»: the passage hides while the learner recites, not while the reciter does', () async {
      await r.start(two.copyWith(hide: true));
      await settle();
      expect(r.following.value.hide, isFalse);
      await run(4440);
      expect([r.following.value.hide, r.following.value.segWords.length], [true, 4]);
      await run(4440);
      expect(r.following.value.hide, isFalse);
    });

    test('a recitation with no moments for its words sets the passage apart by whole ayat', () async {
      await r.start(two.copyWith(reciter: '131', surah: 1));
      await settle();
      // (131 has the app's own moments, words too: a passage of whole ayat is the same words)
      expect(r.following.value.segWords, isNotEmpty);
      r.stop();
      await make();
      down.add('data/timings.json');
      await r.start(two);
      await settle();
      final f = r.following.value;
      expect(
        [f.seg, f.segWords, f.now, f.word, f.breath],
        [
          {'1:2'},
          isEmpty,
          '1:2',
          null,
          isEmpty,
        ],
      );
      await run(4440 + 4240 + 4440 + 4240 + 3300 + 3100 + 3300 + 3100);
      expect(
        [r.view!.step, r.following.value.seg],
        [
          'وصل · الآيات ٢–٣',
          {'1:2', '1:3'},
        ],
      );
    });

    test('stopping for a while and going on, in the hearing and in the pause', () async {
      await r.start(two);
      await settle();
      await run(1000);
      r.toggle();
      await settle();
      var v = r.view!;
      expect([v.phase, v.say, v.button, v.sign, out.playing], ['متوقف مؤقتًا', false, 'متابعة', 'play', false]);
      await run(5000);
      expect([r.phase, out.at], ['play', 11400]);
      r.toggle();
      await settle();
      expect([r.view!.phase, out.playing], ['استمع', true]);
      await run(3440);
      expect(r.phase, 'gap');
      await run(1000);
      r.toggle();
      final left = r.fill.value;
      await run(9000);
      expect([r.phase, r.view!.phase, r.fill.value], ['gap', 'متوقف مؤقتًا', left]);
      r.toggle();
      await run(3300);
      expect([r.phase, r.view!.rep], ['play', 'المرة ٢ من ٢']);
    });

    test('to the next step, the one before, and this one again', () async {
      await r.start(two);
      await settle();
      await run(1000);
      r.jump(1);
      await settle();
      expect([r.stepIndex, r.view!.step, r.view!.rep, r.view!.first, r.view!.last], [1, 'تلقين · الآية ٣', 'المرة ١ من ٢', false, false]);
      r.jump(1);
      await settle();
      expect([r.stepIndex, r.view!.last, r.view!.rep], [2, true, '']);
      r.jump(1);
      await settle();
      expect(r.stepIndex, 2); // (no step after the last)
      r.jump(-1);
      await settle();
      expect(r.stepIndex, 1);
      await run(3300 + 3100 + 1000); // in its second hearing
      expect(r.view!.rep, 'المرة ٢ من ٢');
      r.jump(0);
      await settle();
      expect([r.stepIndex, r.view!.rep, out.at, out.playing], [1, 'المرة ١ من ٢', 15350, true]);
      expect(out.log.last, 'play');
    });

    test('a step asked for while the file is still opening is the one heard', () async {
      await r.start(two);
      r.jump(1);
      r.jump(1);
      await settle();
      expect(out.log, ['open https://example.invalid/recitations/11/001.mp3', 'seek 10400', 'play']);
      expect([r.stepIndex, out.at], [2, 10400]);
      expect(out.said, ('سورة الفاتحة', 'بدر التركي · الآيات ٢–٣'));
    });

    test('stopped: the bar goes, the page lets go, the screen may sleep', () async {
      await r.start(two);
      await settle();
      await run(1000);
      r.stop();
      expect(
        [r.on, r.view, r.following.value.isEmpty, r.fill.value, out.playing, awake],
        [
          false,
          null,
          true,
          0,
          false,
          [true, false],
        ],
      );
      await run(10000);
      expect([said, out.playing], [isEmpty, false]);
    });

    test('not with a recitation that has no moments; not when some ayah of the passage has none', () async {
      await r.start(two.copyWith(reciter: '135'));
      await settle();
      expect(
        [r.on, said, awake],
        [
          false,
          [Recitations.untimed],
          isEmpty,
        ],
      );
      said.clear();
      await r.start(two.copyWith(to: 9));
      await settle();
      expect(
        [r.on, said],
        [
          false,
          ['توقيت بعض هذه الآيات غير متوفر لهذا القارئ.'],
        ],
      );
      said.clear();
      await r.start(two.copyWith(r1: 0, r2: 0, r3: 0));
      expect(
        [r.on, said],
        [
          false,
          ['لا توجد خطوات في هذه الجلسة.'],
        ],
      );
    });
  });

  group('when something fails', () {
    test('the recitation cannot be fetched', () async {
      down.add(track('11', 1));
      down.add('https://fanar.test/recitations/11/?page_size=114');
      await r.start(listen(1, 1));
      expect(
        [r.on, said, awake],
        [
          false,
          ['تعذّر بدء التلاوة. تحقق من الاتصال.'],
          isEmpty,
        ],
      );
    });

    test('its file cannot be opened', () async {
      out.broken.add('https://example.invalid/recitations/11/001.mp3');
      await r.start(listen(1, 1));
      await settle();
      expect(
        [r.on, said, awake],
        [
          false,
          ['تعذّر تشغيل ملف التلاوة.'],
          [true, false],
        ],
      );
    });

    test('the file breaks off while it is heard', () async {
      await r.start(listen(1, 7));
      await settle();
      await run(2000);
      out.onError!();
      expect(
        [r.on, said],
        [
          false,
          ['انقطع تحميل التلاوة.'],
        ],
      );
    });

    test('of two asked for one after the other, the later is the one heard', () async {
      final a = r.start(listen(1, 1)), b = r.start(listen(3, 3));
      await a;
      await b;
      await settle();
      expect(
        [r.view!.step, out.log.where((l) => l.startsWith('seek'))],
        [
          'استماع · الآية ٣',
          ['seek 15350'],
        ],
      );
    });
  });

  group('the phone\'s own controls', () {
    test('stop for a while and go on, from the locked screen', () async {
      await r.start(listen(1, 7));
      await settle();
      await run(1000);
      out.onPause!();
      await settle();
      expect([r.paused, out.playing], [true, false]);
      out.onPause!(); // (already stopped: nothing)
      expect(r.paused, isTrue);
      out.onPlay!();
      await settle();
      expect([r.paused, out.playing], [false, true]);
      out.onPlay!();
      expect(r.paused, isFalse);
    });

    test('they offer a pause while the session goes and going on while it waits, and are put away when it is over', () async {
      expect(out.shown, isEmpty);
      await r.start(listen(1, 7));
      await settle();
      await run(1000);
      expect(out.shown, [true]);
      r.toggle();
      expect(out.shown, [true, false]);
      r.toggle();
      await settle();
      expect(out.shown, [true, false, true]);
      out.onStop!(); // (the phone's own «stop»)
      expect([r.on, out.playing], [false, false]);
      expect(out.shown, [true, false, true, null]);
    });

    test('in memorising: they stay through the learner\'s timed pause, and while the learner is waited for their button is «التالي»', () async {
      const two = Hz(surah: 1, from: 2, to: 3, reciter: '11', r1: 2, r2: 1, r3: 0);
      await r.start(two.copyWith(r1: 2, r2: 0));
      await settle();
      await run(4440);
      expect(
        [r.phase, out.playing, out.shown],
        [
          'gap',
          false,
          [true],
        ],
      ); // (silent, yet going)
      r.stop();
      out.shown.clear();

      await r.start(two.copyWith(r1: 1, r2: 0, gap: 'manual'));
      await settle();
      await run(4440);
      expect(
        [r.phase, out.shown],
        [
          'wait',
          [true, false],
        ],
      );
      out.onPause!(); // (nothing to stop: the learner is reciting)
      expect([r.phase, r.paused], ['wait', false]);
      out.onPlay!();
      await settle();
      expect(
        [r.stepIndex, r.phase, out.shown],
        [
          1,
          'play',
          [true, false, true],
        ],
      );
    });

    test('«استمرار التلاوة»: they are not put away between a surah and the next (a locked phone would not bring them back)', () async {
      await make({'iqra-lnext': '1'});
      out.lengths['https://example.invalid/recitations/11/001.mp3'] = 47000;
      await r.start(listen(7, 7));
      await settle();
      await run(12700);
      await settle();
      expect(
        [r.on, r.asked!.surah, out.shown],
        [
          true,
          2,
          [true],
        ],
      );
      r.stop();
      expect(out.shown, [true, null]);
    });

    test('when the next surah cannot be had, they are put away', () async {
      await make({'iqra-lnext': '1'});
      out.lengths['https://example.invalid/recitations/11/001.mp3'] = 47000;
      await r.start(listen(7, 7));
      await settle();
      down.add('https://fanar.test/recitations/11/?page=2&page_size=1');
      await run(12700);
      await settle();
      expect(
        [r.on, said.last, out.shown],
        [
          false,
          'تعذّر بدء التلاوة. تحقق من الاتصال.',
          [true, null],
        ],
      );
    });
  });

  group('another reciter, chosen in the player', () {
    // Ahmad, 28 Dec 2026: «عند تغيير القارئ يتغير والمشغل مفتوح والصفحة لا تتحرك».
    test('the bar never leaves: not as the voice changes, and only a stop puts it away', () async {
      await r.start(listen(1, 7));
      await settle();
      final seen = <bool>{};
      void look() => seen.add(r.on && r.view != null);
      r.addListener(look);
      await r.changeReciter('131');
      await settle();
      expect(
        [r.asked!.reciter, seen, out.shown],
        [
          '131',
          {true},
          isNot(contains(null)),
        ],
      );
      r.removeListener(look);
      r.stop();
      expect([r.on, r.view, out.shown.last], [false, null, null]);
    });

    test('a stop while the next voice is being fetched is a stop', () async {
      await r.start(listen(1, 7));
      await settle();
      final next = r.start(listen(1, 7).copyWith(reciter: '131'));
      expect([r.on, r.asked], [true, null]);
      r.stop();
      expect([r.on, r.view], [false, null]);
      await next;
      await settle();
      expect([r.on, r.asked, out.playing], [false, null, false]);
    });

    test('goes on from the ayah being heard, and is kept for the next time', () async {
      await r.start(listen(1, 7));
      await settle();
      await run(6000); // 11610: in ayah 2
      await r.changeReciter('131');
      await settle();
      expect([r.asked!.reciter, r.asked!.from, r.asked!.to, r.asked!.swap], ['131', 2, 7, true]);
      expect(out.log.sublist(out.log.length - 3), ['open https://example.invalid/recitations/131/001.mp3', 'seek 11395', 'play']);
      expect(said, isEmpty); // (the player shows who reads)
      expect([r.hz.reciter, Hz.read(store).reciter], ['131', '131']);
      expect(r.view!.step, 'استماع · الآيات ٢–٧');
    });

    test('in memorising, from the start of the passage being worked on', () async {
      await r.start(const Hz(surah: 1, from: 2, to: 4, reciter: '11', r1: 1, r2: 1, r3: 1));
      await settle();
      r.jump(1);
      await settle();
      await run(500);
      await r.changeReciter('131');
      await settle();
      expect([r.asked!.from, r.asked!.to, r.stepIndex, r.view!.step], [3, 4, 0, 'تلقين · الآية ٣']);
    });

    test('one without moments: memorising stays as it was; listening starts the surah whole', () async {
      await r.start(const Hz(surah: 1, from: 2, to: 4, reciter: '11'));
      await settle();
      await r.changeReciter('135');
      expect(
        [r.asked!.reciter, said, r.hz.reciter],
        [
          '11',
          [Recitations.untimed],
          '',
        ],
      );
      r.stop();
      said.clear();
      await r.start(listen(3, 5));
      await settle();
      await r.changeReciter('135');
      await settle();
      expect([r.asked!.reciter, r.asked!.from, r.asked!.to, said], ['135', 1, 7, isEmpty]);
      expect(r.view!.step, 'استماع · سورة الفاتحة كاملة');
    });

    test('one that cannot be fetched: the session stays, and the reader is told', () async {
      await r.start(listen(1, 7));
      await settle();
      down.add(track('131', 1));
      down.add('https://fanar.test/recitations/131/?page_size=114');
      await r.changeReciter('131');
      expect(
        [r.asked!.reciter, said, r.view!.busy],
        [
          '11',
          ['تعذّر جلب تلاوة هذا القارئ. تحقق من الاتصال أو اختر قارئًا آخر.'],
          false,
        ],
      );
    });
  });

  group('the listening khatma', () {
    Map<String, dynamic> lk() => (jsonDecode(store.get('activity', '{}')) as Map<String, dynamic>)['lk'] as Map<String, dynamic>? ?? const {};

    test('an ayah heard to its end is counted, as each new ayah begins and when the hearing stops', () async {
      await r.start(listen(1, 3));
      await settle();
      await run(5000); // into ayah 2
      expect(
        jsonEncode([lk()['done'], lk()['last']]),
        jsonEncode([
          [
            [0, 0],
          ],
          0,
        ]),
      );
      await run(8500);
      expect(r.on, isFalse);
      expect(
        jsonEncode([lk()['done'], lk()['last'], lk()['n']]),
        jsonEncode([
          [
            [0, 2],
          ],
          2,
          0,
        ]),
      );
    });

    test('not an ayah left before nine tenths of it, nor what is heard in memorising', () async {
      await r.start(listen(2, 3));
      await settle();
      await run(3000); // 3000 of ayah 2's 4220
      r.stop();
      expect(lk(), isEmpty);
      await r.start(listen(2, 3));
      await settle();
      await run(3900); // 3900 of 4220: more than nine tenths
      r.stop();
      expect(lk()['done'], [
        [1, 1],
      ]);
      await r.start(const Hz(surah: 1, from: 4, to: 4, reciter: '11', r1: 1));
      await settle();
      await run(3400);
      r.stop();
      expect(lk()['done'], [
        [1, 1],
      ]);
    });

    test('a hearing stopped for a while and gone on with counts whole; one skipped over does not', () async {
      await r.start(listen(2, 2));
      await settle();
      await run(2000);
      r.toggle();
      await run(3000);
      r.toggle();
      await settle();
      await run(2500);
      expect(
        jsonEncode([r.on, lk()['done']]),
        jsonEncode([
          false,
          [
            [1, 1],
          ],
        ]),
      );
    });

    test('a surah heard without moments counts when the whole file was heard', () async {
      await r.start(listen(1, 7, reciter: '135'));
      await settle();
      await run(30000);
      r.stop();
      expect(lk(), isEmpty);
      await r.start(listen(1, 7, reciter: '135'));
      await settle();
      await run(52100);
      expect(
        jsonEncode([r.on, lk()['done'], lk()['last']]),
        jsonEncode([
          false,
          [
            [0, 6],
          ],
          6,
        ]),
      );
    });

    test('a surah begun again by mistake: the place reached before is kept, until it is gone back to or passed', () {
      // (the same steps as were tried on the website, one after the other)
      final mine = Mine(store);
      List<int> go(int from, int to, List<int> heard) {
        for (final (i, g) in heard.indexed) {
          mine.listened([g], 6236, now: 1, from: from, to: to, begun: i == 0, surahEnd: (g) => g < 7 ? 6 : 292);
        }
        return placesBefore(mine.listening);
      }

      expect(go(7, 292, [7, 8, 56]), isEmpty);
      expect(go(7, 292, [7, 8]), [57]);
      expect(go(7, 292, [7]), [57]); // begun by mistake once more
      expect(go(57, 292, [57, 58]), isEmpty); // gone back to
      expect(go(7, 292, [7, 8, 60]), isEmpty); // passed
      expect(go(261, 261, [261]), [61]);
      expect(go(262, 262, [262]), [61]); // (one ayah heard to its end was not cut short)
      expect(go(0, 6, [0, 6]), [61]);
      expect(go(61, 292, [61]), isEmpty);
    });

    test('recitation: the place before is found from the sessions; an ayah mark keeps its own', () {
      Map<String, dynamic> x(String k, int a, int b) => {
        'k': k,
        'r': [
          [a, b],
        ],
      };
      final all = [x('h', 7, 8), x('r', 300, 301), x('h', 7, 9), x('h', 7, 56)];
      expect(recitedBefore(all, 'h', (g) => g < 7 ? 6 : 292), [57]);
      expect(recitedBefore(all, 'r', (g) => 292), isEmpty);
      final mine = Mine(store);
      Object? mark(String key, int page) {
        mine.setMark('read', key: key, page: page);
        return mine.marks['read']!['prev'];
      }

      const at = {'key': '2:150', 'page': 23};
      expect([mark('2:142', 22), mark('2:150', 23)], [null, null]);
      expect([mark('1:1', 1), mark('2:2', 2)], [at, at]);
      expect(mark('2:150', 23), null);
      expect(mark('78:1', 582), at);
      expect(mark('2:151', 23), null);
    });

    test('the stretches join, and the whole mushaf heard is one khatma more', () {
      final mine = Mine(store);
      mine.listened([3, 4], 10, now: 5);
      mine.listened([0, 1], 10, now: 6);
      mine.listened([2], 10, now: 7);
      expect(mine.listening, {
        'n': 0,
        'done': [
          [0, 4],
        ],
        'last': 2,
        't': 7,
      });
      mine.listened([5, 6, 7, 8, 9], 10, now: 8);
      expect(mine.listening, {'n': 1, 'done': <dynamic>[], 'last': 9, 't': 8});
      // (kept with the rest of the reader's activity, read again as the web app reads it)
      expect(Mine(store).listening['n'], 1);
    });
  });
}
