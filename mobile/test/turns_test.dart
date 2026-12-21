// «بالتناوب» in a memorising session (the web's qtPrep, qtTurn, qtStop): after each hearing the app listens to the
// learner with the model, shows the place reached, and lets the sheikh go on when the passage was said and the
// learner fell quiet. Nothing is judged from it.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/audio/player.dart';
import 'package:mobin/audio/recitations.dart';
import 'package:mobin/data/mine.dart';
import 'package:mobin/data/store.dart';
import 'package:mobin/recite/ear.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'audio_support.dart';
import 'follow_support.dart';
import 'recite_support.dart';
import 'support.dart';

void main() {
  late Store store;
  late FakeClock clock;
  late FakeOut out;
  late FakeEar ear;
  late FakeMic mic;
  late Recital r;
  final toasts = <String>[], tips = <String>[];

  // Time passes, 40 thousandths of a second at a look for the session and its turn.
  Future<void> run(int ms) async {
    for (var t = 0; t < ms; t += 40) {
      clock.ms += 40;
      if (out.playing && out.ended) {
        out.playing = false;
        out.onEnded?.call();
      }
      r
        ..tick()
        ..turnBeat();
      await settle(4);
    }
  }

  Future<void> make({bool key = true}) async {
    SharedPreferences.setMockInitialValues({});
    store = await Store.open();
    clock = FakeClock();
    out = FakeOut(clock);
    ear = FakeEar(hasKey: key);
    mic = FakeMic();
    toasts.clear();
    tips.clear();
    r = Recital(
      recitations: Recitations(fixtureContent(), store, api: 'https://fanar.test'),
      store: store,
      meta: fixtureMeta(),
      out: out,
      mine: Mine(store),
      say: toasts.add,
      ear: ear,
      mic: mic,
      ayat: fixtureAyat(),
      clock: () => clock.ms,
      ticking: false,
    );
    r.tip.addListener(() => tips.add(r.tip.value.$1));
  }

  tearDown(() => r.dispose());

  // Ayat 2 and 3 of al-Fatiha, each heard once and recited back, then both together.
  const turns = Hz(surah: 1, from: 2, to: 3, reciter: '11', r1: 1, r2: 1, r3: 0, mode: 'turns', hide: true);
  List<int> ayah(int a) => said(unitsOf(fixtureRow(1, a).words));

  // The session is started and the first hearing is over: the learner's turn.
  Future<FakeTake> toTheTurn() async {
    await r.start(turns);
    await settle();
    expect(r.view!.turns, isTrue);
    expect(r.view!.mic, '');
    expect(mic.lines.length, 1); // (the microphone is made ready from the start, for the first turn)
    await run(4240);
    expect(r.phase, 'wait');
    return ear.takes.single;
  }

  test('the turn: the app listens, shows the words as they are read, and the sheikh goes on when the learner falls quiet', () async {
    await make();
    final take = await toTheTurn();
    var v = r.view!;
    expect([v.phase, v.mic, v.button, v.say], ['دورك', 'live', 'التالي', true]);
    expect(tips.last, 'دورك: اقرأ وأنا أستمع');
    expect(r.fill.value, 0);
    expect(take.context, 'c16_l64');
    // what the microphone heard while the sheikh recited is dropped; what comes now goes to the take
    expect(take.pushed, isEmpty);
    mic.line.speak(430);
    await settle();
    expect(take.pushed.length, 10);
    // the passage hides while the learner recites; a word read shows, and the last one read is the word reached
    var f = r.following.value;
    expect([f.hide, f.turn, f.breath, f.word], [true, true, <String>{}, null]);
    final two = ayah(2);
    take.hear(two.sublist(0, two.length ~/ 2));
    await run(120);
    f = r.following.value;
    expect(f.breath, {'1:2:1', '1:2:2'});
    expect(f.word, '1:2:2');
    expect(r.fill.value, closeTo(.5, .1));
    expect(r.levels.value, [5, 8, 10, 8, 5]); // (speech at the level it set: the bars at their full height)
    // half said and quiet: not enough to go on
    mic.line.speak(800, loud: false);
    await run(120);
    expect(r.phase, 'wait');
    // all of it said, then seven tenths of a second of quiet: on to the next hearing
    mic.line.speak(200);
    take.hear(two);
    await run(120);
    expect(r.following.value.breath.length, 4);
    expect(r.phase, 'wait');
    mic.line.speak(800, loud: false);
    await run(160);
    expect(r.phase, 'play');
    expect(take.cancelled, isTrue);
    v = r.view!;
    expect([v.mic, v.turns, v.phase], ['', true, 'استمع']);
    expect(r.following.value.turn, isFalse);
    expect(r.levels.value, [2, 2, 2, 2, 2]);
    expect(mic.line.closed, isFalse); // (the microphone stays for the next turn)
    expect(out.listens, [true]); // the sound was told before the microphone opened (an iPhone's play-and-record)
    expect(mic.lines.length, 1);
    r.stop();
    await settle();
    expect(mic.line.closed, isTrue);
    await Future<void>.delayed(Duration.zero);
    expect(out.listens, [true, false]);
    expect(toasts, isEmpty);
  });

  test('the sheikh heard loud through the loudspeaker does not drown the learner: a softer voice is still heard (Ahmad, 19 Dec)', () async {
    await make();
    await r.start(turns);
    await settle();
    mic.line.speak(3000, amp: 20000); // the phone's loudspeaker beside its microphone, while the sheikh recites
    await run(4240);
    expect(r.phase, 'wait');
    final take = ear.takes.single;
    mic.line.speak(1000, amp: 1500); // the learner, many times softer
    take.hear(ayah(2));
    await run(120);
    expect(r.levels.value, [5, 8, 10, 8, 5]);
    mic.line.speak(800, loud: false);
    await run(160);
    expect(r.phase, 'play');
  });

  test('a learner who stops long before the end is not kept waiting: six seconds of quiet end the turn', () async {
    await make();
    final take = await toTheTurn();
    mic.line.speak(300);
    take.hear(ayah(2).sublist(0, 4));
    await run(120);
    mic.line.speak(5900, loud: false);
    await run(120);
    expect(r.phase, 'wait');
    mic.line.speak(200, loud: false);
    await run(120);
    expect(r.phase, 'play');
  });

  test('nothing heard for a long while: a passing word says so, once, and «التالي» goes on by hand', () async {
    await make();
    final take = await toTheTurn();
    await run(15040);
    expect(tips.last, 'لم أسمعك بعد: اقرأ، أو اضغط «التالي»');
    final n = tips.length;
    await run(2000);
    expect(tips.length, n);
    expect(r.phase, 'wait');
    r.toggle();
    await settle();
    expect(r.phase, 'play');
    expect(take.cancelled, isTrue);
  });

  test('the model\'s take ending by itself leaves the turn to the learner\'s own press', () async {
    await make();
    final take = await toTheTurn();
    await take.endByItself();
    await settle();
    final v = r.view!;
    expect([r.phase, v.mic, v.phase, v.button], ['wait', '', 'ردّد ثم اضغط «التالي»', 'التالي']);
    expect(r.fill.value, 1);
  });

  test('the very last turn says so', () async {
    await make();
    await r.start(turns.copyWith(from: 2, to: 2));
    await settle();
    await run(4240);
    expect(r.steps.length, 1);
    expect(tips.last, 'دورك، وهي الأخيرة: اقرأ وأنا أستمع');
    expect(r.view!.button, 'تم');
  });

  test('the first time the model is downloaded while the turn waits: the bar says how far it is', () async {
    await make();
    ear.held = Completer<void>();
    await r.start(turns);
    await settle();
    await run(4240);
    final v = r.view!;
    expect([r.phase, v.mic, v.phase], ['wait', 'prep', 'انتظر']);
    expect(v.left, 'تنزيل نموذج التسميع لأول مرة (مرة واحدة فقط): ١٠٠٪ — انتظر حتى يكتمل.');
    expect(tips.last, 'يُجهَّز الاستماع إليك…');
    expect(ear.takes, isEmpty);
    ear.held!.complete();
    await settle();
    expect([r.view!.mic, r.view!.phase], ['live', 'دورك']);
    expect(r.view!.left, startsWith('الخطوة ١ من'));
  });

  test('a build with no key, or a microphone refused: said once, and the pause works by hand', () async {
    await make(key: false);
    await r.start(turns);
    await settle();
    expect(toasts, ['التسميع غير مفعّل في هذه النسخة. ستعمل المهلة يدويًا: ردّد ثم اضغط «التالي».']);
    await run(4240);
    var v = r.view!;
    expect([r.phase, v.mic, v.phase, v.turns], ['wait', '', 'ردّد ثم اضغط «التالي»', true]);
    r.stop();
    await make();
    mic.fails = const EarError('microphone_denied');
    await r.start(turns);
    await settle();
    expect(toasts.single, 'لم يُسمح باستعمال الميكروفون. اسمح به من إعدادات الجهاز ثم حاول. ستعمل المهلة يدويًا: ردّد ثم اضغط «التالي».');
    await run(4240);
    v = r.view!;
    expect([r.phase, v.mic, v.phase], ['wait', '', 'ردّد ثم اضغط «التالي»']);
  });

  test('«أستمع ثم أردّد» never opens the microphone', () async {
    await make();
    await r.start(turns.copyWith(mode: 'repeat', gap: 'manual'));
    await settle();
    await run(4240);
    expect([r.phase, r.view!.turns, r.view!.mic], ['wait', false, '']);
    expect(mic.lines, isEmpty);
    expect(ear.takes, isEmpty);
  });
}
