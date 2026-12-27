// «شكل الكتاب» on a tablet: a turn is a leaf swinging over the spine, following the finger (the web app's leafStart,
// leafSet, leafEnd; Ahmad, 12 Dec 2026: the leaf's turn is for tablets and computers, the shade for everyone).
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';
import 'package:mobin/app.dart';
import 'package:mobin/mushaf/reader_screen.dart';

import 'support.dart';

void main() {
  setUpAll(loadFonts);
  ReaderScreenState reader(WidgetTester tester) => tester.state<ReaderScreenState>(find.byType(ReaderScreen));
  const tablet = Size(1280, 800);

  Future<void> frames(WidgetTester tester, [int n = 20]) async {
    for (var i = 0; i < n; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  testWidgets('the leaf follows the finger, with the coming pages under it, and goes over when let go past a quarter', (tester) async {
    await pumpApp(tester, page: 3, size: tablet, more: const {'iqra-book': '1'});
    final r = reader(tester);
    final g = await tester.startGesture(const Offset(900, 400));
    for (var x = 0; x < 300; x += 20) {
      await g.moveBy(const Offset(-20, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await frames(tester, 60);
    // (going back, the right-hand page rises and lands on the left, where page 2 now is)
    final l = r.leaf.value!;
    expect([l.dir, l.two, l.front.page, l.others.single.page, l.back?.page], [-1, true, 3, 4, 2]);
    expect(l.angle, closeTo(300 / 1280 * 180, 2));
    expect(r.page, 1); // (the new pages are under it already)
    if (const bool.fromEnvironment('LEAF_SHOT')) {
      debugDisableShadows = false;
      await expectLater(find.byType(MobinApp), matchesGoldenFile('/tmp/leaf-mid.png'));
      debugDisableShadows = true;
    }
    await g.up();
    await frames(tester, 60);
    expect(r.leaf.value, isNull);
    expect(r.page, 1);
  });

  testWidgets('let go short of the way, the leaf lies down again and the old pages come back', (tester) async {
    await pumpApp(tester, page: 3, size: tablet, more: const {'iqra-book': '1'});
    final r = reader(tester);
    final g = await tester.startGesture(const Offset(700, 400));
    const slow = Duration(milliseconds: 400); // (the touch's own clock: a slow pull, not a flick)
    for (var i = 0; i < 4; i++) {
      await g.moveBy(const Offset(-20, 0), timeStamp: slow);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await frames(tester);
    expect(r.leaf.value?.dir, -1);
    await g.up(timeStamp: slow);
    await frames(tester, 40);
    expect(r.leaf.value, isNull);
    expect(r.page, 3);
  });

  testWidgets('the buttons and keys turn a leaf too; a phone turns as before, with no leaf', (tester) async {
    await pumpApp(tester, page: 3, size: tablet, more: const {'iqra-book': '1'});
    final r = reader(tester);
    final going = r.go(-1);
    await frames(tester, 5);
    expect(r.leaf.value, isNotNull);
    await frames(tester, 80);
    await going;
    expect([r.leaf.value, r.page], [null, 1]);

    await pumpApp(tester, page: 3, more: const {'iqra-book': '1'});
    final p = reader(tester);
    final g = await tester.startGesture(const Offset(100, 400));
    await g.moveBy(const Offset(40, 0));
    await tester.pump();
    expect(p.leaf.value, isNull);
    await g.up();
    await tester.pumpAndSettle();
  });
}
