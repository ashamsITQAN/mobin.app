// A newer app in the store: the site's file read, the window once for each version, and the card in «جديد التطبيق».
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/app.dart';
import 'package:mobin/data/update.dart';
import 'package:mobin/mushaf/reader_screen.dart';
import 'package:mobin/settings/settings_sheet.dart';

import 'support.dart';

void main() {
  setUpAll(loadFonts);
  const quiet = {'iqra-wmark': '', 'iqra-apptour': '9', 'iqra-tstour': '9', 'iqra-welcome': '1'};
  final newer = (version: '1.0.9', page: Uri.parse('https://apps.apple.com/app/id6851667647'));
  Finder key(String k) => find.byKey(ValueKey(k));
  ReaderScreenState reader(WidgetTester tester) => tester.state<ReaderScreenState>(find.byType(ReaderScreen));
  Future<void> wait(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
  }

  test('versions are compared as numbers, part by part', () {
    expect(versionAfter('1.0.10', '1.0.9'), isTrue);
    expect(versionAfter('1.1', '1.0.9'), isTrue);
    expect(versionAfter('1.0.8', '1.0.8'), isFalse);
    expect(versionAfter('1.0', '1.0.0'), isFalse);
    expect(versionAfter('1.0.7', '1.0.8'), isFalse);
    expect(versionAfter('', '1.0.8'), isFalse);
    expect(versionAfter('new', '1.0.8'), isFalse);
  });

  test('the file: each store by itself, and only the stores\' own pages', () {
    const file = '{"ios":{"version":"1.0.9","page":"https://apps.apple.com/app/id6851667647"},"android":{"version":"","page":"https://play.google.com/store/apps/details?id=mobin.app"}}';
    expect(updateIn(file, 'ios', '1.0.8'), newer);
    expect(updateIn(file, 'ios', '1.0.9'), isNull);
    expect(updateIn(file, 'android', '1.0.8'), isNull); // (not published yet)
    expect(updateIn(file.replaceAll('apps.apple.com', 'example.com'), 'ios', '1.0.8'), isNull);
    const gallery = '{"huawei":{"version":"1.0.9","page":"https://appgallery.huawei.com/app/C1"}}';
    expect(updateIn(gallery, 'huawei', '1.0.8')?.version, '1.0.9');
    expect(updateIn(gallery, 'android', '1.0.8'), isNull);
    expect(updateIn(gallery.replaceAll('appgallery.huawei.com', 'play.google.com'), 'huawei', '1.0.8'), isNull);
    expect(updateIn('<html>', 'ios', '1.0.8'), isNull);
    expect(updateIn('{}', 'ios', '1.0.8'), isNull);
  });

  testWidgets('the window comes once, waits for what is open, and opens the store', (tester) async {
    final opened = <Uri>[];
    await pumpApp(tester, page: 3, more: quiet, update: () async => newer, openLink: opened.add);
    final r = reader(tester);
    r.setSettings(true);
    await wait(tester);
    expect(r.updateOpen, isFalse); // (the settings are open)
    r.setSettings(false);
    await wait(tester);
    expect(r.updateOpen, isTrue);
    expect(r.widget.store.get('upd', ''), '1.0.9');
    await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/update.png'));
    await tester.tap(key('update-now'));
    await tester.pump();
    expect(opened.single, newer.page);
    expect(r.updateOpen, isFalse);
  });

  testWidgets('sideways at night; the device\'s back closes it; the card stays in «جديد التطبيق»', (tester) async {
    final opened = <Uri>[];
    await pumpApp(tester, page: 3, size: const Size(844, 390), brightness: Brightness.dark, more: quiet, update: () async => newer, openLink: opened.add, version: '١.٠.٨ (٥١)');
    await wait(tester);
    final r = reader(tester);
    expect(r.updateOpen, isTrue);
    await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/update-sideways-night.png'));
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(r.updateOpen, isFalse);
    r.setSettings(true);
    await wait(tester);
    tester.widget<SettingsSheet>(find.byType(SettingsSheet)).onTab(SettingsTab.news);
    await wait(tester);
    await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/update-card.png'));
    await tester.tap(key('news-update'));
    expect(opened.single, newer.page);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a version already said, none newer, or no connection: no window', (tester) async {
    for (final (more, ask) in <(Map<String, Object>, Future<AppUpdate?> Function())>[
      ({...quiet, 'iqra-upd': '1.0.9'}, () async => newer),
      (quiet, () async => null),
      (quiet, () async => throw Exception('no connection')),
    ]) {
      await pumpApp(tester, page: 3, more: more, update: ask);
      await wait(tester);
      expect(reader(tester).updateOpen, isFalse);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }
  });
}
