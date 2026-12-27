// The index window, drawn and kept as pictures. docs/native/screens holds the web app's own screens of the same size
// (04-index-surahs.jpg, 05-index-juz.jpg, 06-index-hizb.jpg) to compare them with.
import 'dart:ui';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/app.dart';
import 'package:mobin/index/index_sheet.dart';
import 'package:mobin/mushaf/reader_screen.dart';

import 'support.dart';

void main() {
  setUpAll(loadFonts);

  for (final (name, page, tab, brightness) in [
    ('index-surah', 1, IndexTab.surah, Brightness.light),
    ('index-surah-176', 176, IndexTab.surah, Brightness.light),
    ('index-juz', 1, IndexTab.juz, Brightness.light),
    ('index-hizb', 1, IndexTab.hizb, Brightness.light),
    ('index-hizb-176-dark', 176, IndexTab.hizb, Brightness.dark),
  ]) {
    testWidgets(name, (tester) async {
      debugDisableShadows = false;
      await pumpApp(tester, page: page, brightness: brightness);
      final reader = tester.state<ReaderScreenState>(find.byType(ReaderScreen));
      reader.setIndex(true);
      await tester.pumpAndSettle();
      if (tab != IndexTab.surah) {
        await tester.tap(find.bySemanticsLabel(tab == IndexTab.juz ? 'الأجزاء' : 'الأحزاب'));
        await tester.pumpAndSettle();
      }
      await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/$name.png'));
      debugDisableShadows = true;
    });
  }

  // «صفحة | آية» on «آية»: the surah of the page and the ayah's box under the title (the web app's #idx-ayah)
  testWidgets('index-ayah-042', (tester) async {
    debugDisableShadows = false;
    await pumpApp(tester, page: 42, more: {'iqra-idxgo': 'ayah'});
    tester.state<ReaderScreenState>(find.byType(ReaderScreen)).setIndex(true);
    await tester.pumpAndSettle();
    await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/index-ayah-042.png'));
    debugDisableShadows = true;
  });
}
