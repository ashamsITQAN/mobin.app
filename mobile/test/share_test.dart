// «مشاركة»: the window over the place's window, «بياناتي» and the note card; the text copied and the text file, held
// word for word to what the web app copies for the same choices (mobin.app, 18 Dec 2026: test/fixtures/share-texts.json,
// made with Playwright by pressing «نسخ النص» in its own window).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/app.dart';
import 'package:mobin/mushaf/reader_screen.dart';
import 'package:mobin/share/share_window.dart';
import 'package:mobin/sheet/place_sheet.dart';

import 'support.dart';

class FakeSender implements Sender {
  final sent = <(String, String, String)>[];
  final bytes = <Uint8List>[];
  @override
  Future<String> send(Uint8List bytes, String name, String mime, {String? text}) async {
    this.bytes.add(bytes);
    sent.add((name, mime, mime.startsWith('text/') ? utf8.decode(bytes) : ''));
    return 'shared';
  }
}

void main() {
  setUpAll(loadFonts);
  final web = jsonDecode(File('test/fixtures/share-texts.json').readAsStringSync()) as Map<String, dynamic>;
  ReaderScreenState reader(WidgetTester tester) => tester.state<ReaderScreenState>(find.byType(ReaderScreen));
  ShareWindowState window(WidgetTester tester) => tester.state<ShareWindowState>(find.byType(ShareWindow));
  Finder key(String k) => find.byKey(ValueKey(k));
  const ayah = Place(page: 3, surah: 2, ayah: '2:7');

  late String clip;
  setUp(() => clip = '');
  Future<void> boot(WidgetTester tester, Sender sender, {Map<String, Object> more = const {}}) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') clip = (call.arguments as Map)['text'] as String;
      return null;
    });
    await pumpApp(tester, page: 3, sender: sender, more: {'iqra-wmark': '', ...more});
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  }

  Future<void> press(WidgetTester tester, String k) async {
    await tester.ensureVisible(key(k));
    await tester.pumpAndSettle();
    await tester.tap(key(k));
    await tester.pumpAndSettle();
  }

  Future<String> copied(WidgetTester tester) async {
    await press(tester, 'shr-copy');
    expect(window(tester).msg, 'نُسخ النص.');
    return clip;
  }

  testWidgets('an ayah with its tafsir, then three ayat, then the ayah alone and three ayat alone: as the web copies them', (tester) async {
    await boot(tester, FakeSender());
    reader(tester).open(ayah, Level.ayah);
    await tester.pumpAndSettle();
    await press(tester, 'sheet-share');
    expect(reader(tester).shareOpen, isTrue);
    expect(window(tester).what, web['one']['what']);
    expect(await copied(tester), web['one']['text']);

    await press(tester, 'shr-count-3');
    expect(window(tester).what, web['three']['what']);
    expect(await copied(tester), web['three']['text']);

    await press(tester, 'shr-kind-bare');
    expect(window(tester).what, web['bare']['what']);
    expect(key('shr-count-row'), findsNothing);
    expect(await copied(tester), web['bare']['text']);

    await press(tester, 'shr-from');
    await press(tester, 'choice-6');
    await press(tester, 'shr-to');
    await press(tester, 'choice-8');
    expect(window(tester).what, web['range']['what']);
    expect(window(tester).doc!.range!.caption, 'الآيات ٦–٨ · الصفحة ٣');
    expect(await copied(tester), web['range']['text']);

    // the device's back closes it alone; the place's window stays
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(reader(tester).shareOpen, isFalse);
    expect(key('sheet-share'), findsOneWidget);
  });

  testWidgets('the text file goes to the phone\'s sheet of sharing, named as the web names it', (tester) async {
    final sender = FakeSender();
    await boot(tester, sender);
    reader(tester).open(ayah, Level.ayah);
    await tester.pumpAndSettle();
    await press(tester, 'sheet-share');
    await press(tester, 'shr-txt');
    expect(sender.sent.single, ('mobin.app-al-mokhtasar-2-7.txt', 'text/plain', web['one']['text']));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
    expect(window(tester).msg, 'تمت المشاركة.');
    await press(tester, 'shr-close');
    expect(reader(tester).shareOpen, isFalse);
  });

  testWidgets('a note is shared from its card and from «بياناتي»; a mark from «بياناتي»', (tester) async {
    const t = 1766000000000;
    await boot(
      tester,
      FakeSender(),
      more: {
        'iqra-author-asked': '1',
        'iqra-marks': jsonEncode({
          'hifz': {'key': '2:7', 'page': 3, 't': t},
        }),
        'iqra-notes': jsonEncode({
          'ayah:2:7': {'t': 'الختم على القلوب عقوبة.', 'u': t, 'c': t, 'page': 3, 'surah': 2},
        }),
      },
    );
    reader(tester).open(ayah, Level.ayah);
    await tester.pumpAndSettle();
    tester.widget<GestureDetector>(key('tab-my-notes-ayah')).onTap!();
    await tester.pumpAndSettle();
    await press(tester, 'note-share');
    expect(window(tester).what, 'تعليقي · سورة البقرة · الآية ٧');
    expect(key('shr-count-row'), findsNothing);
    expect(key('shr-kind-row'), findsNothing);
    final note = await copied(tester);
    expect(note, startsWith((web['one']['text'] as String).split('\n').first));
    expect(note, contains('[سورة البقرة · الآية ٧]\nتعليقي\n\nالختم على القلوب عقوبة.\n\n— '));
    reader(tester).close();
    await tester.pumpAndSettle();

    await reader(tester).shareItem('hifz');
    await tester.pumpAndSettle();
    expect(window(tester).what, 'سورة البقرة · الآية ٧');
    expect(await copied(tester), endsWith('[سورة البقرة · الآية ٧]\n\nعلامة الحفظ\n\n— وُضعت ${window(tester).doc!.foot.substring(6)} · تطبيق مبين · mobin.app'));
  });

  /// The picture previewed, waited for (it is painted by the engine, out of the test's own clock), and shown.
  Future<void> previewed(WidgetTester tester) async {
    await tester.runAsync(() async {
      for (var i = 0; i < 200 && window(tester).png == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });
    await tester.pump();
    final img = tester.widget<Image>(find.descendant(of: key('shr-preview'), matching: find.byType(Image)));
    await tester.runAsync(() => precacheImage(img.image, tester.element(key('shr-preview'))));
    await tester.pumpAndSettle();
  }

  for (final (name, steps) in <(String, List<String>)>[
    ('share-1', []),
    ('share-3', ['shr-count-3']),
    ('share-bare', ['shr-kind-bare']),
  ]) {
    testWidgets(name, (tester) async {
      debugDisableShadows = false;
      await boot(tester, FakeSender());
      reader(tester).open(ayah, Level.ayah);
      await tester.pumpAndSettle();
      await press(tester, 'sheet-share');
      for (final k in steps) {
        await press(tester, k);
      }
      await previewed(tester);
      await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/$name.png'));
      debugDisableShadows = true;
    });
  }

  testWidgets('the picture previewed is the one shared; a PDF of A4 pages', (tester) async {
    final sender = FakeSender();
    await boot(tester, sender);
    reader(tester).open(ayah, Level.ayah);
    await tester.pumpAndSettle();
    await press(tester, 'sheet-share');
    await previewed(tester);
    final seen = window(tester).png!;
    await tester.ensureVisible(key('shr-png'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(key('shr-png'));
      for (var i = 0; i < 100 && sender.sent.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    expect(sender.sent.single.$1, 'mobin.app-al-mokhtasar-2-7.png');
    expect(sender.bytes.single, seen);
    await tester.ensureVisible(key('shr-pdf'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(key('shr-pdf'));
      for (var i = 0; i < 600 && sender.sent.length < 2; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
    expect(window(tester).msg, 'تمت المشاركة.');
    expect((sender.sent.last.$1, sender.sent.last.$2), ('mobin.app-al-mokhtasar-2-7.pdf', 'application/pdf'));
    final pdf = latin1.decode(sender.bytes.last);
    expect(pdf, startsWith('%PDF-1.4'));
    expect(pdf, contains('/Type /Pages /Count 1 '));
    expect(pdf, contains('/Width 1080 /Height 1528'));
    expect(pdf.trimRight(), endsWith('%%EOF'));
  });
}
