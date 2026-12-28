// The books of the ghareeb (Ahmad, 28 Dec 2026): one tab, «الغريب», with every book that has something for the ayah
// open under its name, the reader's own first; what is shared takes them all, and a report says which it is about.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobin/data/content.dart';
import 'package:mobin/data/store.dart';
import 'package:mobin/mushaf/reader_screen.dart';
import 'package:mobin/sheet/place_sheet.dart';
import 'package:mobin/ui/exact_text.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

const muyassar = 'الميسر في غريب القرآن', mukhtasar = 'غريب القرآن من المختصر';

void main() {
  setUpAll(loadFonts);

  Finder key(String k) => find.byKey(ValueKey(k));
  ReaderScreenState reader(WidgetTester tester) => tester.state(find.byType(ReaderScreen));
  PlaceSheetState sheet(WidgetTester tester) => tester.state(find.byType(PlaceSheet));
  List<String> books(WidgetTester tester) => [
    for (final e in find.byWidgetPredicate((w) => w.key is ValueKey && '${(w.key as ValueKey).value}'.startsWith('book-')).evaluate()) (e.widget as ExactText).text,
  ];

  Future<void> open(WidgetTester tester, String ayah, {Map<String, Object> more = const {}, ContentSource? content, http.Client? web}) async {
    await pumpApp(tester, page: 3, more: more, content: content, web: web);
    reader(tester).open(Place(page: 3, surah: 2, ayah: ayah), Level.ayah);
    await tester.pumpAndSettle();
    await tester.tap(key('tab-lugha'));
    await tester.pumpAndSettle();
  }

  testWidgets('both books in one tab, one after the other under their names, the first one the reader\'s own', (tester) async {
    await open(tester, '2:7');
    expect(find.descendant(of: key('sheet-subs'), matching: find.text('الغريب')), findsOneWidget);
    expect(books(tester), [muyassar, mukhtasar]);
    expect(tester.getRect(key('book-ghareeb')).bottom, lessThan(tester.getRect(key('book-ghareeb-mukhtasar')).top));
  });

  testWidgets('the other book chosen comes first, and the page wears its words', (tester) async {
    await open(tester, '2:7', more: const {'iqra-gharibbook': 'ghareeb-mukhtasar'});
    expect(books(tester), [mukhtasar, muyassar]);
    expect(reader(tester).marks.words.where((w) => w.startsWith('2:7:')).toSet(), {'2:7:1', '2:7:9'});
  });

  testWidgets('a book with nothing for the ayah is left out, and the one left keeps its name', (tester) async {
    await open(tester, '2:7', content: fixtureContent(empty: {'content/muyassar-of-ghareeb-al-quran/003.json'}));
    expect(books(tester), [mukhtasar]);
    expect(sheet(tester).shown?.id, 'ghareeb-mukhtasar');
    expect(sheet(tester).docShown()!.source, 'غريب القرآن من المختصر في التفسير');
  });

  testWidgets('sharing takes every book shown, each under its name, with both sources', (tester) async {
    await open(tester, '2:7');
    final d = sheet(tester).docShown()!;
    expect(d.source, 'غريب القرآن');
    final lines = d.body.split('\n');
    expect(lines.first, muyassar);
    expect(lines.where((l) => l == mukhtasar), hasLength(1));
    expect(d.body, contains('طَبَعَ'));
    expect('المصدر:'.allMatches(d.foot), hasLength(1));
    expect(d.foot, contains('؛ و'));
    expect(d.foot, contains('دار المختصر'));
  });

  testWidgets('a report on the ghareeb names the book it is about', (tester) async {
    final sent = <Map<String, dynamic>>[];
    await open(
      tester,
      '2:7',
      web: MockClient((r) async {
        sent.add(jsonDecode(r.body) as Map<String, dynamic>);
        return http.Response('{"created": true}', 200);
      }),
    );
    await tester.tap(key('sheet-report'));
    await tester.pumpAndSettle();
    await tester.tap(key('rp-proj'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('غريب القرآن من المختصر في التفسير').last);
    await tester.pumpAndSettle();
    await tester.enterText(key('rp-text'), 'خطأ في معنى الكلمة');
    await tester.tap(key('rp-submit'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(sent.single['asset_id'], 200);
    expect(sent.single['description'], contains('المشروع: غريب القرآن من المختصر في التفسير (الأصل 200)'));
  });

  test('the books are hidden together: one the app gained since follows the first', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    for (final (kept, want) in [
      ('["ghareeb"]', {'ghareeb', 'ghareeb-mukhtasar'}),
      ('["ghareeb-mukhtasar","qiraat-word"]', {'qiraat-word'}),
    ]) {
      SharedPreferences.setMockInitialValues({'iqra-hidden': kept});
      final store = await Store.open();
      fixtureProjects().alignBooks(store);
      expect({...(jsonDecode(store.get('hidden', '[]')) as List)}, want);
    }
  });
}
