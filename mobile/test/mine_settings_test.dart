// The settings' «بياناتي»: the name, the parts that wait (Drive, Quran.com, the backup file), and the list of the reader's
// marks and notes with «فتح», «نسخ» and the red «حذف» (Ahmad, 18 Dec 2026). Held to the web app's own pictures of the
// same marks and notes (mobin.app, 18 Dec 2026).
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/rendering.dart' show debugDisableShadows;
import 'package:material_ui/material_ui.dart' show Scrollable, ScrollableState, ScrollPosition, SizedBox, ValueKey;
import 'package:mobin/app.dart';
import 'package:mobin/mushaf/reader_screen.dart';
import 'package:mobin/settings/settings_sheet.dart';

import 'support.dart';

void main() {
  setUpAll(loadFonts);
  ReaderScreenState reader(WidgetTester tester) => tester.state<ReaderScreenState>(find.byType(ReaderScreen));
  const t = 1766000000000; // 17 Dec 2025
  final kept = {
    'iqra-wmark': '',
    'iqra-author': 'أحمد',
    'iqra-marks': jsonEncode({
      'hifz': {'key': '2:7', 'page': 3, 't': t},
      'read': {'key': '2:12', 'page': 3, 't': t},
      'page': {'key': '2:6', 'page': 3, 't': t},
    }),
    'iqra-notes': jsonEncode({
      'ayah:2:7': {
        't': 'الختم على القلوب عقوبة لمن أصرّ على الكفر.',
        'u': t,
        'c': t,
        'tags': ['تدبر'],
        'page': 3,
      },
      'page:3': {'t': 'صفحة المنافقين', 'u': t + 86400000, 'c': t, 'page': 3, 'title': 'أوصاف'},
    }),
  };

  Future<void> open(WidgetTester tester, {Map<String, String>? more}) async {
    await pumpApp(tester, page: 3, more: more ?? kept);
    reader(tester).setSettings(true);
    await tester.pumpAndSettle();
    // (as a press on its tab: the row of tabs then brings it into view, as the web app does)
    tester.widget<SettingsSheet>(find.byType(SettingsSheet)).onTab(SettingsTab.mine);
    await tester.pumpAndSettle();
  }

  ScrollPosition body(WidgetTester tester) =>
      tester.state<ScrollableState>(find.ancestor(of: find.byKey(const ValueKey('group-list')), matching: find.byType(Scrollable)).first).position;

  Future<void> shot(WidgetTester tester, String name) async {
    debugDisableShadows = false;
    await tester.pumpAndSettle();
    await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/$name.png'));
    debugDisableShadows = true;
  }

  testWidgets('mine-top-003', (tester) async {
    debugDisableShadows = false;
    await open(tester);
    await shot(tester, 'mine-top-003');
  });

  testWidgets('mine-end-003', (tester) async {
    debugDisableShadows = false;
    await open(tester);
    body(tester).jumpTo(body(tester).maxScrollExtent);
    await shot(tester, 'mine-end-003');
  });

  testWidgets('a note\'s «حذف» asks first, then takes it away', (tester) async {
    await open(tester);
    final del = find.byKey(const ValueKey('del-page:3'));
    await tester.ensureVisible(del);
    await tester.pumpAndSettle();
    await tester.tap(del);
    await tester.pumpAndSettle();
    expect(find.text('حذف تعليقك على الصفحة ٣؟'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('confirm-no')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('mine-page:3')), findsOneWidget);
    await tester.tap(del);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('confirm-yes')));
    await tester.pump();
    expect(find.text('حُذف التعليق.'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 3));
    expect(find.byKey(const ValueKey('mine-page:3')), findsNothing);
    expect(find.byKey(const ValueKey('del-page:3')), findsNothing);
    expect(reader(tester).mine.notes.keys, ['ayah:2:7']);
    expect(find.text('٣ علامة · ١ تعليقًا'), findsOneWidget);
  });

  testWidgets('a mark\'s «حذف» asks first, then takes it away', (tester) async {
    await open(tester);
    final del = find.byKey(const ValueKey('del-hifz'));
    await tester.ensureVisible(del);
    await tester.pumpAndSettle();
    await tester.tap(del);
    await tester.pumpAndSettle();
    expect(find.text('حذف علامة الحفظ؟'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('confirm-yes')));
    await tester.pump();
    expect(find.text('حُذفت علامة الحفظ.'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 3));
    expect(find.byKey(const ValueKey('mine-hifz')), findsNothing);
    expect(reader(tester).mine.marks.keys, unorderedEquals(['read', 'page']));
  });

  testWidgets('«فتح» on a mark goes to its ayah; the name is kept on leaving its field', (tester) async {
    await open(tester);
    await tester.enterText(find.byKey(const ValueKey('set-author')), 'أحمد شمس');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(find.text('حُفظ اسمك: أحمد شمس'), findsOneWidget);
    expect(reader(tester).mine.author, 'أحمد شمس');
    await tester.pumpAndSettle(const Duration(seconds: 3));
    final go = find.descendant(of: find.byKey(const ValueKey('mine-read')), matching: find.bySemanticsLabel('فتح'));
    await tester.ensureVisible(go);
    await tester.pumpAndSettle();
    await tester.tap(go);
    await tester.pumpAndSettle();
    expect(find.byType(SettingsSheet), findsNothing);
    expect(reader(tester).lit.ayahs, {'2:12'});
  });

  testWidgets('«نسخ الكل» copies every mark and note; with none the list says so', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String;
      return null;
    });
    await open(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('mine-copy')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('mine-copy')));
    await tester.pumpAndSettle(const Duration(seconds: 3));
    expect(copied, startsWith('علاماتي وتعليقاتي · تطبيق مبين للقرآن الكريم\nصُدّرت '));
    expect(copied, contains('علامة الحفظ: سورة البقرة · الآية 7 · الصفحة 3'));
    expect(copied, contains('[الصفحة 3]\n\nأوصاف\n\nصفحة المنافقين\n\n— أحمد · كُتب '));
    expect('────────'.allMatches(copied!).length, 2);
    await tester.pumpWidget(const SizedBox());
    await open(tester, more: {'iqra-wmark': ''});
    expect(find.text('لا علامات ولا تعليقات بعد.'), findsOneWidget);
    expect(find.text('٠ علامة · ٠ تعليقًا'), findsOneWidget);
  });
}
