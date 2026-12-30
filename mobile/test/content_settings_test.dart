// The settings' «المحتوى»: the subjects one above the other, their switches and downloads (the web app's paintContent()
// and paintOffline(); Ahmad, 30 Dec 2026).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/rendering.dart' show debugDisableShadows;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Text, ValueKey;
import 'package:mobin/app.dart';
import 'package:mobin/data/offline.dart';
import 'package:mobin/mushaf/reader_screen.dart';
import 'package:mobin/settings/settings_sheet.dart';
import 'package:mobin/ui/exact_text.dart';

import 'support.dart';

void main() {
  setUpAll(loadFonts);
  ReaderScreenState reader(WidgetTester tester) => tester.state<ReaderScreenState>(find.byType(ReaderScreen));
  final list = File('test/fixtures/site/data/offline.json').readAsStringSync();

  Future<void> open(WidgetTester tester, {Map<String, String> more = const {}, Offline? offline}) async {
    await pumpApp(tester, page: 3, more: more, offline: offline);
    reader(tester).setSettings(true);
    await tester.pumpAndSettle();
    tester.widget<SettingsSheet>(find.byType(SettingsSheet)).onTab(SettingsTab.content);
    await tester.pumpAndSettle();
  }

  Future<void> shot(WidgetTester tester, String name) async {
    debugDisableShadows = false;
    await tester.pumpAndSettle();
    await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/$name.png'));
    debugDisableShadows = true;
  }

  Future<void> until(WidgetTester tester, bool Function() done) async {
    for (var n = 0; n < 1500 && !done(); n++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump();
    }
    expect(done(), isTrue);
  }

  String said(WidgetTester tester, String key) =>
      tester.widgetList<ExactText>(find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(ExactText), matchRoot: true)).map((w) => w.text).join();

  Future<void> press(WidgetTester tester, String key) async {
    await tester.ensureVisible(find.byKey(ValueKey(key)));
    await tester.pump();
    await tester.tap(find.byKey(ValueKey(key)));
    await tester.pumpAndSettle();
  }

  List<Object?> hidden(WidgetTester tester) => jsonDecode(reader(tester).widget.store.get('hidden', '[]')) as List;
  bool has(String key) => find.byKey(ValueKey(key)).evaluate().isNotEmpty;

  for (final (name, k) in const [('content-cards', ''), ('content-tafsir', 'tafsir'), ('content-lugha', 'lugha'), ('content-surah', 'surah'), ('content-mushaf', 'mushaf')]) {
    testWidgets(name, (tester) async {
      final dir = Directory.systemTemp.createTempSync('off');
      addTearDown(() => dir.deleteSync(recursive: true));
      await open(tester, offline: Offline(Directory('${dir.path}/site'), (p) async => list, apart: false));
      await until(tester, () => has('off-get-surah-word-qeraat') || said(tester, 'off-status').isNotEmpty);
      if (k.isNotEmpty) await press(tester, 'cxh-$k');
      await shot(tester, name);
    });
  }

  testWidgets('a book\'s switch hides it from its window; a subject\'s hides all of it, and brings it back as it was', (tester) async {
    await open(tester);
    await press(tester, 'cxh-tafsir');
    await press(tester, 'show-al-mokhtasar');
    expect(hidden(tester), ['al-mokhtasar']);
    await press(tester, 'sec-tafsir');
    expect(hidden(tester).length, greaterThan(3));
    expect(find.text('موقوف: لا يظهر في النافذة'), findsOneWidget);
    await press(tester, 'sec-tafsir');
    expect(hidden(tester), ['al-mokhtasar']);
    // one subject is open at a time; one with nothing to open is turned by a press on it
    await press(tester, 'cxh-surah');
    expect(has('show-al-mokhtasar'), isFalse);
    await press(tester, 'show-surah-intro-fadail');
    expect(hidden(tester), ['al-mokhtasar', 'surah-intro-fadail']);
    await press(tester, 'cxh-mut');
    expect(hidden(tester), contains('mutashabihat'));
  });

  testWidgets('a download keeps a book\'s files where the app reads them, «حذف من الجهاز» takes them away', (tester) async {
    final dir = Directory.systemTemp.createTempSync('off'), asked = <String>[];
    addTearDown(() => dir.deleteSync(recursive: true));
    final kept = Directory('${dir.path}/site');
    var fail = false;
    final offline = Offline(kept, (p) async {
      asked.add(p);
      if (p.startsWith('data/offline.json')) return list;
      if (fail) throw const HttpException('down');
      return '{"p":"${p.split('?').first}"}';
    }, apart: false);
    const get = 'off-get-tafseer-muyassar', del = 'off-del-tafseer-muyassar';
    String words() => tester.widget<Text>(find.descendant(of: find.byKey(const ValueKey(get)), matching: find.byType(Text))).data!;
    await open(tester, offline: offline);
    await press(tester, 'cxh-tafsir');
    await until(tester, () => has(get));
    expect(words(), endsWith('.ب'));
    await press(tester, get);
    await until(tester, () => words() == 'على جهازك ✓');
    expect(File('${kept.path}/content/tafseer-muyassar/001.json').readAsStringSync(), '{"p":"content/tafseer-muyassar/001.json"}');
    expect(asked.where((p) => p.startsWith('content/tafseer-muyassar/001.json?h=')), hasLength(1));
    // pressed: what it takes, and what takes it away
    expect(has(del), isFalse);
    await press(tester, get);
    await press(tester, del);
    await until(tester, () => words().endsWith('.ب'));
    expect(has(del), isFalse);
    expect(File('${kept.path}/content/tafseer-muyassar/001.json').existsSync(), isFalse);
    // a file that could not be fetched: the reader is told to press again
    fail = true;
    await press(tester, get);
    await until(tester, () => said(tester, 'off-status') == 'تعذّر تنزيل بعض الملفات. اضغط «أكمل» لإكمالها.');
    // all that is on and not kept, in one press
    fail = false;
    await press(tester, 'cx-all-tafsir');
    await until(tester, () => !has('cx-all-tafsir'));
    expect(words(), 'على جهازك ✓');
  });

  testWidgets('with no connection it says so', (tester) async {
    final dir = Directory.systemTemp.createTempSync('off');
    addTearDown(() => dir.deleteSync(recursive: true));
    await open(tester, offline: Offline(Directory('${dir.path}/site'), (p) async => throw const SocketException('none'), apart: false));
    await until(tester, () => said(tester, 'off-status').isNotEmpty);
    expect(said(tester, 'off-status'), 'لا يوجد اتصال الآن. ما نزّلته سابقًا يعمل، وأزرار التنزيل تظهر عند عودة الاتصال.');
  });
}
