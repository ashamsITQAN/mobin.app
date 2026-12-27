// The opening screen: the logo in its light, line 7 of page 110 under it with its gleam, and the site's name, as the web
// app's #splash; a tap or about 4.5 s ends it.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/app.dart';
import 'package:mobin/mushaf/page_data.dart';
import 'package:mobin/mushaf/page_source.dart';
import 'package:mobin/ui/splash.dart';

import 'support.dart';

void main() {
  setUpAll(loadFonts);

  Future<void> open(WidgetTester tester, {Size size = const Size(390, 844)}) async {
    final page = (await tester.runAsync(() => PageSource().page(110)))!; // (the app's own page, read away from the test's clock)
    await pumpApp(tester, size: size, opening: () async => page, settle: false);
    await tester.pump();
  }

  SplashScreenState splash(WidgetTester tester) => tester.state<SplashScreenState>(find.byType(SplashScreen));

  testWidgets('the line is the seventh of page 110, whole', (tester) async {
    final MushafPage page = (await tester.runAsync(() => PageSource().page(110)))!;
    final line = page.lines.firstWhere((l) => l['data-line'] == '7');
    expect(line.byClass('word').length, 7);
    expect(line.byClass('ayah-fragment').map((f) => f['data-ayah-key']).toSet(), {'5:15'});
  });

  testWidgets('splash', (tester) async {
    await open(tester);
    expect(find.byType(SplashScreen), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 100));
    expect(splash(tester).hasLine, isTrue);
    await tester.pump(const Duration(milliseconds: 1700));
    await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/splash-1.png')); // (all of it in, before the gleam)
    await tester.pump(const Duration(milliseconds: 560));
    await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/splash-2.png')); // (the gleam half way over the line)
    await tester.pump(const Duration(milliseconds: 2200));
    await tester.pump(const Duration(milliseconds: 800)); // (4.5 s: it fades, then is gone)
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(SplashScreen), findsNothing);
  });

  testWidgets('a tap ends it at once', (tester) async {
    await open(tester);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey('splash')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(SplashScreen), findsOneWidget); // (fading)
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(SplashScreen), findsNothing);
  });

  testWidgets('with motion reduced: all of it at once, no gleam, a shorter stay', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await open(tester);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(SplashScreen), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1600));
    await tester.pump(const Duration(milliseconds: 750));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(SplashScreen), findsNothing);
  });

  testWidgets('on a tablet lying down', (tester) async {
    await open(tester, size: const Size(1280, 800));
    await tester.pump(const Duration(milliseconds: 1800));
    await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/splash-wide.png'));
    await tester.tap(find.byKey(const ValueKey('splash')));
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump(const Duration(milliseconds: 50));
  });
}
