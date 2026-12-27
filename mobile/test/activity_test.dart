// «الجلسات» و«الختمة» و«خريطة الحفظ» و«الإحصاءات» in «مساحتي», held to the web app's own pictures of the same activity
// on the same day (mobin.app, 18 Dec 2026, after fd5adbc: the choices of a row share its width).
import 'dart:convert';
import 'dart:io';

import 'package:mobin/media/sounds.dart';
import 'package:mobin/ui/exact_text.dart';

import 'recite_support.dart' show FakeSounds;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/app.dart';
import 'package:mobin/mushaf/reader_screen.dart';
import 'package:mobin/space/space_window.dart';

import 'support.dart';

void main() {
  setUpAll(loadFonts);
  ReaderScreenState reader(WidgetTester tester) => tester.state<ReaderScreenState>(find.byType(ReaderScreen));
  final now = DateTime(2026, 12, 18, 21).millisecondsSinceEpoch;
  const h = 3600000, d = 86400000;
  Map<String, dynamic> s(int t, int dur, String k, List<List<int>> r, [Map<String, dynamic> more = const {}]) => {'t': t, 'd': dur, 'k': k, 'r': r, ...more};
  final sessions = [
    s(
      now - h,
      600,
      'r',
      [
        [7, 19],
      ],
      {
        'w': 1,
        'j': 13,
        'f': ['2:9:3'],
        'fl': [
          ['2:9:3', 'sub', 'ي', 'ا', 'يُخَٰدِعُونَ'],
        ],
      },
    ),
    s(
      now - 2 * h,
      300,
      'h',
      [
        [0, 6],
      ],
      {'h': 2},
    ),
    s(now - d - h, 1500, 'h', [
      [0, 6],
      [7, 40],
    ]),
    s(now - 3 * d, 240, 'r', [
      [0, 6],
    ]),
    s(now - 3 * d - h, 900, 'h', [
      [6200, 6235],
    ]),
  ];
  final act = {
    's': {for (final x in sessions) '${x['t']}': x},
    'kh': {
      'last': 19,
      'done': [
        [0, 19],
      ],
      'n': 1,
    },
    'lk': {
      'last': 30,
      'done': [
        [0, 30],
      ],
      'n': 0,
    },
    'rn': 2,
    'plans': [
      {
        'id': 'p1',
        'kind': 'read',
        'tpl': 'week',
        'days': 0,
        'start': DateTime(2026, 12, 16).millisecondsSinceEpoch,
        'segs': [
          [0, 668],
          [669, 1363],
          [1364, 2028],
          [2029, 2931],
          [2932, 3787],
          [3788, 4629],
          [4630, 6235],
        ],
        'done': {'0': now - 2 * d},
        'hl': true,
        'n': 1,
      },
    ],
  };

  Future<void> open(WidgetTester tester, SpaceTab tab, {Sounds? sounds, SoundFiles? soundFiles, Map<String, Object?>? activity}) async {
    await pumpApp(tester, page: 3, more: {'iqra-activity': jsonEncode(activity ?? act)}, clock: () => now, ayat: wholeAyat(), sounds: sounds, soundFiles: soundFiles);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    reader(tester).openSpace(tab);
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100))); // (the letters are read)
    await tester.pumpAndSettle();
  }

  for (final (name, tab) in const [('log', SpaceTab.log), ('khatma', SpaceTab.khatma), ('hifz', SpaceTab.hifz), ('stats', SpaceTab.stats)]) {
    testWidgets('t-$name', (tester) async {
      debugDisableShadows = false;
      await open(tester, tab);
      await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/t-$name-1.png'));
      final body = tester.state<ScrollableState>(find.descendant(of: find.byKey(ValueKey('space-body-${tab.name}')), matching: find.byType(Scrollable)).first).position;
      body.jumpTo(600.0.clamp(0, body.maxScrollExtent));
      await tester.pumpAndSettle();
      await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/t-$name-2.png'));
      debugDisableShadows = true;
    });
  }

  testWidgets('a sitting is taken away from «الجلسات»; its flags open under it', (tester) async {
    await open(tester, SpaceTab.log);
    final id = '${now - h}';
    expect(find.text('يُخَٰدِعُونَ', findRichText: true), findsNothing);
    await tester.tap(find.byKey(ValueKey('session-flags-$id')));
    await tester.pumpAndSettle();
    expect(find.textContaining('يُخَٰدِعُونَ', findRichText: true), findsOneWidget);
    await tester.tap(find.byKey(ValueKey('session-del-$id')));
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('session-$id')), findsNothing);
    expect(reader(tester).mine.sessions[id], {'del': true, 't': now - h});
  });

  testWidgets('«التسجيلات»: the sessions kept with a recording, each to be heard and shared', (tester) async {
    final dir = Directory.systemTemp.createTempSync('recs'), id = '${now - h}';
    addTearDown(() => dir.deleteSync(recursive: true));
    File('${dir.path}/recordings/$id.m4a')
      ..createSync(recursive: true)
      ..writeAsBytesSync([1, 2, 3]);
    await open(tester, SpaceTab.log, sounds: FakeSounds(), soundFiles: SoundFiles(dir));
    for (var i = 0; i < 100 && find.byKey(ValueKey('session-play-$id')).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60))); // (the device's files answer, however slowly)
      await tester.pump();
    }
    expect(find.byKey(ValueKey('session-play-$id')), findsOneWidget);
    await tester.tap(find.text('التسجيلات').last);
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('session-$id')), findsOneWidget);
    expect(find.byType(ExactText).evaluate().map((e) => (e.widget as ExactText).text), contains('مرتّبة بترتيب المصحف: بالسورة ثم الآية التي بدأت منها الجلسة.'));
    await tester.tap(find.byKey(ValueKey('session-play-$id')));
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('session-sound-$id')), findsOneWidget);
    expect(find.byKey(ValueKey('session-play-$id')), findsNothing);
  });
  // Ahmad, 25 Dec 2026: «الختمة المسجلة لا يمكن الاستماع لمفرداتها إلا من تبويب الجلسات».
  group('the recorded khatma\'s recordings are heard from the khatma itself', () {
    final fatiha = '${now - 3 * d}', baqarah = '${now - h}', hidden = '${now - 2 * h}';
    Directory kept() {
      final dir = Directory.systemTemp.createTempSync('khrecs');
      addTearDown(() => dir.deleteSync(recursive: true));
      for (final id in [fatiha, baqarah, hidden]) {
        File('${dir.path}/recordings/$id.m4a')
          ..createSync(recursive: true)
          ..writeAsBytesSync([1, 2, 3]);
      }
      return dir;
    }

    Future<void> wait(WidgetTester tester, Key key) async {
      for (var i = 0; i < 100 && find.byKey(key).evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60))); // (the device's files answer, however slowly)
        await tester.pump();
      }
    }

    List<String> said(WidgetTester tester) => [for (final e in find.byType(ExactText).evaluate()) (e.widget as ExactText).text];

    testWidgets('«الختمة» ← «صوتية»: the whole list in the mushaf\'s order, the next following by itself, and each surah\'s own', (tester) async {
      final sounds = FakeSounds();
      await open(tester, SpaceTab.khatma, sounds: sounds, soundFiles: SoundFiles(kept()));
      expect(find.byKey(const ValueKey('recs-kh')), findsNothing); // (the khatma by reading has none)
      await tester.tap(find.text('صوتية'));
      await tester.pumpAndSettle();
      await wait(tester, const ValueKey('recs-kh'));
      expect(said(tester), contains('استمع إلى تسجيلات ختمتك بترتيب المصحف (٢)')); // (the sitting with the words hidden is not of this khatma)
      expect(find.byKey(ValueKey('recs-play-kh-$fatiha')), findsNothing);
      await tester.ensureVisible(find.byKey(const ValueKey('recs-kh')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('recs-kh')));
      await tester.pumpAndSettle();
      final names = said(tester);
      expect(names.indexOf('سورة الفاتحة'), greaterThan(-1));
      expect(names.indexOf('سورة البقرة من آية ١ إلى آية ١٣'), greaterThan(names.indexOf('سورة الفاتحة')));
      expect(find.byKey(ValueKey('recs-play-kh-$hidden')), findsNothing);
      await tester.ensureVisible(find.byKey(ValueKey('recs-play-kh-$baqarah'), skipOffstage: false));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('recs-play-kh-$fatiha')));
      await tester.pumpAndSettle();
      expect(find.byKey(ValueKey('recs-sound-kh-$fatiha')), findsOneWidget);
      sounds.players.last.finish(); // (heard to its end: the next of the list)
      await tester.pumpAndSettle();
      expect(find.byKey(ValueKey('recs-sound-kh-$fatiha')), findsNothing);
      expect(find.byKey(ValueKey('recs-sound-kh-$baqarah')), findsOneWidget);
      sounds.players.last.finish(); // (the last of the list: nothing follows)
      await tester.pumpAndSettle();
      expect(find.byKey(ValueKey('recs-sound-kh-$baqarah')), findsOneWidget);
      // each surah's own
      expect(find.byKey(const ValueKey('recs-kh-1'), skipOffstage: false), findsOneWidget);
      expect(find.byKey(const ValueKey('recs-kh-2'), skipOffstage: false), findsOneWidget);
      expect(find.byKey(const ValueKey('recs-kh-3'), skipOffstage: false), findsNothing);
      await tester.ensureVisible(find.byKey(const ValueKey('recs-kh-2'), skipOffstage: false));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('recs-kh-2')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(ValueKey('recs-play-kh-2-$baqarah'), skipOffstage: false));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('recs-play-kh-2-$baqarah')));
      await tester.pumpAndSettle();
      expect(find.byKey(ValueKey('recs-sound-kh-2-$baqarah'), skipOffstage: false), findsOneWidget);
      expect(find.byKey(ValueKey('recs-sound-kh-$baqarah'), skipOffstage: false), findsNothing); // (one is heard at a time)
    });

    testWidgets('none kept: the tab says how they come to be kept', (tester) async {
      await open(tester, SpaceTab.khatma, sounds: FakeSounds());
      await tester.tap(find.text('صوتية'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('recs-kh')), findsNothing);
      expect(said(tester), contains('لا تسجيلات لهذه الختمة على هذا الجهاز. فعّل «تسجيل جلساتي على هذا الجهاز» من الإعدادات ← «التسميع والتلاوة» ليُحفظ صوتك وأنت تقرأ، فتسمعه من هنا.'));
    });

    testWidgets('the recorded khatma\'s plan: the current wird\'s recordings, and each wird\'s in the calendar', (tester) async {
      final plan = {
        'id': 'pv',
        'kind': 'voice',
        'tpl': 'custom',
        'days': 3,
        'start': DateTime(2026, 12, 17).millisecondsSinceEpoch,
        'segs': [
          [0, 6],
          [7, 30],
          [31, 6235],
        ],
        'done': {'0': now - d},
        'hl': false,
        'n': 0,
      };
      await open(
        tester,
        SpaceTab.goals,
        sounds: FakeSounds(),
        soundFiles: SoundFiles(kept()),
        activity: {
          ...act,
          'plans': [plan],
        },
      );
      await wait(tester, const ValueKey('recs-plan-pv'));
      expect(said(tester), contains('تسجيلاتك في هذا الورد (١)'));
      await tester.tap(find.byKey(const ValueKey('recs-plan-pv')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('recs-play-plan-pv-$baqarah')));
      await tester.pumpAndSettle();
      expect(find.byKey(ValueKey('recs-sound-plan-pv-$baqarah')), findsOneWidget);
      await tester.ensureVisible(find.byKey(const ValueKey('plan-cal-voice'), skipOffstage: false));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('plan-cal-voice')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('recs-plan-pv-0'), skipOffstage: false), findsOneWidget);
      expect(find.byKey(const ValueKey('recs-plan-pv-1'), skipOffstage: false), findsOneWidget);
      expect(find.byKey(const ValueKey('recs-plan-pv-2'), skipOffstage: false), findsNothing);
    });
  });
}
