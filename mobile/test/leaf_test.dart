// Turning by hand (the web app's TURN; Ahmad, 28 Dec 2026): the facing page moves in beside the one shown; a new pair
// comes with the book's edges between; and in «شكل الكتاب» the leaf folds over under the finger, the next page on its
// back, unless «التقليب في شكل الكتاب» says «انزلاق».
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';
import 'package:mobin/app.dart';
import 'package:mobin/mushaf/page_source.dart';
import 'package:mobin/mushaf/page_turn.dart';
import 'package:mobin/mushaf/reader_screen.dart';

import 'support.dart';

void main() {
  setUpAll(loadFonts);
  ReaderScreenState reader(WidgetTester tester) => tester.state<ReaderScreenState>(find.byType(ReaderScreen));
  const tablet = Size(1280, 800), phone = Size(390, 844);
  const slow = Duration(milliseconds: 400); // (the touch's own clock: a slow pull, not a flick)

  Future<void> frames(WidgetTester tester, [int n = 20]) async {
    for (var i = 0; i < n; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  Future<TestGesture> pull(WidgetTester tester, Offset from, double dx, {double dy = 0, int steps = 10}) async {
    final g = await tester.startGesture(from);
    await tester.pump(const Duration(milliseconds: 16));
    for (var i = 0; i < steps; i++) {
      await g.moveBy(Offset(dx / steps, dy / steps), timeStamp: slow);
      await tester.pump(const Duration(milliseconds: 16));
    }
    return g;
  }

  Future<void> shot(WidgetTester tester, String name) async {
    if (!const bool.fromEnvironment('TURN_SHOT')) return;
    debugDisableShadows = false;
    await expectLater(find.byType(MobinApp), matchesGoldenFile('/tmp/turn/$name.png'));
    debugDisableShadows = true;
  }

  testWidgets('two pages in the book: the leaf folds under the finger, the new page on its back, and goes over', (tester) async {
    await pumpApp(tester, page: 3, size: tablet, more: const {'iqra-book': '1'});
    final r = reader(tester);
    final g = await pull(tester, const Offset(1000, 600), -300, dy: -40);
    // (going back, the right-hand page is lifted: page 2 on its back, page 1 under it)
    final t = r.turnNow!;
    expect([t.kind, t.dir, t.back, t.under, t.shift], [TurnKind.fold, -1, 2, 1, 0]);
    expect(t.px, greaterThan(300));
    expect(r.page, 3); // (the pages shown stay until the leaf is over)
    await shot(tester, 'two-mid');
    await g.up(timeStamp: slow);
    await frames(tester, 60);
    expect(r.turnNow, isNull);
    expect(r.beside, isEmpty);
    expect(r.page, 1);
    await shot(tester, 'two-end');
  });

  testWidgets('let go short of the way, the leaf lies down again', (tester) async {
    await pumpApp(tester, page: 3, size: tablet, more: const {'iqra-book': '1'});
    final r = reader(tester);
    final g = await pull(tester, const Offset(700, 400), -80, steps: 4);
    expect(r.turnNow?.dir, -1);
    await g.up(timeStamp: slow);
    await frames(tester, 40);
    expect(r.turnNow, isNull);
    expect(r.page, 3);
  });

  testWidgets('one page in the book: to a new pair the leaf folds, and the screen moves to the page on its back', (tester) async {
    await pumpApp(tester, page: 2, size: phone, more: const {'iqra-book': '1'});
    final r = reader(tester);
    final g = await pull(tester, const Offset(60, 700), 200, dy: -30);
    final t = r.turnNow!;
    expect([t.kind, t.dir, t.back, t.under], [TurnKind.fold, 1, 3, 4]);
    expect(t.shift, 390);
    await shot(tester, 'one-mid');
    await g.up(timeStamp: slow);
    await frames(tester, 12);
    await shot(tester, 'one-late');
    await frames(tester, 60);
    expect(r.turnNow, isNull);
    expect(r.page, 3);
    await shot(tester, 'one-end');
  });

  testWidgets('one page: the facing page moves in beside the one shown', (tester) async {
    await pumpApp(tester, page: 3, size: phone, more: const {'iqra-book': '1'});
    final r = reader(tester);
    final g = await pull(tester, const Offset(60, 500), 200);
    final t = r.turnNow!;
    expect(
      [t.kind, t.sides.first.kind, t.sides.first.pages, t.sides.first.off],
      [
        TurnKind.gap,
        TurnKind.side,
        [4],
        390,
      ],
    );
    await shot(tester, 'side-book');
    await g.up(timeStamp: slow);
    await frames(tester, 40);
    expect(r.turnNow, isNull);
    expect(r.page, 4);
  });

  testWidgets('the ordinary look: the facing page with the line between, a new pair with the book\'s edges between', (tester) async {
    await pumpApp(tester, page: 1, size: phone);
    final r = reader(tester);
    var g = await pull(tester, const Offset(60, 500), 200);
    expect(find.byType(SpineLine), findsOneWidget);
    await shot(tester, 'side-plain');
    await g.up(timeStamp: slow);
    await frames(tester, 40);
    expect(r.page, 2);
    g = await pull(tester, const Offset(60, 500), 200);
    expect(r.turnNow!.sides.first.off, 390 + 64);
    expect(find.byType(BookGap), findsWidgets);
    await shot(tester, 'gap-plain');
    await g.up(timeStamp: slow);
    await frames(tester, 40);
    expect(r.page, 3);
    // (and back again, the other way)
    g = await pull(tester, const Offset(300, 500), -200);
    await g.up(timeStamp: slow);
    await frames(tester, 40);
    expect(r.page, 2);
  });

  testWidgets('«التقليب في شكل الكتاب»: «انزلاق» moves the pages over and folds nothing', (tester) async {
    await pumpApp(tester, page: 2, size: phone, more: const {'iqra-book': '1', 'iqra-bookturn': 'slide'});
    final r = reader(tester);
    final g = await pull(tester, const Offset(60, 700), 200);
    expect(r.turnNow!.kind, TurnKind.gap);
    await g.up(timeStamp: slow);
    await frames(tester, 40);
    expect(r.page, 3);
  });

  testWidgets('by the keys and the buttons the leaf goes over by itself', (tester) async {
    await pumpApp(tester, page: 1, size: tablet, more: const {'iqra-book': '1'});
    final r = reader(tester);
    final going = r.go(1);
    await frames(tester, 12);
    expect(r.turnNow?.kind, TurnKind.fold);
    await shot(tester, 'self-mid');
    await frames(tester, 60);
    await tester.runAsync(() => going);
    expect(r.turnNow, isNull);
    expect(r.page, 3);
  });

  testWidgets('the first page has nothing before it: the page barely gives', (tester) async {
    await pumpApp(tester, page: 1, size: phone, more: const {'iqra-book': '1'});
    final r = reader(tester);
    final g = await pull(tester, const Offset(300, 500), -200);
    expect(r.turnNow, isNull);
    await g.up(timeStamp: slow);
    await frames(tester, 30);
    expect(r.page, 1);
  });

  // Ahmad, 30 Dec 2026, a video of a phone held sideways with two pages: «التقليب للرجوع يجعل الصفحة تهز». After every
  // turn back the new pages stood one frame without their writing: they had been let go of while the leaf went over.
  for (final (name, size, more) in [
    ('a phone sideways, two pages', const Size(844, 390), const {'iqra-book': '1', 'iqra-mode': '2'}),
    ('a phone sideways, two pages, the next page\'s word', const Size(844, 390), const {'iqra-book': '1', 'iqra-mode': '2', 'iqra-nextw': '1'}),
    ('a tablet', tablet, const {'iqra-book': '1', 'iqra-nextw': '1'}),
    ('one page upright', phone, const {'iqra-book': '1', 'iqra-nextw': '1'}),
    ('two pages without the book', tablet, const {'iqra-nextw': '1'}),
  ]) {
    testWidgets('turned on and back, a page never stands without its writing: $name', (tester) async {
      final some = ByteData.sublistView(File('test/fixtures/003.mbn').readAsBytesSync());
      await pumpApp(tester, page: 301, size: size, more: more, source: PageSource((_) async => some));
      final r = reader(tester), w = size.width, y = size.height * .6, blank = <String>[];
      for (final dir in const [1, 1, 1, 1, -1, -1, -1, -1, 1, -1]) {
        final before = r.page, g = await tester.startGesture(Offset(dir > 0 ? w * .15 : w * .85, y));
        await tester.pump(const Duration(milliseconds: 16));
        for (var i = 0; i < 10; i++) {
          await g.moveBy(Offset(dir * w * .05, 0), timeStamp: slow);
          await tester.pump(const Duration(milliseconds: 16));
        }
        await g.up(timeStamp: slow);
        for (var i = 0; i < 70; i++) {
          await tester.pump(const Duration(milliseconds: 16));
          if (find.textContaining('جارٍ تحميل الصفحة').evaluate().isNotEmpty) blank.add('$before to ${r.page}, frame $i');
        }
        expect((r.page - before).sign, dir);
      }
      expect(blank, isEmpty);
    });
  }
}
