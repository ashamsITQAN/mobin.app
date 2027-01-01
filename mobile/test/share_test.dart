// «مشاركة»: the window over the place's window, «بياناتي» and the note card; the text copied and the text file, held
// word for word to what the web app copies for the same choices (mobin.app, 18 Dec 2026: test/fixtures/share-texts.json,
// made with Playwright by pressing «نسخ النص» in its own window).
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/app.dart';
import 'package:mobin/data/tajweed.dart';
import 'package:mobin/mushaf/page_data.dart';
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

  final kept = <String>[];
  bool mayKeep = true;
  @override
  Future<bool> keepPicture(Uint8List bytes, String name) async {
    if (mayKeep) kept.add(name);
    return mayKeep;
  }

  @override
  Future<bool> keepVideo(Uint8List bytes, String name) async {
    if (mayKeep) kept.add(name);
    return mayKeep;
  }

  final printed = <(String, String)>[];
  @override
  Future<void> printDoc(String html, String name) async => printed.add((html, name));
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

  // «PDF نصي»: the document handed to the print window is the web app's printDoc, tag by tag; each ayah drawn as
  // vector outlines, as wide and as framed as the web's, in the same colours.
  testWidgets('«PDF نصي»: the document to print is the web\'s, ayah drawings included', (tester) async {
    final sender = FakeSender(), want = jsonDecode(File('test/fixtures/print-docs.json').readAsStringSync()) as Map<String, dynamic>;
    await boot(tester, sender);
    reader(tester).open(ayah, Level.ayah);
    await tester.pumpAndSettle();
    await press(tester, 'sheet-share');
    final svg = RegExp(r'<svg [^>]*viewBox="([^"]*)" width="([^"]*)">(.*?)</svg>');
    for (final (name, steps) in [
      ('one', <String>[]),
      ('three', ['shr-count-3']),
      ('bare', ['shr-kind-bare']),
    ]) {
      for (final s in steps) {
        await press(tester, s);
      }
      await tester.ensureVisible(key('shr-print'));
      await tester.pumpAndSettle();
      final n = sender.printed.length;
      await tester.tap(key('shr-print'));
      for (var i = 0; i < 400 && sender.printed.length == n; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump();
      }
      final w = want[name] as Map<String, dynamic>;
      final (html, title) = sender.printed.last;
      expect(window(tester).msg, w['msg'], reason: name);
      expect(title, w['title'], reason: name);
      // the fonts go in whole, each from the app's own files
      for (final f in ['Amiri', 'Amiri Quran', 'IBM Plex Sans Arabic']) {
        expect(html, contains('@font-face{font-family:"$f";'), reason: name);
      }
      // (the surah's name stands in the ayah's ornament, all of it outlines; the name in it is compared as the web's was)
      final framed = RegExp(r'<svg xmlns="[^"]*" viewBox="0 0 1000 [0-9.]+" width="100%"><path fill="#f7f1e1" d="M[^"]+"/><path fill="#a67c2e" d="M[^"]+"/>(<svg .*?</svg>)</svg>');
      expect(framed.allMatches(html).length, name == 'bare' ? 1 : 0, reason: name);
      final body = RegExp(r'<div id="printdoc">(.*)</div></body>', dotAll: true)
          .firstMatch(html)![1]!
          .replaceAllMapped(framed, (m) => m[1]!.replaceFirstMapped(RegExp(r' x="[^"]*" y="[^"]*" width="([0-9.]+)" height="[^"]*"'), (w) => ' width="${double.parse(w[1]!) / 10}%"'));
      // (widths to a hundredth of a per cent: the web's are of the drawing as laid out, cut to 64ths of a point)
      final cut = RegExp(r'\[svg [0-9.]+%\]');
      expect(body.replaceAllMapped(svg, (m) => '[svg]'), (w['html'] as String).replaceAll(cut, '[svg]'), reason: name);
      final drawn = svg.allMatches(body).toList(), web = (w['svgs'] as List).cast<Map<String, dynamic>>();
      expect(drawn.length, web.length, reason: name);
      for (final (i, m) in drawn.indexed) {
        // (the surah's name, from its first page, a framed one: its band reaches 2 points of the screen above and below
        // its ink on the web, 2 units of the page here, as on the card; and the web measures it against that page's
        // frame as drawn)
        final hdr = name == 'bare' && i == 0;
        final vb = m[1]!.split(' ').map(double.parse).toList(), wvb = (web[i]['vb'] as String).split(' ').map(double.parse).toList();
        for (var j = 0; j < 4; j++) {
          expect(vb[j], closeTo(wvb[j], hdr ? .75 : .05), reason: '$name svg $i viewBox');
        }
        expect(double.parse(m[2]!.replaceAll('%', '')), closeTo(double.parse((web[i]['w'] as String).replaceAll('%', '')), hdr ? .3 : .015), reason: '$name svg $i width');
        final paths = RegExp(r'<path fill="(#[0-9a-f]{6})"').allMatches(m[3]!).toList();
        expect({for (final p in paths) p[1]}, (web[i]['fills'] as List).toSet(), reason: '$name svg $i fills');
        expect(RegExp(r' d="M[-0-9.]+ [-0-9.]+[LQCZM]').allMatches(m[3]!).length, paths.length, reason: '$name svg $i outlines');
      }
    }
  });

  test('an outline written for SVG is the outline drawn', () {
    final page = MushafPage.parse(File('test/fixtures/003.mbn').readAsBytesSync());
    var count = 0;
    for (final n in page.root.all.where((n) => n.path != null).take(200)) {
      final nums = RegExp(r'-?\d+(\.\d+)?').allMatches(n.svgPath!).map((m) => double.parse(m[0]!)).toList();
      final xs = [for (var i = 0; i < nums.length; i += 2) nums[i]], ys = [for (var i = 1; i < nums.length; i += 2) nums[i]];
      final b = n.path!.getBounds();
      // (the control points of a curve may stand outside the ink; the ends of each step never do)
      expect(xs.reduce(math.min), lessThanOrEqualTo(b.left + .002));
      expect(xs.reduce(math.max), greaterThanOrEqualTo(b.right - .002));
      expect(ys.reduce(math.min), lessThanOrEqualTo(b.top + .002));
      expect(ys.reduce(math.max), greaterThanOrEqualTo(b.bottom - .002));
      count++;
    }
    expect(count, 200);
  });

  // While the page wears the tajweed colours, the ayat shared alone wear them too, as the web app shares what is shown
  // (Ahmad, 19 Dec 2026: the app shared them in black).
  for (final wmark in ['tj', '']) {
    testWidgets('ayat alone shared with the tajweed colouring ${wmark.isEmpty ? 'off: in ink' : 'on: in its colours'}', (tester) async {
      await boot(tester, FakeSender(), more: {'iqra-wmark': wmark});
      reader(tester).open(ayah, Level.ayah);
      await tester.pumpAndSettle();
      await press(tester, 'sheet-share');
      await press(tester, 'shr-kind-bare');
      await previewed(tester);
      final png = window(tester).png!;
      final rgba = (await tester.runAsync(() async {
        final codec = await ui.instantiateImageCodec(png), im = (await codec.getNextFrame()).image;
        return (await im.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List();
      }))!;
      final colours = {for (final (light, _) in tjColors.values) (light.r * 255).round() << 16 | (light.g * 255).round() << 8 | (light.b * 255).round()};
      var n = 0;
      for (var i = 0; i < rgba.length; i += 4) {
        if (colours.contains(rgba[i] << 16 | rgba[i + 1] << 8 | rgba[i + 2])) n++;
      }
      if (wmark == 'tj') {
        expect(n, greaterThan(200));
      } else {
        expect(n, lessThan(20));
      }
    });
  }
}
