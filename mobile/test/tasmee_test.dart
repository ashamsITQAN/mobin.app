// One sitting of recitation, from «تسميع» to its end: the model made ready, the microphone, the takes cut where the
// reader stops at the end of an ayah, what the engine gives to look at again, and the session kept.
import 'dart:async';
import 'dart:io';
import 'dart:convert';

import 'package:mobin/media/sounds.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/data/ayat.dart';
import 'package:mobin/data/mine.dart';
import 'package:mobin/data/store.dart';
import 'package:mobin/recite/ear.dart';
import 'package:mobin/recite/engine.dart';
import 'package:mobin/recite/tasmee.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'follow_support.dart';
import 'recite_support.dart';

void main() {
  final data = FollowData.read();

  Future<({Tasmee t, FakeEar ear, FakeMic mic, FakeScreen screen, Store store, Mine mine, List<EngineJob> jobs, List<bool> awake})> make({
    bool ready = false,
    Map<String, String> kept = const {},
    bool sample = false,
    EngineResult Function()? says,
    Sounds? sounds,
    SoundFiles? soundFiles,
    void Function(String)? told,
    double Function()? clock,
    Future<void> Function(int surah, int ayah, int word, {required bool Function() ready, required bool Function() still})? voice,
  }) async {
    SharedPreferences.setMockInitialValues({for (final e in kept.entries) 'iqra-${e.key}': e.value});
    final ear = FakeEar(ready: ready), mic = FakeMic(), screen = FakeScreen(data), store = await Store.open(), mine = Mine(store);
    final jobs = <EngineJob>[], awake = <bool>[];
    var tick = 0.0, today = 1000000;
    final t = Tasmee(
      ear: ear,
      mic: mic,
      store: store,
      ayat: AyatSource(
        () async => jsonEncode([
          for (final r in data.rows) [r.surah, r.ayah, r.page, r.words],
        ]),
      ),
      screen: screen,
      mine: mine,
      awake: awake.add,
      judge: (job) async {
        jobs.add(job);
        return says?.call() ?? engineSays(word: 1);
      },
      clock: clock ?? () => tick += 1,
      today: () => today += 1000,
      ticking: false,
      sample: sample,
      sounds: sounds,
      soundFiles: soundFiles,
      told: told,
      voice: voice,
    );
    return (t: t, ear: ear, mic: mic, screen: screen, store: store, mine: mine, jobs: jobs, awake: awake);
  }

  test('the first time: the model is made ready, then the red button waits for the reader', () async {
    final m = await make(), said = <String>[];
    m.t.addListener(() {
      if (said.isEmpty || said.last != m.t.status) said.add(m.t.status);
    });
    final going = m.t.start();
    expect(m.t.on, isTrue);
    expect(m.t.begin, 'wait');
    expect(m.screen.closed, 1);
    expect(m.awake, [true]);
    await going;
    expect(
      said,
      containsAllInOrder([
        'جارٍ تجهيز النموذج…',
        'تنزيل نموذج التسميع لأول مرة (مرة واحدة فقط): ٥٠٪ — انتظر حتى يكتمل.',
        'جارٍ فتح النموذج…',
        'جارٍ تجهيز فهرس المواضع…',
        'جاهز. اضغط الزر الأحمر «ابدأ التلاوة» واسمح بالميكروفون.',
      ]),
    );
    expect(m.t.begin, 'go');
    expect(m.t.progress, isNull);
    expect(m.mic.lines, isEmpty); // the microphone waits for the reader's own press
    m.t.pressBegin();
    await settle();
    expect(m.mic.lines.length, 1);
    expect(m.t.status, 'أسمعك… اقرأ من أي موضع في المصحف.');
    expect(m.t.live, isTrue);
    expect(m.t.begin, '');
    await m.t.stop();
    await settle();
    expect(m.t.on, isFalse);
    expect(m.awake, [true, false]);
    expect(m.mic.line.closed, isTrue);
    expect(m.t.lit, isNull);
  });

  test('a build with no key says so, and a failure is said in the reader\'s words', () async {
    final m = await make();
    m.ear.hasKey = false;
    await m.t.start();
    expect(m.t.status, 'التسميع غير مفعّل في هذه النسخة.');
    expect(m.t.begin, '');
    await m.t.stop();
    final n = await make();
    n.ear.fails = const EarError('needs_connection');
    await n.t.start();
    expect(n.t.status, 'اتصل بالإنترنت ثم حاول مرة أخرى.');
    expect(errorWords(const EarError('odd_code')), 'تعذّر تشغيل التسميع (odd_code).');
    await n.t.stop();
  });

  test('the microphone refused: said, and the red button stays to try again', () async {
    final m = await make(ready: false);
    await m.t.start();
    m.mic.fails = const EarError('microphone_denied');
    m.t.pressBegin();
    await settle();
    expect(m.t.status, 'لم يُسمح باستعمال الميكروفون. اسمح به من إعدادات الجهاز ثم حاول.');
    expect(m.t.begin, 'go');
    expect(m.t.live, isFalse);
    await m.t.stop();
  });

  test('a recitation is followed, cut at the end of an ayah the reader stops at, looked over and kept', () async {
    final m = await make(kept: {'tshide': '1'});
    await m.t.start();
    m.t.pressBegin();
    await settle();
    final take = m.ear.takes.single..heads = someHeads();
    // sound before the take opened waits for it; here the take is open: it goes straight to it
    m.mic.line.speak(430);
    await settle();
    expect(take.pushed.length, 10); // (blocks of 683 samples, 43 ms each, as the web's are)
    expect(take.pushed.every((b) => b.length == 683), isTrue);
    // al-Fatiha's first two ayat are heard
    final a1 = said(data.units[0]), a2 = said(data.units[1]);
    take.hear([...a1, ...a2.take(4)]);
    await settle();
    expect(m.t.status, 'أتابعك. تظهر الكلمات كلما قرأتها.');
    expect(m.t.lit!.read('1:1', 1), isTrue);
    expect(m.t.lit!.wordShown('1:1:4'), isTrue);
    expect(m.t.lit!.wordShown('1:3:1'), isFalse);
    take.hear([...a1, ...a2]);
    await settle();
    expect(m.t.lit!.read('1:2', 4), isTrue);
    expect(m.t.lit!.markShown('1:2'), isTrue);
    expect(take.finished, isFalse);
    // the reader stops: half a second of quiet at the end of the ayah ends the take there
    expect(m.t.quietMs, 0);
    m.mic.line.speak(600, loud: false);
    await settle();
    take.hear([...a1, ...a2]);
    await settle();
    expect(take.finished, isTrue);
    expect(take.recitedSaid, ['1:1-2']);
    expect(m.jobs.length, 1);
    expect(m.jobs.single.context, 'c16_l64');
    expect(m.ear.takes.length, 2); // the next take is open already
    // what the engine gave is on the bar and on the page: word 2 of the take, «ٱللَّهِ»
    expect(m.t.flags.keys, ['1:1:2']);
    final f = m.t.flags['1:1:2']!.single;
    expect(f.where, 'سورة الفاتحة، الآية ١');
    expect(flagWhy(f), 'قد يحتاج مراجعة · حركة مكان حركة: سُمع «كسرة» وفي الآية «فتحة».');
    expect(m.t.lit!.flagged, {'1:1:2'});
    await m.t.stop();
    await settle();
    final s = m.mine.sessions.values.single as Map<String, dynamic>;
    expect(s['k'], 'h');
    expect(s['r'], [
      [0, 1],
    ]);
    expect(s['j'], 2);
    expect(s['f'], ['1:1:2']);
    expect((s['fl'] as List).single, ['1:1:2', 'vowel_sub', 'فتحة', 'كسرة', data.rows[0].words[1]]);
    expect(Mine(m.store).sessions.length, 1); // (kept on the device)
  });

  test('«تسجيل جلساتي على هذا الجهاز»: the session is written as it is heard and kept with it; one with no whole ayah is not', () async {
    final dir = Directory.systemTemp.createTempSync('rec'), sounds = FakeSounds(), told = <String>[];
    addTearDown(() => dir.deleteSync(recursive: true));
    final m = await make(kept: {'tsrec': '1'}, sounds: sounds, soundFiles: SoundFiles(dir), told: told.add);
    await m.t.start();
    m.t.pressBegin();
    await settle();
    final take = m.ear.takes.single..heads = someHeads();
    m.mic.line.speak(430);
    await settle();
    final a1 = said(data.units[0]), a2 = said(data.units[1]);
    take.hear([...a1, ...a2]);
    await settle();
    m.mic.line.speak(600, loud: false);
    await settle();
    take.hear([...a1, ...a2]);
    await settle();
    await m.t.stop();
    await until(() => told.isNotEmpty);
    final t0 = (m.mine.sessions.values.single as Map<String, dynamic>)['t'];
    expect(await SoundFiles(dir).recordings(), {'$t0'});
    expect(File('${dir.path}/recordings/$t0.m4a').lengthSync(), 16000 * 2 * 1030 ~/ 1000);
    expect(told, [Tasmee.recSaid['saved']]);

    // nothing whole was read: no session, so no recording
    await m.t.start();
    m.t.pressBegin();
    await settle();
    m.mic.line.speak(300);
    await settle();
    await m.t.stop();
    await until(() => told.length > 1);
    expect(await SoundFiles(dir).recordings(), {'$t0'});
    expect(told.last, Tasmee.recSaid['nosession']);
  });

  test('the last word of an ayah joined to the next is never shown for review; a whole word is said as one', () async {
    final m = await make(says: () => engineSays(word: 3, wholeWord: 5));
    await m.t.start();
    m.t.pressBegin();
    await settle();
    final take = m.ear.takes.single..heads = someHeads();
    final a1 = said(data.units[0]), a2 = said(data.units[1]);
    take.hear([...a1, ...a2.take(4)]);
    await settle();
    take.hear([...a1, ...a2]);
    await settle();
    m.mic.line.speak(600, loud: false);
    await settle();
    take.hear([...a1, ...a2]);
    await settle();
    expect(m.jobs.single.units.where((u) => u == 1).length, 7); // the bars between the words, and the one between the two ayat
    // (word 3 of the take is the last of ayah 1, read on into ayah 2: left alone; word 5 is the second of ayah 2)
    expect(m.t.flags.keys, ['1:2:2']);
    expect(flagWhy(m.t.flags['1:2:2']!.single), 'قد تحتاج هذه الكلمة مراجعة: ما سُمع لا يوافقها تمامًا.');
    await m.t.stop();
    await settle();
  });

  test('the eye and the imam: the ayat hidden or in sight, the kept choice left as it is', () async {
    final m = await make(ready: true, kept: {'tshide': '1'});
    await m.t.start();
    await settle();
    expect(m.t.hide, isTrue);
    m.t.setImam(true);
    expect(m.t.hide, isFalse);
    expect(m.store.get('tshide', ''), '1');
    expect(m.t.status, startsWith('فاتح:'));
    m.t.setImam(false);
    expect(m.t.hide, isTrue);
    m.t.setHide(false);
    expect(m.t.hide, isFalse);
    expect(m.store.get('tshide', ''), '0');
    await m.t.stop();
    await settle();
  });

  test('Fateh: the eye hides the ayat for the sitting only, the kept choice left as it is', () async {
    final m = await make(ready: true, kept: {'tshide': '0'});
    await m.t.start();
    await settle();
    m.t.setImam(true);
    expect(m.t.hide, isFalse);
    m.t.setHide(true);
    expect(m.t.hide, isTrue);
    expect(m.t.lit!.hide, isTrue);
    expect(m.store.get('tshide', ''), '0');
    m.t.setImam(false);
    expect(m.t.hide, isFalse);
    await m.t.stop();
    await settle();
  });

  test('Fateh in a reciter\'s voice: after the silence chosen the next phrase is asked once, the microphone silent while it plays', () async {
    var ms = 0.0;
    final asked = <String>[];
    Completer<void>? playing;
    final m = await make(
      ready: true,
      kept: {'tshide': '0', 'tsvoice': '1', 'tsvoicew': '3'},
      clock: () => ms,
      voice: (surah, ayah, word, {required ready, required still}) async {
        asked.add('$surah:$ayah:$word');
        if (!ready()) return;
        playing = Completer<void>();
        await playing!.future;
      },
    );
    await m.t.start();
    m.t.pressBegin();
    await settle();
    m.t.setImam(true);
    m.screen.page = 2;
    final take = m.ear.takes.single..heads = someHeads();
    m.mic.line.speak(430);
    await settle();
    // (not al-Fatiha, which the imam's guide does not follow)
    take.hear([...said(data.units[8]), ...said(data.units[9])]);
    await settle();
    ms += 2900;
    m.t.tick();
    expect(asked, isEmpty); // (not quiet long enough yet)
    ms += 200;
    m.t.tick();
    expect(asked, ['2:4:1']); // the end of an ayah: the first phrase of the next
    await settle();
    // while it plays the microphone is heard as silence
    final before = take.pushed.length;
    m.mic.line.speak(430);
    await settle();
    expect(take.pushed.length, greaterThan(before));
    expect(take.pushed.skip(before).every((b) => b.every((v) => v == 0)), isTrue);
    playing!.complete();
    await settle();
    // the same place is not prompted twice
    ms += 10000;
    m.t.tick();
    expect(asked, ['2:4:1']);
    // the microphone is heard again
    final after = take.pushed.length;
    m.mic.line.speak(430);
    await settle();
    expect(take.pushed.skip(after).any((b) => b.any((v) => v != 0)), isTrue);
    await m.t.stop();
    await settle();
  });

  test('Fateh in a reciter\'s voice: nothing when it is off, or for a reader who is not the imam', () async {
    for (final (imam, on) in [(true, '0'), (false, '1')]) {
      var ms = 0.0;
      final asked = <String>[];
      final m = await make(ready: true, kept: {'tshide': '0', 'tsvoice': on}, clock: () => ms, voice: (surah, ayah, word, {required ready, required still}) async => asked.add('$surah:$ayah:$word'));
      await m.t.start();
      m.t.pressBegin();
      await settle();
      if (imam) m.t.setImam(true);
      m.screen.page = 2;
      final take = m.ear.takes.single..heads = someHeads();
      m.mic.line.speak(430);
      await settle();
      take.hear([...said(data.units[8]), ...said(data.units[9])]);
      await settle();
      ms += 20000;
      m.t.tick();
      expect(asked, isEmpty);
      await m.t.stop();
      await settle();
    }
  });

  test('a sitting that ends by itself leaves the bar with «ابدأ التلاوة», and the next one begins afresh', () async {
    final m = await make();
    await m.t.start();
    await m.t.stop();
    await m.t.start();
    await settle();
    expect(m.mic.lines.length, 1); // the model was ready already: the microphone opens at once
    await m.ear.takes.single.endByItself();
    await settle();
    expect(m.t.status, 'انتهت التلاوة ولم أتعرّف على موضع.');
    expect(m.t.begin, 'go');
    expect(m.t.on, isTrue);
    expect(m.mic.line.closed, isTrue);
    m.t.pressBegin();
    await settle();
    expect(m.mic.lines.length, 2);
    await m.t.stop();
    await settle();
  });
}
