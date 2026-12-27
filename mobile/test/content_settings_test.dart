// The settings' «المحتوى»: the kinds in a frame that wraps, a switch for each service of the kind shown, the hint that
// what the app shows can be kept, and «دون اتصال» (the web app's #set-content and paintOffline()). Held to the web app's
// own pictures of the same section (mobin.app, 19 Dec 2026, 390 x 844).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/rendering.dart' show debugDisableShadows;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show ValueKey;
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
    for (var n = 0; n < 200 && !done(); n++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump();
    }
    expect(done(), isTrue);
  }

  String said(WidgetTester tester, String key) =>
      tester.widgetList<ExactText>(find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(ExactText), matchRoot: true)).map((w) => w.text).join();

  testWidgets('content-mokhtasar', (tester) async {
    await open(tester);
    await shot(tester, 'content-mokhtasar');
  });

  testWidgets('content-ayah', (tester) async {
    await open(tester);
    await tester.tap(find.descendant(of: find.byKey(const ValueKey('set-sub')), matching: find.text('الآية')));
    await shot(tester, 'content-ayah');
  });

  testWidgets('content-offline', (tester) async {
    final dir = Directory.systemTemp.createTempSync('off');
    addTearDown(() => dir.deleteSync(recursive: true));
    await open(tester, offline: Offline(Directory('${dir.path}/site'), (p) async => list, apart: false));
    await tester.tap(find.byKey(const ValueKey('off-tip-go')));
    await until(tester, () => find.byKey(const ValueKey('off-mushaf')).evaluate().isNotEmpty);
    await shot(tester, 'content-offline');
  });

  testWidgets('a switch hides a service from its window, for every language of it; the hint is put away for good', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('show-g-mokhtasar')));
    await tester.pumpAndSettle();
    expect(jsonDecode(reader(tester).widget.store.get('hidden', '[]')), ['al-mokhtasar']);
    await tester.tap(find.byKey(const ValueKey('show-g-mokhtasar')));
    await tester.pumpAndSettle();
    expect(jsonDecode(reader(tester).widget.store.get('hidden', '[]')), isEmpty);
    // the services of a kind of place, and one the app has nothing of yet
    await tester.tap(find.descendant(of: find.byKey(const ValueKey('set-sub')), matching: find.text('الآية')));
    await tester.pumpAndSettle();
    expect(find.text('ألوان التجويد في صفحة المصحف (لم يُربط بعد)', findRichText: true), findsOneWidget);
    expect(said(tester, 'set-hint'), 'اختر ما يظهر في النافذة عند لمس رأس آية.');
    await tester.tap(find.byKey(const ValueKey('off-tip-x')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('off-tip')), findsNothing);
    expect(reader(tester).widget.store.get('offtip', '1'), '0');
  });

  testWidgets('«دون اتصال»: «تنزيل» keeps a service\'s files where the app reads them, «حذف من الجهاز» takes them away', (tester) async {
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
    await open(tester, offline: offline, more: {'iqra-offtip': '0'});
    await tester.tap(find.descendant(of: find.byKey(const ValueKey('set-sub')), matching: find.text('دون اتصال')));
    await until(tester, () => find.byKey(const ValueKey('off-tafseer-muyassar')).evaluate().isNotEmpty);
    expect(said(tester, 'off-info-tafseer-muyassar'), 'غير منزَّل');
    expect(find.byKey(const ValueKey('off-del-tafseer-muyassar')), findsNothing);
    await tester.ensureVisible(find.byKey(const ValueKey('off-get-tafseer-muyassar')));
    await tester.tap(find.byKey(const ValueKey('off-get-tafseer-muyassar')));
    await until(tester, () => said(tester, 'off-info-tafseer-muyassar') == 'منزَّل ومحدَّث ✓');
    expect(File('${kept.path}/content/tafseer-muyassar/001.json').readAsStringSync(), '{"p":"content/tafseer-muyassar/001.json"}');
    expect(asked.where((p) => p.startsWith('content/tafseer-muyassar/001.json?h=')), hasLength(1));
    expect(said(tester, 'off-get-tafseer-muyassar'), 'تحقق من التحديث');
    // nothing changed at the source: nothing is fetched again
    final before = asked.length;
    await tester.tap(find.byKey(const ValueKey('off-get-tafseer-muyassar')));
    await until(tester, () => asked.length > before);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    expect(asked.skip(before).where((p) => !p.startsWith('data/')), isEmpty);
    // taken away
    await tester.tap(find.byKey(const ValueKey('off-del-tafseer-muyassar')));
    await until(tester, () => said(tester, 'off-info-tafseer-muyassar') == 'غير منزَّل');
    expect(File('${kept.path}/content/tafseer-muyassar/001.json').existsSync(), isFalse);
    // a file that could not be fetched: the reader is told to press again
    fail = true;
    await tester.tap(find.byKey(const ValueKey('off-get-tafseer-muyassar')));
    await until(tester, () => said(tester, 'off-status') == 'تعذّر تنزيل بعض الملفات. اضغط «تنزيل» مرة أخرى لإكمالها.');
  });

  testWidgets('«دون اتصال» with no connection says so', (tester) async {
    final dir = Directory.systemTemp.createTempSync('off');
    addTearDown(() => dir.deleteSync(recursive: true));
    await open(tester, offline: Offline(Directory('${dir.path}/site'), (p) async => throw const SocketException('none'), apart: false), more: {'iqra-offtip': '0'});
    await tester.tap(find.descendant(of: find.byKey(const ValueKey('set-sub')), matching: find.text('دون اتصال')));
    await until(tester, () => said(tester, 'off-status').isNotEmpty);
    expect(said(tester, 'off-status'), 'لا يوجد اتصال الآن. ما نزّلته سابقًا يعمل، والقائمة تظهر عند عودة الاتصال.');
  });
}
