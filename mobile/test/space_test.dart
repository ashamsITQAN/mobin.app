// «مساحتي»: its overview, the reader's marks and notes, opened from the bar; held to the web app's own pictures of the
// same marks and notes on the same day (mobin.app, 18 Dec 2026).
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/app.dart';
import 'package:mobin/mushaf/reader_screen.dart';
import 'package:mobin/space/space_window.dart';

import 'support.dart';

void main() {
  setUpAll(loadFonts);
  ReaderScreenState reader(WidgetTester tester) => tester.state<ReaderScreenState>(find.byType(ReaderScreen));
  const t = 1766000000000; // 17 Dec 2025
  final kept = {
    'iqra-wmark': '',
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
  final today = DateTime(2026, 12, 18, 21).millisecondsSinceEpoch;

  Future<void> open(WidgetTester tester, [SpaceTab? tab]) async {
    await pumpApp(tester, page: 3, more: kept, clock: () => today);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    reader(tester).openSpace(tab);
    await tester.pumpAndSettle();
  }

  for (final (name, tab) in const [('space-home', SpaceTab.home), ('space-marks', SpaceTab.marks), ('space-notes', SpaceTab.notes)]) {
    testWidgets(name, (tester) async {
      debugDisableShadows = false;
      await open(tester, tab);
      await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/$name.png'));
      debugDisableShadows = true;
    });
  }

  testWidgets('the bar\'s «مساحتي» opens it on the overview, whatever tab it was left on; a mark\'s row goes to its ayah', (tester) async {
    await open(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('space-tab-marks')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('space-tab-marks')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('space-close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('space')), findsNothing);
    await tester.tap(find.bySemanticsLabel('مساحتي: خططي وأهدافي ونشاطي وعلاماتي وتعليقاتي'));
    await tester.pumpAndSettle();
    // (the marks have their own button in the bar: Ahmad, 24 Dec 2026)
    expect(find.byKey(const ValueKey('space-body-home')), findsOneWidget);
    expect(find.byKey(const ValueKey('mark-hifz')), findsNothing);
    await tester.ensureVisible(find.byKey(const ValueKey('space-tab-marks')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('space-tab-marks')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('mark-hifz')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('mark-read')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('space')), findsNothing);
    expect(reader(tester).lit.ayahs, {'2:12'});
  });

  testWidgets('a mark is deleted from «علاماتي»: asked first; the others stay', (tester) async {
    await open(tester, SpaceTab.marks);
    for (final yes in const [false, true]) {
      await tester.tap(find.byKey(const ValueKey('del-mark-read')));
      await tester.pumpAndSettle();
      expect(find.text('حذف علامة القراءة؟'), findsOneWidget);
      await tester.tap(find.byKey(ValueKey(yes ? 'confirm-yes' : 'confirm-no')));
      await tester.pumpAndSettle(const Duration(seconds: 3));
      expect(find.byKey(const ValueKey('mark-read')), yes ? findsNothing : findsOneWidget);
      expect(find.byKey(const ValueKey('space')), findsOneWidget);
    }
    await tester.tap(find.byKey(const ValueKey('del-mark-page')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('confirm-yes')));
    await tester.pumpAndSettle(const Duration(seconds: 3));
    expect(reader(tester).mine.marks.keys, ['hifz']);
  });

  testWidgets('a note\'s row opens its place on the tab of the reader\'s notes; the tags sort the list', (tester) async {
    await open(tester, SpaceTab.notes);
    expect(find.byKey(const ValueKey('note-page:3')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('tag-تدبر')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('note-page:3')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('note-ayah:2:7')));
    await tester.pumpAndSettle();
    expect(reader(tester).place?.ayah, '2:7');
    expect(find.text('الختم على القلوب عقوبة لمن أصرّ على الكفر.'), findsWidgets);
  });
  testWidgets('a tag chosen in «تعليقاتي» is given a colour: its chip and its notes take it', (tester) async {
    debugDisableShadows = false;
    await pumpApp(
      tester,
      page: 3,
      clock: () => today,
      more: {
        'iqra-wmark': '',
        'iqra-notes': jsonEncode({
          'ayah:2:7': {
            't': 'الختم على القلوب',
            'u': t,
            'c': t,
            'page': 3,
            'tags': ['تدبر', 'عقيدة'],
          },
          'page:3': {
            't': 'صفحة المنافقين',
            'u': t + 86400000,
            'c': t,
            'page': 3,
            'tags': ['تدبر'],
          },
        }),
        'iqra-activity': jsonEncode({
          'tagc': {'عقيدة': '#3b8fe0'},
          'tgt': t,
        }),
      },
    );
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    reader(tester).openSpace(SpaceTab.notes);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tag-تدبر')));
    await tester.pumpAndSettle();
    // (held to the web app's own pictures: /tmp/shots/tg.js on main bb5cf5f)
    await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/tags-2.png'));
    await tester.tap(find.byKey(const ValueKey('tagc-pick')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('choice-#3fae5a')));
    await tester.pumpAndSettle();
    expect(reader(tester).mine.tagColours, {'عقيدة': '#3b8fe0', 'تدبر': '#3fae5a'});
    expect(reader(tester).mine.activity['tgt'], greaterThan(t));
    await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/tags-3.png'));
    debugDisableShadows = true;
  });
}
