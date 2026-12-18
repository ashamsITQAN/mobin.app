// «تكبير وتصغير النص»: the page's own words set again in bigger lines (the web app's reflow()), and its size in the
// settings. Held to the web app's own picture.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/app.dart';
import 'package:mobin/data/place.dart';
import 'package:mobin/mushaf/page_flow.dart';
import 'package:mobin/mushaf/page_hits.dart';
import 'package:mobin/mushaf/reader_screen.dart';

import 'support.dart';

void main() {
  setUpAll(loadFonts);
  ReaderScreenState reader(WidgetTester tester) => tester.state<ReaderScreenState>(find.byType(ReaderScreen));
  const quiet = {'iqra-wmark': '', 'iqra-apptour': '9', 'iqra-tstour': '9', 'iqra-view': 'flow', 'iqra-zoom': '1.4'};

  testWidgets('flow-top', (tester) async {
    debugDisableShadows = false;
    await pumpApp(tester, page: 3, more: quiet);
    await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/flow-top.png'));
    debugDisableShadows = true;
  });

  testWidgets('every word of the page is set again, in rows no wider than the page, and a touch still finds it', (tester) async {
    await pumpApp(tester, page: 3, more: quiet);
    final page = (await tester.runAsync(() => fixturePages().page(3)))!, layout = flowLayout(page, 1.4);
    final words = page.root.byClass('word').length;
    expect(layout.rows!.fold(0, (t, r) => t + r.length), words);
    for (final r in layout.rows!) {
      for (final w in r) {
        final b = layout.placed(w);
        expect(b.left, greaterThanOrEqualTo(-0.01));
        expect(b.right, lessThanOrEqualTo(layout.viewBox.width + 0.01));
      }
    }
    expect(PageHits.of(page, layout).words, hasLength(words));
    // a long press on a word opens its ayah
    final at = reader(tester).whereIs('2:7:1')!;
    await tester.longPressAt(at);
    await tester.pumpAndSettle();
    expect(reader(tester).place?.ayah, '2:7');
    expect(reader(tester).level, Level.ayah);
  });

  testWidgets('«حجم النص»: «+» makes the writing bigger and the page taller', (tester) async {
    await pumpApp(tester, page: 3, more: quiet);
    final before = tester.getSize(find.byKey(const ValueKey('page-art'))).height;
    reader(tester).setSettings(true);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('zoom-in')));
    await tester.pumpAndSettle();
    expect(reader(tester).widget.store.get('zoom', ''), '1.6');
    reader(tester).close();
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byKey(const ValueKey('page-art'))).height, greaterThan(before * 1.1));
  });
}
