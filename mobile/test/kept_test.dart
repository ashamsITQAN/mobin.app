// «التلاوات» of «دون اتصال»: a recitation's sound kept on the phone (lib/audio/kept.dart), played from there with a
// connection and without one (Recitations.track), and its part of the settings, with the web app's own words (its
// offrPaint(), offrAsk() and offrStart()).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/rendering.dart' show debugDisableShadows;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Scrollable, ValueKey;
import 'package:mobin/app.dart';
import 'package:mobin/audio/kept.dart';
import 'package:mobin/audio/recitations.dart';
import 'package:mobin/data/content.dart';
import 'package:mobin/data/store.dart';
import 'package:mobin/mushaf/reader_screen.dart';
import 'package:mobin/settings/settings_sheet.dart';
import 'package:mobin/ui/exact_text.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

const api = 'https://fanar.test';

// Fanar's answer for a recitation: al-Fatihah with its ayat's moments, al-Baqarah (a big file), al-Ikhlas untimed.
String fanar(String id, {String tail = ''}) => jsonEncode({
  'count': 3,
  'results': [
    {
      'surah_number': 1,
      'audio_url': 'https://storage.test/$id/001$tail.mp3',
      'size_bytes': 2048,
      'sha256': 'a1$tail',
      'duration_ms': 47000,
      'ayahs_timings': [
        {'ayah_key': '1:1', 'start_ms': 100, 'end_ms': 900},
        {'ayah_key': '1:2', 'start_ms': 900, 'end_ms': 2000},
      ],
    },
    {'surah_number': 2, 'audio_url': 'https://storage.test/$id/002.mp3', 'size_bytes': 130 * 1048576, 'sha256': 'b2', 'duration_ms': 7000000, 'ayahs_timings': []},
    {'surah_number': 112, 'audio_url': 'https://storage.test/$id/112.mp3', 'size_bytes': 1024, 'sha256': 'c3', 'duration_ms': 12000, 'ayahs_timings': []},
  ],
});

