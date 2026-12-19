// «تسميع» on the screen: the bar at the foot, the page hiding the words until they are read, the word reached, the
// places to look at again and their window, and the guide. The pictures were held to the web app's own of the same
// size and state when they were made (mobin.app, 18 Dec 2026).
import 'dart:async';
import 'dart:ui' show Brightness;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show ValueKey;
import 'package:mobin/app.dart';
import 'package:mobin/mushaf/reader_screen.dart';
import 'package:mobin/recite/recite_bar.dart';
import 'package:mobin/recite/recite_windows.dart';
import 'package:mobin/recite/tasmee.dart';

import 'follow_support.dart';
import 'recite_support.dart';
import 'support.dart';

void main() {
  setUpAll(loadFonts);
  ReaderScreenState reader(WidgetTester tester) => tester.state<ReaderScreenState>(find.byType(ReaderScreen));
  late FakeEar ear;
  late FakeMic mic;
  late List<EngineJob> jobs;

  Future<void> shot(WidgetTester tester, String name) async {
    debugDisableShadows = false;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/$name.png'));
    debugDisableShadows = true;
  }

  Future<void> start(WidgetTester tester, {Brightness brightness = Brightness.light, Map<String, Object> more = const {}, bool key = true}) async {
    debugDisableShadows = false;
    addTearDown(() => debugDisableShadows = true);
    ear = FakeEar(hasKey: key);
    mic = FakeMic();
    jobs = [];
    await pumpApp(
      tester,
      page: 3,
      brightness: brightness,
      ear: ear,
      mic: mic,
      more: more,
      // (the test's engine: the fifth word of the take, and the whole of its fourteenth)
      engine: (job) async {
        jobs.add(job);
        return engineSays(word: 4, wholeWord: 13);
      },
    );
  }

  Future<void> settle(WidgetTester tester, [int turns = 6]) async {
    for (var i = 0; i < turns; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  // «تسميع», the model made ready, «ابدأ التلاوة»: the microphone is open.
  Future<void> listening(WidgetTester tester) async {
    await tester.tap(find.bySemanticsLabel('تسميع'));
    await settle(tester, 12);
    await tester.tap(find.byKey(const ValueKey('ts-begin')));
    await settle(tester);
  }

  List<int> ayah(int s, int a) => said(unitsOf(fixtureRow(s, a).words));

  // What the model hears comes a little at a time, as a real recitation does: the following walks with it.
  Future<void> hearing(WidgetTester tester, FakeTake take, List<int> all, {int step = 12}) async {
    for (var k = step; k < all.length; k += step) {
      take.hear(all.sublist(0, k));
      await settle(tester, 2);
    }
    take.hear(all);
    await settle(tester);
  }

  // Ayat 7 and 8 of al-Baqarah recited whole, a stop, then the first three words of ayah 9.
  Future<void> recite(WidgetTester tester) async {
    await listening(tester);
    final first = ear.takes.single..heads = someHeads();
    mic.line.speak(430);
    await settle(tester);
    final two = [...ayah(2, 7), ...ayah(2, 8)];
    await hearing(tester, first, two);
    mic.line.speak(600, loud: false);
    await settle(tester);
    first.hear(two);
    await settle(tester, 10);
    final next = ear.takes.last;
    mic.line.speak(430);
    await settle(tester);
    await hearing(tester, next, said(unitsOf(fixtureRow(2, 9).words.take(3).toList())), step: 6);
  }

  testWidgets('«تسميع» brings the bar, makes the model ready and waits for the red button', (tester) async {
    await start(tester);
    final r = reader(tester);
    await tester.tap(find.bySemanticsLabel('تسميع'));
    await tester.pump();
    expect(r.reciting, isTrue);
    expect(find.byType(ReciteBar), findsOneWidget);
    expect(r.tasmee.begin, 'wait');
    await settle(tester, 12);
    expect(r.tasmee.status, 'جاهز. اضغط الزر الأحمر «ابدأ التلاوة» واسمح بالميكروفون.');
    expect(r.tasmee.begin, 'go');
    await tester.tap(find.byKey(const ValueKey('ts-begin')));
    await settle(tester);
    expect(mic.lines.length, 1);
    expect(r.tasmee.live, isTrue);
    expect(find.byKey(const ValueKey('ts-begin')), findsNothing);
    // the square ends the sitting: the bar goes
    await tester.tap(find.byKey(const ValueKey('ts-end')));
    await settle(tester, 12);
    expect(r.reciting, isFalse);
    expect(find.byType(ReciteBar), findsNothing);
    expect(mic.line.closed, isTrue);
    expect(r.lit.recite, isNull);
  });

  testWidgets('a build with no key says the recitation is not set up', (tester) async {
    await start(tester, key: false);
    await tester.tap(find.bySemanticsLabel('تسميع'));
    await settle(tester);
    expect(reader(tester).tasmee.status, 'التسميع غير مفعّل في هذه النسخة.');
    expect(find.byKey(const ValueKey('ts-begin')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('ts-end')));
    await settle(tester);
  });

  testWidgets('the page shows what was read, hides the rest, and the review window lists what the engine gave', (tester) async {
    await start(tester);
    final r = reader(tester);
    await recite(tester);
    final lit = r.lit.recite!;
    expect(lit.now, '2:9:3');
    expect(lit.wordShown('2:6:5'), isTrue); // before where the reading began: left in sight
    expect(lit.wordShown('2:7:1'), isTrue);
    expect(lit.wordShown('2:9:3'), isTrue);
    expect(lit.wordShown('2:9:4'), isFalse);
    expect(lit.wordShown('2:10:1'), isFalse);
    expect(lit.flagged, {'2:7:5', '2:8:2'});
    expect(jobs.length, 1);
    expect(find.text('للمراجعة: ٢'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('ts-fb')));
    await settle(tester);
    expect(r.reviewOpen, isTrue);
    expect(find.byType(ReviewWindow), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('fb-go-2:8:2-1')));
    await settle(tester);
    expect(r.reviewOpen, isFalse);
    // the eye: the ayat in sight
    await tester.tap(find.byKey(const ValueKey('ts-eye')));
    await settle(tester);
    expect(r.lit.recite!.wordShown('2:10:1'), isTrue);
    expect(r.tasmee.hide, isFalse);
    await tester.tap(find.byKey(const ValueKey('ts-end')));
    await settle(tester, 12);
    expect(r.mine.sessions.length, 1);
  });

  testWidgets('recite-wait-003', (tester) async {
    await start(tester);
    ear.hold = Completer<void>();
    await tester.tap(find.bySemanticsLabel('تسميع'));
    await tester.pump();
    await shot(tester, 'recite-wait-003');
    ear.hold!.complete();
    await settle(tester, 12);
    await tester.tap(find.byKey(const ValueKey('ts-end')));
    await settle(tester);
  });

  testWidgets('recite-download-003', (tester) async {
    await start(tester);
    ear
      ..download = const [(37, 100)]
      ..held = Completer<void>();
    await tester.tap(find.bySemanticsLabel('تسميع'));
    await tester.pump();
    await tester.pump();
    expect(reader(tester).tasmee.progress, .37);
    expect(find.byKey(const ValueKey('ts-prog')), findsOneWidget);
    await shot(tester, 'recite-download-003');
    ear.held!.complete();
    await settle(tester, 12);
    expect(find.byKey(const ValueKey('ts-prog')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('ts-end')));
    await settle(tester);
  });

  testWidgets('recite-go-003', (tester) async {
    await start(tester);
    await tester.tap(find.bySemanticsLabel('تسميع'));
    await settle(tester, 12);
    await shot(tester, 'recite-go-003');
    await tester.tap(find.byKey(const ValueKey('ts-end')));
    await settle(tester);
  });

  testWidgets('recite-listening-003', (tester) async {
    await start(tester);
    await listening(tester);
    await shot(tester, 'recite-listening-003');
    await tester.tap(find.byKey(const ValueKey('ts-end')));
    await settle(tester, 12);
  });

  for (final (name, brightness) in const [('recite-read-003', Brightness.light), ('recite-read-003-dark', Brightness.dark)]) {
    testWidgets(name, (tester) async {
      await start(tester, brightness: brightness);
      await recite(tester);
      await shot(tester, name);
      await tester.tap(find.byKey(const ValueKey('ts-end')));
      await settle(tester, 12);
    });
  }

  testWidgets('recite-shown-003', (tester) async {
    await start(tester, more: {'iqra-tshide': '0'});
    await recite(tester);
    await shot(tester, 'recite-shown-003');
    await tester.tap(find.byKey(const ValueKey('ts-end')));
    await settle(tester, 12);
  });

  testWidgets('recite-nomark-003', (tester) async {
    await start(tester, more: {'iqra-tsmark': '1'});
    await recite(tester);
    await shot(tester, 'recite-nomark-003');
    await tester.tap(find.byKey(const ValueKey('ts-end')));
    await settle(tester, 12);
  });

  testWidgets('recite-imam-003', (tester) async {
    await start(tester);
    await recite(tester);
    await tester.tap(find.byKey(const ValueKey('ts-imam')));
    await settle(tester);
    expect(reader(tester).tasmee.imam, isTrue);
    // (the eye stays: the imam may hide the ayat, for this sitting only: Ahmad, 19 Dec 2026)
    expect(find.byKey(const ValueKey('ts-eye')), findsOneWidget);
    await shot(tester, 'recite-imam-003');
    final kept = reader(tester).widget.store.get('tshide', '1');
    await tester.tap(find.byKey(const ValueKey('ts-eye')));
    await settle(tester);
    expect(reader(tester).tasmee.hide, isTrue);
    expect(reader(tester).widget.store.get('tshide', '1'), kept);
    await tester.tap(find.byKey(const ValueKey('ts-end')));
    await settle(tester, 12);
  });

  testWidgets('recite-review-003', (tester) async {
    await start(tester);
    await recite(tester);
    await tester.tap(find.byKey(const ValueKey('ts-fb')));
    await settle(tester);
    await shot(tester, 'recite-review-003');
    await tester.tap(find.byKey(const ValueKey('fb-close')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('ts-end')));
    await settle(tester, 12);
  });

  testWidgets('recite-guide-003', (tester) async {
    await start(tester);
    await tester.tap(find.bySemanticsLabel('تسميع'));
    await settle(tester, 12);
    await tester.tap(find.byKey(const ValueKey('ts-help')));
    await settle(tester);
    expect(find.byType(ReciteGuide), findsOneWidget);
    await shot(tester, 'recite-guide-003');
    await tester.tap(find.byKey(const ValueKey('tsg-ok')));
    await settle(tester);
    expect(reader(tester).reciteGuideOpen, isFalse);
    await tester.tap(find.byKey(const ValueKey('ts-end')));
    await settle(tester);
  });
}
