// The videos shared: ayat in a reciter's voice, what is recited coloured as it is heard; a voice comment on its card.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobin/media/sounds.dart';
import 'package:mobin/mushaf/reader_screen.dart';
import 'package:mobin/audio/reciter_list.dart';
import 'package:mobin/share/share_window.dart';
import 'package:mobin/sheet/place_sheet.dart';

import 'mp3_support.dart';
import 'recite_support.dart';
import 'share_test.dart' show FakeSender;
import 'support.dart';

void main() {
  setUpAll(loadFonts);
  ReaderScreenState reader(WidgetTester tester) => tester.state<ReaderScreenState>(find.byType(ReaderScreen));
  ShareWindowState window(WidgetTester tester) => tester.state<ShareWindowState>(find.byType(ShareWindow));
  Finder key(String k) => find.byKey(ValueKey(k));
  const ayah = Place(page: 3, surah: 2, ayah: '2:7');
  final at = (jsonDecode(File('test/fixtures/site/timings/11/002.json').readAsStringSync()) as Map<String, dynamic>)['at'] as Map<String, dynamic>;

  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('vid'));
  tearDown(() => dir.deleteSync(recursive: true));

  Future<void> press(WidgetTester tester, String k) async {
    await tester.ensureVisible(key(k));
    await tester.pumpAndSettle();
    await tester.tap(key(k));
    await tester.pumpAndSettle();
  }

  // (the pictures are painted by the engine, out of the test's own clock: waited for until [done])
  Future<void> until(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 1500 && !done(); i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  testWidgets('ayat alone in a reciter\'s voice: cut from the first ayah to the last, a picture each time the colour moves', (tester) async {
    final sounds = FakeSounds(), sender = FakeSender();
    await pumpApp(tester, page: 3, sender: sender, sounds: sounds, soundFiles: SoundFiles(dir), more: const {'iqra-wmark': '', 'iqra-rvreciter': '11'});
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    reader(tester).open(ayah, Level.ayah);
    await tester.pumpAndSettle();
    await press(tester, 'sheet-share');
    expect(key('shr-rv'), findsNothing); // (the ayah with its content: no reciter's video)
    await press(tester, 'shr-kind-bare');
    await press(tester, 'shr-from');
    await press(tester, 'choice-6');
    await until(tester, () => window(tester).rv.isNotEmpty);
    expect(key('shr-rv-row'), findsOneWidget);
    expect(window(tester).rc, '11');
    expect(window(tester).rv.every((r) => r.timedIn(2)), isTrue);
    // the reciter as in every other list of them: the source and how far it is timed under the name (Ahmad, 19 Dec 2026)
    await tester.pumpAndSettle();
    expect(find.descendant(of: key('shr-rv-reciter'), matching: find.textContaining('مزمّنة على مستوى', findRichText: true)), findsOneWidget);
    await tester.ensureVisible(key('shr-rv-reciter'));
    await tester.pumpAndSettle();
    await tester.tap(key('shr-rv-reciter'));
    await tester.pumpAndSettle();
    expect(find.byType(ReciterList), findsOneWidget);
    await tester.tap(key('rp-11'));
    await tester.pumpAndSettle();
    expect(find.byType(ReciterList), findsNothing);

    await tester.ensureVisible(key('shr-rv'));
    await tester.pumpAndSettle();
    // a phone that cannot make it: what its encoder answered is shown (Ahmad's iPhone, 24 Dec 2026)
    sounds.videoFails = 'AVFoundationErrorDomain -11800';
    await tester.tap(key('shr-rv'));
    await until(tester, () => window(tester).msg.startsWith('تعذّر'));
    expect(window(tester).msg, 'تعذّر تجهيز الملف. (start: AVFoundationErrorDomain -11800)');
    expect(key('shr-made'), findsNothing);
    sounds.videoFails = null;
    await tester.ensureVisible(key('shr-rv'));
    await tester.pumpAndSettle();
    await tester.tap(key('shr-rv'));
    await tester.pump();
    expect(key('shr-busy'), findsOneWidget);
    await until(tester, () => window(tester).made != null);
    expect(key('shr-busy'), findsNothing);
    // the video waits for the reader: kept in the phone, shared, or both, made once (Ahmad, 24 Dec 2026)
    expect(sender.sent, isEmpty);
    sender.mayKeep = false;
    await tester.tap(key('shr-made-keep'));
    await tester.pumpAndSettle();
    expect(window(tester).madeMsg, startsWith('لم يُحفظ'));
    sender.mayKeep = true;
    await tester.tap(key('shr-made-keep'));
    await tester.pumpAndSettle();
    expect(sender.kept, ['mobin.app-ayat-2-6-7-r11.mp4']);
    expect(window(tester).madeMsg, startsWith('حُفظ الفيديو'));
    await tester.tap(key('shr-made-send'));
    await tester.pumpAndSettle();
    expect(sender.sent.single.$1, 'mobin.app-ayat-2-6-7-r11.mp4');
    expect(sender.sent.single.$2, 'video/mp4');
    expect(window(tester).madeMsg, 'تمت المشاركة.');
    final look = Platform.environment['MADE_SHOT'];
    if (look != null) await expectLater(find.byType(ReaderScreen), matchesGoldenFile(look));
    await tester.tap(key('shr-made-done'));
    await tester.pumpAndSettle();
    expect(key('shr-made'), findsNothing);
    expect(key('shr-rv'), findsOneWidget);
    expect(dir.listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.mp4')), isEmpty); // (handed out, not kept)

    final v = sounds.videos.single;
    final st = ((at['6'] as List)[0] as num).toInt() - 200, voiced = ((at['7'] as List)[1] as num).toInt();
    // a little before the voice and a little after it, so no letter is clipped (Ahmad, 26 Dec 2026)
    final next = ((at['8'] as List)[0] as num).toInt(), en = voiced + (next - voiced < 200 ? 100 : 200);
    expect((v.w, v.fps), (1080, 15));
    // the sound: only the stretch is fetched, and it begins where asked, to the frame (Ahmad, 24 Dec 2026)
    expect(sounds.read.map((r) => r.$1).toSet(), {'https://example.invalid/recitations/11/002.mp3'});
    expect(frameNo(sounds.heard.single, 0) * frameMs + v.from, closeTo(st, 1));
    expect(v.to - v.from, closeTo(en - st, 1));
    expect(File(v.audio).existsSync(), isFalse); // (not kept)
    expect(v.h.isEven, isTrue);
    expect(v.frames.length, ((en - st) / 1000 * 15).ceil());
    expect(v.frames.first, isNotNull);
    expect(v.frames.first!.length, v.w * v.h * 4);
    // the colour moves word by word: a new picture then, the one before again otherwise
    final drawn = v.frames.whereType<Uint8List>().length;
    expect(drawn, greaterThan(10));
    expect(drawn, lessThan(v.frames.length ~/ 2));
    // (for a look by eye: VIDEO_SHOT=dir writes a picture from the middle)
    final shot = Platform.environment['VIDEO_SHOT'];
    if (shot != null) {
      final mid = v.frames.sublist(0, v.frames.length ~/ 2).whereType<Uint8List>().last;
      await tester.runAsync(() async {
        final buf = await ui.ImmutableBuffer.fromUint8List(mid);
        final desc = ui.ImageDescriptor.raw(buf, width: v.w, height: v.h, pixelFormat: ui.PixelFormat.rgba8888);
        final im = (await (await desc.instantiateCodec()).getNextFrame()).image;
        File('$shot/rv-mid.png').writeAsBytesSync((await im.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
      });
    }
  });

  testWidgets('a voice comment as a video: its card the picture, the voice the sound', (tester) async {
    final sounds = FakeSounds(), sender = FakeSender();
    File('${dir.path}/voice/vn1.m4a')
      ..createSync(recursive: true)
      ..writeAsBytesSync([1, 2, 3]);
    await pumpApp(
      tester,
      page: 3,
      sender: sender,
      sounds: sounds,
      soundFiles: SoundFiles(dir),
      more: {
        'iqra-wmark': '',
        'iqra-author-asked': '1',
        'iqra-notes': jsonEncode({
          'ayah:2:7': {
            't': 'الختم على القلوب عقوبة.',
            'voice': {'id': 'vn1', 'ms': 4200, 'type': 'audio/mp4'},
            'u': 1766000000000,
            'c': 1766000000000,
            'page': 3,
            'surah': 2,
          },
        }),
      },
    );
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    reader(tester).open(ayah, Level.ayah);
    await tester.pumpAndSettle();
    tester.widget<GestureDetector>(key('tab-my-notes-ayah')).onTap!();
    await tester.pumpAndSettle();
    await press(tester, 'note-share');
    expect(key('shr-rv'), findsNothing);
    await tester.ensureVisible(key('shr-video'));
    await tester.pumpAndSettle();
    await tester.tap(key('shr-video'));
    await tester.pump();
    await until(tester, () => window(tester).made != null);
    await tester.tap(key('shr-made-send'));
    await tester.pumpAndSettle();
    expect(sender.sent.single.$2, 'video/mp4');
    expect(sender.sent.single.$1, endsWith('.mp4'));
    final v = sounds.videos.single;
    expect((v.audio, v.from, v.to, v.w, v.fps), ('${dir.path}/voice/vn1.m4a', 0, 4200, 1080, 10));
    expect(v.h, inInclusiveRange(1080, 1920));
    expect(v.frames.length, 42);
    expect(v.frames.first, isNotNull);
    expect(v.frames.skip(1).every((f) => f == null), isTrue); // (one picture all along)
  });
}