void main() {
  late Directory dir;
  final opened = <(String, int)>[];
  var down = false, cut = false;

  // A file of Fanar's: its bytes are its surah's number; from a byte on when asked, and cut short when [cut].
  Future<({int status, Stream<List<int>> body})> open(String url, int from) async {
    opened.add((url, from));
    if (down) throw const SocketException('down');
    final n = int.parse(RegExp(r'/(\d+)[^/]*\.mp3$').firstMatch(url)![1]!), size = n == 1 ? 2048 : 1024;
    final all = List<int>.filled(cut ? size - 300 : size, n);
    return (status: from > 0 ? 206 : 200, body: Stream.fromIterable([all.sublist(from, from + (all.length - from) ~/ 2), all.sublist(from + (all.length - from) ~/ 2)]));
  }

  KeptRecitations keeper({String tail = ''}) => KeptRecitations(
    Directory('${dir.path}/recitations'),
    api: api,
    text: (url) async {
      if (down) throw const SocketException('down');
      return fanar(RegExp(r'/recitations/(\d+)/').firstMatch(url)![1]!, tail: tail);
    },
    open: open,
  );

  setUp(() {
    dir = Directory.systemTemp.createTempSync('kept');
    opened.clear();
    down = false;
    cut = false;
  });
  tearDown(() => dir.deleteSync(recursive: true));

  test('the counts and sizes are said as the web app says them', () {
    expect([surahsCount(1), surahsCount(2), surahsCount(7), surahsCount(11), surahsCount(114)], ['سورة واحدة', 'سورتان', '٧ سور', '١١ سورة', '١١٤ سورة']);
    expect([soundSize(300), soundSize(394240), soundSize(138412032), soundSize(1503238554)], ['١ ك.ب', '٣٨٥ ك.ب', '١٣٢ م.ب', '١٫٤ غ.ب']);
  });

  test('surahs are brought one after another, recorded with what Fanar said of them, and taken off again', () async {
    final k = keeper(), list = await k.tracks('11');
    expect([for (final t in list) t.surah], [1, 2, 112]);
    final told = <int>[];
    k.changed.addListener(() => told.add(k.changed.value));
    final job = await k.pull('11', 'بدر التركي', 'المركز', [list[0], list[2]], moments: (s) async => s == 112 ? {1: (0, 3000)} : null);
    expect((job.failed, job.stopped, job.full, job.n, job.got), (0, false, false, 2, 3072));
    expect(k.busy, isNull);
    expect(told, [1, 2]);
    expect(k.sound('11', 1).readAsBytesSync(), List<int>.filled(2048, 1));
    expect(k.sound('11', 112).lengthSync(), 1024);
    final r = (await k.all()).single;
    expect((r.id, r.name, r.source, r.bytes), ('11', 'بدر التركي', 'المركز', 3072));
    expect(r.surahs.keys, [1, 112]);
    // Fanar's moments where it has them; the app's own (marked so) where it has none
    expect(r.surahs[1]!.at, {1: (100, 900), 2: (900, 2000)});
    expect(r.surahs[1]!.own, isFalse);
    expect(r.surahs[112]!.at, {1: (0, 3000)});
    expect(r.surahs[112]!.own, isTrue);
    expect([for (final t in list) KeptRecitations.got(r, t)], [2, 0, 2]);
    expect((await k.kept('11', 1))!.$1.path, k.sound('11', 1).path);
    expect(await k.kept('11', 2), isNull);
    // a file Fanar replaced since: on the phone, and to be brought again
    expect(KeptRecitations.got(r, (await keeper(tail: 'x').tracks('11'))[0]), 1);
    await k.drop('11', [1]);
    expect(k.sound('11', 1).existsSync(), isFalse);
    expect((await k.all()).single.surahs.keys, [112]);
    await k.drop('11');
    expect(Directory('${dir.path}/recitations/11').existsSync(), isFalse);
    expect(await k.all(), isEmpty);
  });

  test('a file cut short on the way is not kept, and is carried on from where it stopped', () async {
    final k = keeper(), t = (await k.tracks('11'))[0];
    cut = true;
    var job = await k.pull('11', 'ب', 'م', [t]);
    expect(job.failed, 1);
    expect(k.sound('11', 1).existsSync(), isFalse);
    expect(await k.all(), isEmpty);
    expect(File('${k.sound('11', 1).path}.part').lengthSync(), 1748);
    cut = false;
    job = await k.pull('11', 'ب', 'م', [t]);
    expect(job.failed, 0);
    expect(opened.last, ('https://storage.test/11/001.mp3', 1748));
    expect(k.sound('11', 1).lengthSync(), 2048);
    expect(File('${k.sound('11', 1).path}.part').existsSync(), isFalse);
    // no connection: nothing is lost, and the reader is told how many failed
    down = true;
    job = await k.pull('11', 'ب', 'م', [(await k.tracks('11'))[2]]);
    expect((job.failed, job.count), (1, 1));
    expect((await k.all()).single.surahs.keys, [1]);
  });

  test('«إيقاف التنزيل» keeps what came whole', () async {
    final k = keeper(), list = await k.tracks('11');
    k.changed.addListener(k.stop); // (stopped as the first surah lands)
    final job = await k.pull('11', 'ب', 'م', [list[0], list[2]]);
    expect(job.stopped, isTrue);
    expect((await k.all()).single.surahs.keys, [1]);
    expect(k.sound('11', 112).existsSync(), isFalse);
  });

  group('what is played', () {
    late Store store;
    var site = true;
    final asked = <String>[];
    ContentSource content({String tail = ''}) => ContentSource((path) async {
      asked.add(path);
      if (!site) throw const SocketException('down');
      if (path.startsWith('$api/recitations/11/')) return fanar('11', tail: tail);
      if (path.startsWith('https://')) throw const SocketException('unknown');
      final own = File('../public/$path');
      return (own.existsSync() ? own : File('test/fixtures/site/$path')).readAsStringSync();
    });

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      store = await Store.open();
      site = true;
      asked.clear();
    });

    test('a kept surah is played from the phone, with Fanar\'s moments of now; one not kept, from Fanar', () async {
      final k = keeper();
      await k.pull('11', 'ب', 'م', [(await k.tracks('11'))[0]]);
      final r = Recitations(content(), store, api: api, kept: k);
      final t = await r.track('11', 1);
      expect((t.url, t.kept, t.at![2]), (Uri.file(k.sound('11', 1).path).toString(), true, (900, 2000)));
      final other = await r.track('11', 112);
      expect((other.url, other.kept), ('https://storage.test/11/112.mp3', false));
      // brought to the phone since: looked for again
      await k.pull('11', 'ب', 'م', [(await k.tracks('11'))[2]]);
      expect((await r.track('11', 112)).kept, isTrue);
      await k.drop('11', [112]);
      expect((await r.track('11', 112)).url, 'https://storage.test/11/112.mp3');
    });

    test('with no connection the kept file plays with the moments kept beside it', () async {
      final k = keeper();
      await k.pull('11', 'ب', 'م', [(await k.tracks('11'))[0]]);
      site = false;
      final r = Recitations(content(), store, api: api, kept: k), t = await r.track('11', 1);
      expect((t.url, t.kept, t.duration), (Uri.file(k.sound('11', 1).path).toString(), true, 47000));
      expect(t.at, {1: (100, 900), 2: (900, 2000)});
      await expectLater(r.track('11', 112), throwsA(anything));
    });

    test('a file Fanar replaced since is played from Fanar while there is a connection', () async {
      final k = keeper();
      await k.pull('11', 'ب', 'م', [(await k.tracks('11'))[0]]);
      final t = await Recitations(
        content(tail: 'x'),
        store,
        api: api,
        kept: k,
      ).track('11', 1);
      expect((t.url, t.kept), ('https://storage.test/11/001x.mp3', false));
    });
  });

  group('in the settings', () {
    setUpAll(loadFonts);
    ReaderScreenState reader(WidgetTester tester) => tester.state<ReaderScreenState>(find.byType(ReaderScreen));

    Future<void> until(WidgetTester tester, bool Function() done) async {
      for (var n = 0; n < 300 && !done(); n++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
        await tester.pump();
      }
      expect(done(), isTrue);
    }

    String said(WidgetTester tester, String key) =>
        tester.widgetList<ExactText>(find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(ExactText), matchRoot: true)).map((w) => w.pieces?.map((p) => p.$2).join() ?? w.text).join();
    bool has(String key) => find.byKey(ValueKey(key)).evaluate().isNotEmpty;

    Future<void> tap(WidgetTester tester, String key) async {
      await tester.ensureVisible(find.byKey(ValueKey(key)));
      await tester.pump();
      await tester.tap(find.byKey(ValueKey(key)));
      await tester.pump();
    }

    Future<void> openPart(WidgetTester tester, KeptRecitations k, {Future<void> Function(bool)? keepAwake}) async {
      await pumpApp(tester, page: 3, kept: k, more: {'iqra-offtip': '0'}, keepAwake: keepAwake);
      reader(tester).setSettings(true);
      await tester.pumpAndSettle();
      tester.widget<SettingsSheet>(find.byType(SettingsSheet)).onTab(SettingsTab.content);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const ValueKey('cxh-rec')));
      await tester.tap(find.byKey(const ValueKey('cxh-rec')));
      await until(tester, () => has('offr-rec'));
    }

    testWidgets('a reciter is chosen, a surah is brought and taken off, a big one is asked about first', (tester) async {
      final k = keeper(), awake = <bool>[];
      await openPart(tester, k, keepAwake: (on) async => awake.add(on));
      expect(said(tester, 'offr-warn'), contains('تنبيه: ملفات التلاوة كبيرة. كل ما تنزّله يأخذ مساحته من تخزين جهازك، وإن كنت على باقة بيانات الجوال لا على واي فاي فسيُحسب حجمه من باقتك.'));
      expect(find.textContaining('ما لا يُنزَّل بعد'), findsNothing);
      await tap(tester, 'offr-rec');
      await tester.pumpAndSettle();
      await tap(tester, 'rp-11');
      await until(tester, () => has('offr-sum'));
      expect(said(tester, 'offr-sum'), 'في هذه التلاوة ٣ سور، وحجمها كاملةً نحو ١٣٠ م.ب. لم يُنزَّل منها شيء على هذا الجهاز.');
      expect(said(tester, 'offr-all'), 'تنزيل المصحف كاملًا (١٣٠ م.ب)');
      // the whole of it: what it costs is said first, and «إلغاء» leaves everything as it was
      await tap(tester, 'offr-all');
      expect(said(tester, 'offr-ask-t'), startsWith('المصحف كاملًا بتلاوة بدر التركي: حجم التنزيل نحو ١٣٠ م.ب. يأخذ هذا المقدار من تخزين جهازك. وإن كنت على باقة بيانات الجوال فسيُحسب من باقتك'));
      await tap(tester, 'offr-no');
      expect(has('offr-ask'), isFalse);
      expect(opened, isEmpty);
      // surah by surah
      await tap(tester, 'offr-some');
      expect(said(tester, 'offr-some'), 'إخفاء السور');
      expect(said(tester, 'offr-info-112'), '١ ك.ب · غير منزَّلة');
      expect(said(tester, 'offr-info-2'), '١٣٠ م.ب · غير منزَّلة');
      await tap(tester, 'offr-act-2');
      expect(said(tester, 'offr-ask-t'), startsWith('سورة البقرة بتلاوة بدر التركي: حجم التنزيل نحو ١٣٠ م.ب.'));
      await tap(tester, 'offr-no');
      await tap(tester, 'offr-act-112');
      await until(tester, () => said(tester, 'offr-info-112') == '١ ك.ب · منزَّلة ✓');
      expect(said(tester, 'offr-status'), 'تم تنزيل السورة ✓');
      expect(said(tester, 'offr-act-112'), 'حذف');
      expect(k.sound('11', 112).lengthSync(), 1024);
      expect(said(tester, 'offr-sum'), 'في هذه التلاوة ٣ سور، وحجمها كاملةً نحو ١٣٠ م.ب. المنزَّل منها على هذا الجهاز: سورة واحدة (١ ك.ب).');
      expect(said(tester, 'offr-all'), 'تنزيل الباقي (١٣٠ م.ب)');
      expect(said(tester, 'offr-have-11'), contains('منزَّلة: سورة واحدة من ١١٤'));
      // (the screen was held while the file came, and let go after)
      expect(awake.contains(true), isTrue);
      // the whole recitation off the phone, after a yes
      await tap(tester, 'offr-del-11');
      await tester.pumpAndSettle();
      expect(find.text('حذف تلاوة «بدر التركي» المنزَّلة (سورة واحدة) من هذا الجهاز؟', findRichText: true), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('confirm-yes')));
      await until(tester, () => !has('offr-have-11'));
      expect(k.sound('11', 112).existsSync(), isFalse);
      expect(said(tester, 'offr-info-112'), '١ ك.ب · غير منزَّلة');
    });

    testWidgets('kept-section', (tester) async {
      final k = keeper();
      await openPart(tester, k);
      await tap(tester, 'offr-rec');
      await tester.pumpAndSettle();
      await tap(tester, 'rp-11');
      await until(tester, () => has('offr-sum'));
      await tap(tester, 'offr-some');
      await tap(tester, 'offr-act-112');
      await until(tester, () => said(tester, 'offr-info-112') == '١ ك.ب · منزَّلة ✓');
      await tap(tester, 'offr-act-2');
      await Scrollable.ensureVisible(tester.element(find.byKey(const ValueKey('offr'))), alignment: 0);
      debugDisableShadows = false;
      await tester.pumpAndSettle();
      await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/kept-section.png'));
      await Scrollable.ensureVisible(tester.element(find.byKey(const ValueKey('offr-ask'))), alignment: 0);
      await tester.pumpAndSettle();
      await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/kept-section-ask.png'));
      debugDisableShadows = true;
    });

    testWidgets('a download that fails says so, and Fanar\'s list not reached says so', (tester) async {
      final k = keeper();
      await openPart(tester, k);
      await tap(tester, 'offr-rec');
      await tester.pumpAndSettle();
      await tap(tester, 'rp-11');
      await until(tester, () => has('offr-sum'));
      await tap(tester, 'offr-some');
      down = true;
      await tap(tester, 'offr-act-112');
      await until(tester, () => said(tester, 'offr-status').startsWith('تعذّر'));
      expect(said(tester, 'offr-status'), 'تعذّر تنزيل ١ من ١. اضغط التنزيل مرة أخرى لإكمالها.');
      // another recitation, with Fanar not answering
      await tap(tester, 'offr-rec');
      await tester.pumpAndSettle();
      await tap(tester, 'rp-40');
      await until(tester, () => has('offr-sum'));
      expect(said(tester, 'offr-sum'), 'تعذّر جلب قائمة سور هذه التلاوة من فنار. تحقق من الاتصال.');
    });
  });
}
