// «آية وتفسير»: each ayah of the page as printed, with the short services chosen under it (the web app's fillTafsir()),
// and their choice in the settings. Held to the web app's own picture.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/app.dart';
import 'package:mobin/data/place.dart';
import 'package:mobin/mushaf/reader_screen.dart';

import 'support.dart';

void main() {
  setUpAll(loadFonts);
  ReaderScreenState reader(WidgetTester tester) => tester.state<ReaderScreenState>(find.byType(ReaderScreen));
  const quiet = {'iqra-wmark': '', 'iqra-apptour': '9', 'iqra-tstour': '9', 'iqra-view': 'tafsir'};
  Finder key(String k) => find.byKey(ValueKey(k));

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pumpAndSettle();
    }
  }

  testWidgets('tafsir-top', (tester) async {
    debugDisableShadows = false;
    await pumpApp(tester, page: 3, more: quiet);
    await settle(tester);
    await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/tafsir-top.png'));
    debugDisableShadows = true;
  });

  testWidgets('set-tafsir', (tester) async {
    await pumpApp(tester, page: 3, more: quiet);
    reader(tester).setSettings(true);
    await tester.pumpAndSettle();
    await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/set-tafsir.png'));
  });

  testWidgets('every ayah of the page, with the three services the app starts with; a touch on the ayah opens it', (tester) async {
    await pumpApp(tester, page: 3, more: quiet);
    await settle(tester);
    for (final a in [6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16]) {
      expect(key('tv-2:$a'), findsOneWidget, reason: '2:$a');
    }
    expect(key('tv-card-al-mokhtasar-2:6'), findsOneWidget);
    expect(key('tv-card-tafseer-muyassar-2:6'), findsOneWidget);
    expect(key('tv-card-ghareeb-2:6'), findsOneWidget);
    expect(key('tv-card-tafsir-alsaadi-2:6'), findsNothing);
    await tester.tapAt(tester.getTopLeft(key('tv-2:6')) + const Offset(4, 4));
    await tester.pumpAndSettle();
    expect(reader(tester).place?.ayah, '2:6');
    expect(reader(tester).level, Level.ayah);
  });

  testWidgets('«ما يظهر تحت كل آية»: a service ticked stands under each ayah; one of the words lists them', (tester) async {
    await pumpApp(tester, page: 3, more: quiet);
    reader(tester).setSettings(true);
    await tester.pumpAndSettle();
    expect(key('group-tv'), findsOneWidget);
    await tester.ensureVisible(key('tv-tafseer-muyassar'));
    await tester.pumpAndSettle();
    await tester.tap(key('tv-tafseer-muyassar'));
    await tester.ensureVisible(key('tv-word-meanings'));
    await tester.pumpAndSettle();
    await tester.tap(key('tv-word-meanings'));
    await tester.pumpAndSettle();
    expect(reader(tester).widget.store.get('tvset', ''), '["al-mokhtasar","ghareeb","word-meanings"]');
    reader(tester).close();
    await settle(tester);
    expect(key('tv-card-tafseer-muyassar-2:6'), findsNothing);
    expect(key('tv-card-word-meanings-2:6'), findsOneWidget);
    expect(key('tv-word-2:6:1'), findsOneWidget);
  });
}
