// The logo in the top bar and the window it opens, «حول التطبيق» (Ahmad, 27 Dec 2026), as on the web.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/app.dart';
import 'package:mobin/mushaf/reader_screen.dart';
import 'package:mobin/settings/settings_sheet.dart';
import 'package:mobin/ui/about_window.dart';
import 'package:mobin/ui/article.dart';
import 'package:mobin/ui/exact_text.dart';
import 'package:mobin/ui/window.dart';

import 'support.dart';

void main() {
  setUpAll(loadFonts);
  Finder key(String k) => find.byKey(ValueKey(k));
  Finder says(String t) => find.byWidgetPredicate((w) => w is ExactText && w.text == t);
  ReaderScreenState reader(WidgetTester tester) => tester.state<ReaderScreenState>(find.byType(ReaderScreen));
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20))); // (the page the line is taken from)
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  const sizes = {'wide': Size(1280, 800), 'tablet': Size(820, 1180), 'small-tablet': Size(540, 900), 'sideways': Size(844, 390)};
  for (final MapEntry(key: name, value: size) in sizes.entries) {
    testWidgets('$name: the logo stands clear of the tools, opens the window, and the window closes', (tester) async {
      await pumpApp(tester, page: 3, size: size, version: '١.٠.٢ (١١١)');
      await tester.pumpAndSettle();
      final logo = tester.getRect(key('about-open')), short = name == 'sideways';
      expect(logo.height, short ? 32 : 42);
      for (final id in ['full-open', 'bar-idx', 'me-open', 'set-open']) {
        if (key(id).evaluate().isNotEmpty) expect(tester.getRect(key(id)).right, lessThan(logo.left));
      }
      await tester.tap(key('about-open'));
      await settle(tester);
      expect(tester.takeException(), isNull);
      // the article first, then the sources, then how it is built
      expect(find.byType(Article), findsOneWidget);
      expect(find.textContaining('تطبيق ذكي وعصري وسلس', findRichText: true), findsOneWidget);
      if (name == 'tablet') await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/about-article-tablet.png'));
      await tester.tap(key('about-src'));
      await settle(tester);
      expect(says('المصادر'), findsNothing); // (the tabs are plain words)
      expect(says(aboutSources.first.$1), findsOneWidget);
      if (name == 'tablet') await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/about-tablet.png'));
      if (short) await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/about-sideways.png'));
      await tester.tap(key('about-how'));
      await settle(tester);
      expect(says(aboutHow.first), findsOneWidget);
      expect(says(aboutSources.first.$1), findsNothing);
      await tester.tap(key('about-close'));
      await settle(tester);
      expect(reader(tester).aboutOpen, isFalse);
    });
  }

  testWidgets('a phone upright: no logo in the bar; the card in «جديد التطبيق» opens it, and its foot leads on', (tester) async {
    final opened = <Uri>[];
    await pumpApp(tester, page: 3, brightness: Brightness.dark, version: '١.٠.٢ (١١١)', openLink: opened.add);
    await tester.pumpAndSettle();
    expect(key('about-open'), findsNothing);
    reader(tester).setSettings(true);
    await settle(tester);
    tester.widget<SettingsSheet>(find.byType(SettingsSheet)).onTab(SettingsTab.news);
    await settle(tester);
    await tester.tap(key('about-more'));
    await settle(tester);
    expect(reader(tester).aboutOpen, isTrue);
    expect(find.text('نسخة الجوال · رقم الإصدار: ١.٠.٢ (١١١)'), findsOneWidget);
    await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/about-phone-night.png'));
    await tester.tap(key('about-privacy'));
    expect('${opened.single}', 'https://mobin.app/privacy.html');
    await tester.tap(key('about-youtube'));
    await tester.tap(key('about-telegram'));
    expect(opened.skip(1).join(' '), 'https://www.youtube.com/@mobin_app https://t.me/mobindotapp');
    await tester.tap(key('about-contact'));
    await settle(tester);
    expect(reader(tester).aboutOpen, isFalse);
    expect(tester.widget<SettingsSheet>(find.byType(SettingsSheet)).tab, SettingsTab.contact);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the article: a section chosen at its head is brought up, a link opens, and no store but the reader\'s own is named', (tester) async {
    final opened = <Uri>[];
    await pumpApp(tester, page: 3, openLink: opened.add);
    await tester.pumpAndSettle();
    reader(tester).openAbout();
    await settle(tester);
    expect(tester.takeException(), isNull);
    final go = find.byWidgetPredicate((w) => w is PlainButton && w.name == 'التسميع');
    await tester.ensureVisible(go);
    await settle(tester);
    await tester.tap(go);
    await settle(tester);
    final body = tester.getRect(key('about-body-art')), head = tester.getRect(find.textContaining('٩. التسميع', findRichText: true));
    expect(head.top - body.top, inInclusiveRange(0, 60));
    await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/about-article-phone.png'));
    for (final s in ['Google Play', 'أندرويد', 'App Store']) {
      expect(find.textContaining(s, findRichText: true), findsNothing);
    }
  });

  testWidgets('the device\'s back closes it', (tester) async {
    await pumpApp(tester, page: 3, size: sizes['wide']!);
    await tester.pumpAndSettle();
    reader(tester).openAbout();
    await settle(tester);
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(reader(tester).aboutOpen, isFalse);
  });
}
