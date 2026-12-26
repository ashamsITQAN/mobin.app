// «بالتناوب» drawn and kept as pictures: the player's bar through a session of taking turns (the microphone's place
// kept between turns, «يُجهَّز», «أستمع» with what it hears as bars, the passing word over the bar) and the page showing
// the words the learner has read. Held to the web app's own pictures of the same states (mobin.app, 18 Dec 2026).
import 'dart:async';
import 'dart:ui' show Brightness;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/app.dart';
import 'package:mobin/audio/player.dart';
import 'package:mobin/mushaf/reader_screen.dart';

import 'audio_support.dart';
import 'follow_support.dart';
import 'recite_support.dart';
import 'support.dart';

void main() {
  setUpAll(loadFonts);
  ReaderScreenState reader(WidgetTester tester) => tester.state<ReaderScreenState>(find.byType(ReaderScreen));
  late FakeClock clock;
  late FakeOut out;
  late FakeEar ear;
  late FakeMic mic;

  Future<void> shot(WidgetTester tester, String name) async {
    debugDisableShadows = false;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/$name.png'));
    debugDisableShadows = true;
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  // Al-Fatiha, each ayah heard once and recited back; the session is started and the dock has withdrawn.
  Future<void> start(WidgetTester tester, {Brightness brightness = Brightness.light, bool hide = false, bool key = true}) async {
    debugDisableShadows = false;
    addTearDown(() => debugDisableShadows = true);
    clock = FakeClock();
    out = FakeOut(clock);
    ear = FakeEar(hasKey: key)..download = const [];
    mic = FakeMic();
    await pumpApp(tester, page: 1, brightness: brightness, audio: out, clock: () => clock.ms, ear: ear, mic: mic, more: {'iqra-hifz': '{"reciter":"11"}'});
    unawaited(reader(tester).recital.start(Hz(surah: 1, from: 1, to: 7, reciter: '11', r1: 1, r2: 1, r3: 1, mode: 'turns', hide: hide)));
    await settle(tester);
    reader(tester).setDock(false);
  }

  // Time passes until the first hearing is over: the learner's turn.
  Future<void> toTheTurn(WidgetTester tester) async {
    final r = reader(tester).recital;
    for (var t = 0; t < 30000 && r.phase != 'wait'; t += 40) {
      clock.ms += 40;
      if (out.playing && out.ended) {
        out.playing = false;
        out.onEnded?.call();
      }
      r.tick();
      await tester.pump();
    }
    expect(r.phase, 'wait');
    for (var i = 0; i < 6; i++) {
      await tester.pump();
    }
  }

  testWidgets('turns-play-001', (tester) async {
    await start(tester);
    expect(reader(tester).recital.view!.turns, isTrue);
    await shot(tester, 'turns-play-001');
  });

  testWidgets('turns-prep-001', (tester) async {
    clock = FakeClock();
    out = FakeOut(clock);
    // (the model is still being made ready when the first hearing ends: the turn waits for it)
    ear = FakeEar()
      ..download = const []
      ..hold = Completer<void>();
    mic = FakeMic();
    debugDisableShadows = false;
    addTearDown(() => debugDisableShadows = true);
    await pumpApp(tester, page: 1, audio: out, clock: () => clock.ms, ear: ear, mic: mic, more: {'iqra-hifz': '{"reciter":"11"}'});
    unawaited(reader(tester).recital.start(const Hz(surah: 1, from: 1, to: 7, reciter: '11', r1: 1, r2: 1, r3: 1, mode: 'turns')));
    await settle(tester);
    reader(tester).setDock(false);
    await toTheTurn(tester);
    expect(reader(tester).recital.view!.mic, 'prep');
    await tester.pump(const Duration(seconds: 2));
    await shot(tester, 'turns-prep-001');
    // (let the held model finish, so nothing of it is left waiting when the test ends)
    ear.hold!.complete();
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 10));
    }
  });

  for (final (name, brightness) in const [('turns-live-001', Brightness.light), ('turns-live-001-dark', Brightness.dark)]) {
    testWidgets(name, (tester) async {
      await start(tester, brightness: brightness);
      await toTheTurn(tester);
      expect(reader(tester).recital.view!.mic, 'live');
      await tester.pump(const Duration(seconds: 2)); // (the passing word has gone)
      await shot(tester, name);
    });
  }

  for (final (name, hide) in const [('turns-read-001', false), ('turns-read-hide-001', true)]) {
    testWidgets(name, (tester) async {
      await start(tester, hide: hide);
      await toTheTurn(tester);
      final r = reader(tester).recital, take = ear.takes.single;
      // the first two words of the four are heard, at eight tenths of the level the voice set
      mic.line.speak(430);
      await tester.pump();
      final one = said(unitsOf(fixtureRow(1, 1).words)), half = said(unitsOf(fixtureRow(1, 1).words.take(2).toList()));
      take.hear(one.sublist(0, half.length));
      mic.line.speak(43, amp: 4540);
      await tester.pump();
      await tester.pump();
      r.turnBeat();
      expect(r.following.value.breath, {'1:1:1', '1:1:2'});
      expect(r.levels.value, [4, 6, 8, 6, 4]);
      await shot(tester, name); // (the passing word «دورك: اقرأ وأنا أستمع» is still over the bar)
    });
  }

  testWidgets('turns-manual-001', (tester) async {
    await start(tester, key: false);
    await toTheTurn(tester);
    expect(reader(tester).recital.view!.mic, '');
    await tester.pump(const Duration(seconds: 8)); // (the toast has gone)
    await shot(tester, 'turns-manual-001');
  });
}
