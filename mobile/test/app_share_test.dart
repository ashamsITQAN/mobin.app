// «شارك التطبيق» (Ahmad, 1 Jan 2027): from the settings and from the logo's window; what goes out on each system.
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/app.dart';
import 'package:mobin/mushaf/reader_screen.dart';
import 'package:mobin/share/app_share.dart';

import 'share_test.dart' show FakeSender;
import 'support.dart';

class _Sender extends FakeSender {
  String? words;
  @override
  Future<String> send(Uint8List bytes, String name, String mime, {String? text}) {
    words = text;
    return super.send(bytes, name, mime, text: text);
  }
}

void main() {
  setUpAll(loadFonts);
  Finder key(String k) => find.byKey(ValueKey(k));
  ReaderScreenState reader(WidgetTester tester) => tester.state<ReaderScreenState>(find.byType(ReaderScreen));
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  test('the build for Huawei names no store: the site and the channels alone', () {
    expect([for (final p in appPlaces(TargetPlatform.android, huawei: true)) Uri.parse(p.$3).host], ['mobin.app', 'www.youtube.com', 't.me']);
  });

  testWidgets('a phone: from the settings; the card goes with its words, and is kept', (tester) async {
    final sender = _Sender(), opened = <Uri>[];
    await pumpApp(tester, page: 3, size: const Size(360, 740), sender: sender, openLink: opened.add);
    await tester.pumpAndSettle();
    reader(tester).setSettings(true);
    await settle(tester);
    await tester.tap(key('set-share'));
    await settle(tester);
    expect(tester.takeException(), isNull);
    await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/app-share-phone.png'));
    await tester.tap(key('as-send'));
    await settle(tester);
    expect(sender.sent.single.$1, 'mobin.jpg');
    expect(sender.bytes.single.length, greaterThan(100000));
    for (final s in ['https://mobin.app/', 'apps.apple.com', 'play.google.com', 'youtube.com/@mobin_app', 't.me/mobindotapp']) {
      expect(sender.words, contains(s));
    }
    await tester.tap(key('as-save'));
    await settle(tester);
    expect(sender.kept, ['mobin']);
    expect(find.text('حُفظت البطاقة في معرض الصور بجهازك.'), findsOneWidget);
    await tester.ensureVisible(key('as-https://t.me/mobindotapp'));
    await tester.tap(key('as-https://t.me/mobindotapp'));
    expect('${opened.single}', 'https://t.me/mobindotapp');
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(reader(tester).appShareOpen, isFalse);
  });

  for (final MapEntry(key: name, value: size) in const {'tablet': Size(820, 1180), 'sideways': Size(844, 390)}.entries) {
    testWidgets('$name: from the logo\'s window', (tester) async {
      await pumpApp(tester, page: 3, size: size);
      await tester.pumpAndSettle();
      reader(tester).openAbout();
      await settle(tester);
      await tester.tap(key('about-share'));
      await settle(tester);
      expect(reader(tester).aboutOpen, isFalse);
      expect(tester.takeException(), isNull);
      await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/app-share-$name.png'));
      await tester.tap(key('as-close'));
      await settle(tester);
      expect(reader(tester).appShareOpen, isFalse);
    });
  }

  testWidgets('an iPhone: no other system\'s store is named', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final sender = _Sender();
    await pumpApp(tester, page: 3, sender: sender);
    await tester.pumpAndSettle();
    reader(tester).openAppShare();
    await settle(tester);
    expect(key('as-https://apps.apple.com/app/id6851667647'), findsOneWidget);
    expect(appPlaces(TargetPlatform.iOS).any((x) => '$x'.contains('oogle')), isFalse);
    await tester.tap(key('as-send'));
    await settle(tester);
    for (final s in ['oogle', 'أندرويد']) {
      expect(sender.words, isNot(contains(s)));
    }
    debugDefaultTargetPlatformOverride = null;
  });
}
