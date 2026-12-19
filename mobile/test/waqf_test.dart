// «مرشد»: al-Husary's stops in the Mu'allim mushaf, each sentence of an ayah shaded in one of two tones in turn (the
// web app's markWaqf); with the thematic division on too, each subject a line under its words. Held to the web's picture.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/app.dart';
import 'package:mobin/data/waqf.dart';
import 'package:mobin/mushaf/reader_screen.dart';

import 'support.dart';

void main() {
  setUpAll(loadFonts);
  ReaderScreenState reader(WidgetTester tester) => tester.state<ReaderScreenState>(find.byType(ReaderScreen));
  const quiet = {'iqra-wmark': '', 'iqra-apptour': '9', 'iqra-tstour': '9'};

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pumpAndSettle();
    }
  }

  test('the sentences: a stop gone back from keeps its tone, and the words read again come in both bands', () {
    final w = Waqf.parse({
      'reciters': [
        {'id': 'muallim'},
        {'id': 'other'},
      ],
      's': {
        '2:3:5': [1],
        '2:5:4': [
          1,
          {'0': '2:5:2'},
        ],
        '2:5:7': [2], // (another reciter's stop: not the guide's)
      },
    }, (a) => {'2:3': 9, '2:5': 10}[a] ?? 0);
    expect(w.sentences('2:3'), [(1, 5, 0), (6, 9, 1)]);
    expect(w.sentences('2:5'), [(1, 4, 0), (2, 10, 0)]);
    expect(w.sentences('2:4'), isEmpty);
    final site = Waqf.parse(jsonDecodeFile('../public/data/waqf.json'), (_) => 20);
    expect(site.guide['2:7'], [(6, 0), (9, 0)]);
  });

  for (final (name, more) in [
    ('wq', <String, Object>{'iqra-waqf': '1'}),
    ('wq-tp', <String, Object>{'iqra-waqf': '1', 'iqra-topics': '1'}),
  ]) {
    testWidgets(name, (tester) async {
      await pumpApp(tester, page: 3, more: {...quiet, ...more});
      await settle(tester);
      expect(reader(tester).ground.waqf, isNotNull);
      await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/$name.png'));
    });
  }

  testWidgets('off: nothing of it', (tester) async {
    await pumpApp(tester, page: 3, more: quiet);
    await settle(tester);
    expect(reader(tester).ground.waqf, isNull);
  });
}

Object? jsonDecodeFile(String path) => const JsonDecoder().convert(File(path).readAsStringSync());
