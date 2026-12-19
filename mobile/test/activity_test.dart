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

  Future<void> open(WidgetTester tester, SpaceTab tab, {Sounds? sounds, SoundFiles? soundFiles}) async {
    await pumpApp(tester, page: 3, more: {'iqra-activity': jsonEncode(act)}, clock: () => now, ayat: wholeAyat(), sounds: sounds, soundFiles: soundFiles);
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
}
