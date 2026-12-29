import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/mushaf/page_data.dart';
import 'package:mobin/mushaf/page_layout.dart';
import 'package:mobin/mushaf/page_shell.dart';
import 'package:mobin/mushaf/reader_screen.dart';
import 'package:mobin/ui/colors.dart';
import 'package:mobin/ui/top_bar.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

MushafPage fixture(int n) => MushafPage.parse(File('test/fixtures/${n.toString().padLeft(3, '0')}.mbn').readAsBytesSync());

void main() {
  test('a page keeps the tree and the keys the web app reads', () {
    final p = fixture(3);
    expect(p.number, 3);
    expect([p.width, p.height], [345, 550]);
    expect(p.lines.length, 15);
    final words = p.root.byClass('word').toList();
    expect(words.length, 127);
    expect(words.first['data-word-key'], '2:6:1');
    expect(p.root.byClass('ayah-mark').map((m) => m['data-ayah-key']), containsAll(['2:6', '2:16']));
    expect(p.root.byClass('letter').length, 570);
    expect(fixture(2).root.byClass('surah-name').single['data-sid'], '2');
    expect(fixture(176).root.byClass('sajdah-mark').single['data-ayah-key'], '7:206');
  });

  test('a short page keeps its printed spacing, in the middle (the web app: viewBox 62.227 63.921 220.791 422.205)', () {
    final l = PageLayout.fit(fixture(1), 376, 719);
    expect(l.moves, isEmpty);
    expect(l.viewBox.left, closeTo(62.227, .02));
    expect(l.viewBox.top, closeTo(63.921, .02));
    expect(l.viewBox.width, closeTo(220.791, .03));
    expect(l.viewBox.height, closeTo(422.205, .03));
    expect(l.height, 719);
    expect(l.opensWithBanner, isTrue);
  });

  test('a full page is spread down the screen: every line moves, the first stays', () {
    final p = fixture(3), l = PageLayout.fit(p, 376, 719);
    final lines = [...p.lines]..sort((a, b) => int.parse(a['data-line']!).compareTo(int.parse(b['data-line']!)));
    expect(l.moves[lines.first], 0);
    final steps = [for (final x in lines) l.moves[x]!];
    for (var i = 1; i < steps.length; i++) {
      expect(steps[i], greaterThan(steps[i - 1]));
    }
    expect(l.viewBox.height * 376 / l.viewBox.width, closeTo(719, .5));
    expect(l.opensWithBanner, isFalse);
    // every ayah number goes down with its line
    for (final m in p.root.byClass('ayah-mark')) {
      expect(l.moves[m], isNotNull);
    }
  });

  test('digits are written in Arabic', () => expect(ar('الصفحة 604'), 'الصفحة ٦٠٤'));

  ReaderScreenState reader(WidgetTester tester) => tester.state<ReaderScreenState>(find.byType(ReaderScreen));
  // the page's own box on the screen: from the top of its head to the bottom of its foot
  // (the page shown, not those drawn beside it for a turn)
  Finder shown(Key k) => find.descendant(of: find.byKey(const ValueKey('shown')), matching: find.byKey(k));
  Rect pageRect(WidgetTester tester) => tester.getRect(shown(const ValueKey('page-head'))).expandToInclude(tester.getRect(shown(const ValueKey('page-foot'))));
  const middle = Offset(195, 450);

  testWidgets('later pages lie to the left, and the app opens where the reading was', (tester) async {
    await loadFonts();
    await pumpApp(tester, page: 2);
    expect(find.text('سورة البقرة'), findsOneWidget);
    expect(reader(tester).page, 2);
    await tester.dragFrom(middle, const Offset(150, 0)); // the finger goes right: the next page comes from the left
    await tester.pumpAndSettle();
    expect(reader(tester).page, 3);
    expect(find.bySemanticsLabel('الصفحة 3'), findsOneWidget);
    expect((await SharedPreferences.getInstance()).getString('iqra-page'), '3');
    await tester.dragFrom(middle, const Offset(-150, 0));
    await tester.pumpAndSettle();
    await tester.dragFrom(middle, const Offset(-150, 0));
    await tester.pumpAndSettle();
    expect(reader(tester).page, 1);
    expect(find.text('سورة الفاتحة'), findsOneWidget);
  });

  testWidgets('the page follows the finger; let go short of a quarter of the way and it settles back', (tester) async {
    await loadFonts();
    await pumpApp(tester, page: 2);
    const slow = Duration(milliseconds: 400); // the touch's own clock: a slow pull, not a flick
    final g = await tester.startGesture(middle);
    await tester.pump(slow);
    await g.moveBy(const Offset(30, 0), timeStamp: slow);
    await g.moveBy(const Offset(30, 0), timeStamp: slow);
    await tester.pump();
    expect(pageRect(tester).left, closeTo(4 + 60, .01));
    await g.up(timeStamp: slow);
    await tester.pumpAndSettle();
    expect(reader(tester).page, 2);
    expect(pageRect(tester).left, 4);
    // past a quarter (97.5 of 390) it turns, however slowly
    final g2 = await tester.startGesture(middle);
    await tester.pump(const Duration(milliseconds: 400));
    await g2.moveBy(const Offset(50, 0), timeStamp: slow);
    await g2.moveBy(const Offset(50, 0), timeStamp: slow);
    await g2.up(timeStamp: slow);
    await tester.pumpAndSettle();
    expect(reader(tester).page, 3);
  });

  testWidgets('a page that moves is the same page throughout: never made anew, never a word of loading', (tester) async {
    await loadFonts();
    await pumpApp(tester, page: 2);
    // (the page shown, not those drawn beside it for a turn)
    final shownShell = find.descendant(of: find.byKey(const ValueKey('shown')), matching: find.byType(PageShell));
    const loading = 'جارٍ تحميل الصفحة…';
    final shell = tester.element(shownShell), art = tester.renderObject(find.bySemanticsLabel('صفحة المصحف 2'));
    // held by a finger, let go, and through the change to full screen and back
    final g = await tester.startGesture(middle);
    await g.moveBy(const Offset(40, 0), timeStamp: const Duration(milliseconds: 400));
    await tester.pump();
    expect(tester.element(shownShell), same(shell));
    expect(find.text(loading), findsNothing);
    await g.up(timeStamp: const Duration(milliseconds: 800));
    await tester.pump();
    expect(find.text(loading), findsNothing);
    await tester.pumpAndSettle();
    reader(tester).setFull(true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.element(shownShell), same(shell));
    expect(find.text(loading), findsNothing);
    await tester.pumpAndSettle();
    reader(tester).setFull(false);
    await tester.pumpAndSettle();
    expect(tester.element(shownShell), same(shell));
    expect(tester.renderObject(find.bySemanticsLabel('صفحة المصحف 2')), same(art));
    // the page turned to was read ahead: its first drawing is the page itself
    reader(tester).go(1);
    for (var i = 0; i < 80 && reader(tester).page == 2; i++) {
      await tester.pump(const Duration(milliseconds: 10));
    }
    expect(reader(tester).page, 3);
    expect(find.text(loading), findsNothing);
    expect(find.bySemanticsLabel('صفحة المصحف 3'), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('no page before the first: the page barely gives, and stays', (tester) async {
    await loadFonts();
    await pumpApp(tester);
    final g = await tester.startGesture(middle);
    await g.moveBy(const Offset(-50, 0));
    await g.moveBy(const Offset(-50, 0));
    await tester.pump();
    expect(pageRect(tester).left, closeTo(4 - 25, .01));
    await g.up();
    await tester.pumpAndSettle();
    expect(reader(tester).page, 1);
  });

  testWidgets('a quick swipe up enters full screen and a swipe down leaves it', (tester) async {
    await loadFonts();
    await pumpApp(tester);
    final tall = pageRect(tester).height;
    await tester.dragFrom(middle, const Offset(0, -120));
    await tester.pumpAndSettle();
    expect(reader(tester).full, isTrue);
    expect(find.bySemanticsLabel('الإعدادات'), findsNothing);
    expect(pageRect(tester).height, tall + 59); // the page takes the bar's room
    // a tap brings the floating search alone, never the bar (Ahmad, 30 Dec 2026)
    await tester.tapAt(middle);
    await tester.pumpAndSettle();
    expect(reader(tester).dockOn, isTrue);
    expect(find.byKey(const ValueKey('find-open')).hitTestable(), findsOneWidget);
    expect(find.byType(TopBar), findsNothing);
    await tester.dragFrom(middle, const Offset(0, 120));
    await tester.pumpAndSettle();
    expect(reader(tester).full, isFalse);
    expect(find.bySemanticsLabel('الفهرس'), findsOneWidget);
    expect(pageRect(tester).height, tall);
    // from the screen's top edge the swipe is the system's
    await tester.dragFrom(const Offset(195, 800), const Offset(0, -20));
    await tester.dragFrom(const Offset(195, 830), const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(reader(tester).full, isFalse);
  });

  // The search floats in full screen wherever it stands outside it: on a tablet, and where the reader put it in the bar.
  for (final (size, prefs) in [
    (const Size(1280, 800), <String, Object>{}),
    (const Size(844, 390), <String, Object>{}),
    (const Size(390, 844), <String, Object>{'iqra-bar-phone': '{"on":["find-open","bar-idx","set-open"],"off":["me-open","hifz-open","ts-go","lis-go","marks-go","theme-go"]}'}),
  ]) {
    testWidgets('in full screen a tap brings the search alone on ${size.width} x ${size.height}', (tester) async {
      await loadFonts();
      await pumpApp(tester, page: 50, size: size, more: prefs);
      expect(find.byKey(const ValueKey('find-open')).hitTestable(), prefs.isEmpty ? findsNothing : findsOneWidget);
      reader(tester).setFull(true);
      await tester.pumpAndSettle();
      reader(tester).setDock(false);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('find-open')).hitTestable(), findsNothing);
      reader(tester).setDock(true);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('find-open')).hitTestable(), findsOneWidget);
      expect(find.byType(TopBar), findsNothing);
      await tester.dragFrom(Offset(size.width / 2, size.height / 3), const Offset(0, 120));
      await tester.pumpAndSettle();
      expect(reader(tester).full, isFalse);
      expect(find.byType(TopBar), findsOneWidget);
    });
  }

  // Entering and leaving full screen, the page is drawn from where it really stood to where it really stands: its first
  // frame is the old place exactly, and no edge ever passes beyond its two ends (the jolt Ahmad saw at the foot). (Each
  // size is a page fitted to the screen; past 520 wide and not tall enough, the page is a box of its own.)
  for (final size in const [Size(390, 844), Size(390, 1500), Size(500, 700), Size(392.7, 786.5)]) {
    testWidgets('full screen comes and goes without a jolt on a screen of ${size.width} x ${size.height}', (tester) async {
      await loadFonts();
      await pumpApp(tester, page: 2, size: size);
      await tester.pump(const Duration(seconds: 10)); // the floating tools have stepped aside
      // (the page's drawing, and the box of its number at the foot: nothing inside the page may be stretched or
      // shifted on the way either. Ahmad's second video: the head rose by 2 and the last line fell by 4 in the first
      // frame, when the whole page was stretched as one picture.)
      final art = find.bySemanticsLabel('صفحة المصحف 2'), foot = find.bySemanticsLabel('الصفحة 2');
      final bar = find.byType(TopBar);
      Future<void> change(bool on, {bool barInPlace = false}) async {
        final from = pageRect(tester), artFrom = tester.getRect(art), footFrom = tester.getRect(foot);
        reader(tester).setFull(on);
        await tester.pump();
        expect(pageRect(tester).top, closeTo(from.top, 1e-9)); // the first frame is the screen as it stood
        expect(tester.getRect(art).top, closeTo(artFrom.top, 1e-9));
        final seen = <Rect>[pageRect(tester)];
        double? gap; // between the bar's lower edge and the page's head
        for (var i = 0; i < 40; i++) {
          await tester.pump(const Duration(milliseconds: 8)); // a phone that draws 120 times a second, as Ahmad's does
          final now = pageRect(tester);
          seen.add(now);
          // The foot is the fixed point: the page's number and the lower gold line do not move by the least fraction
          // (rounded anew at every step, the drawing's height shifted them half a point back and forth: a tremble).
          expect(tester.getRect(foot).top, closeTo(footFrom.top, 1e-9));
          expect(tester.getRect(foot).size, footFrom.size);
          expect(tester.getRect(art).bottom, closeTo(artFrom.bottom, 1e-9));
          expect(now.bottom, closeTo(from.bottom, 1e-9));
          expect(tester.getRect(art).top - now.top, closeTo(artFrom.top - from.top, 1e-9)); // and the head its own height
          // the bar and the page's head go as one piece: the bar never lies over the page on its way
          if (!barInPlace && bar.evaluate().isNotEmpty) {
            gap ??= now.top - tester.getRect(bar).bottom;
            expect(now.top - tester.getRect(bar).bottom, closeTo(gap, 1e-9));
            expect(gap, greaterThanOrEqualTo(0));
          }
        }
        await tester.pumpAndSettle();
        final to = pageRect(tester);
        expect(to.top, isNot(closeTo(from.top, 1))); // the page did take a new place
        expect(bar.evaluate().isEmpty, on); // and the bar is there, or is not
        for (var i = 1; i < seen.length; i++) {
          expect(seen[i].top, inInclusiveRange(math.min(from.top, to.top) - 1e-9, math.max(from.top, to.top) + 1e-9));
          expect((seen[i].top - to.top).abs(), lessThanOrEqualTo((seen[i - 1].top - to.top).abs() + 1e-9)); // always nearer
          expect((seen[i].top - seen[i - 1].top).abs(), lessThan(12)); // and never by a leap
        }
      }

      await change(true);
      expect(reader(tester).dockOn, isFalse);
      await change(false); // (with no bar showing over the page to measure by)
      await change(true);
      reader(tester).setDock(true);
      await tester.pumpAndSettle();
      await change(false, barInPlace: true); // brought by a tap, the bar is over the page already, and stays
    });
  }

  testWidgets('while full screen comes and goes, the foot of the page is the same picture in every frame', (tester) async {
    // A phone like Ahmad's: 1080 x 2318 dots at 2.75 to the point, the system's bars above and below (so nothing falls
    // on whole points). The strip from the lower gold line down is compared dot for dot.
    await loadFonts();
    tester.view.padding = const FakeViewPadding(top: 102, bottom: 53);
    await pumpApp(tester, page: 3, size: const Size(1080, 2318) / 2.75, pixelRatio: 2.75);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    final art = find.bySemanticsLabel('صفحة المصحف 3');
    Future<Uint8List> strip() async {
      final layer = tester.binding.renderViews.first.debugLayer! as OffsetLayer, size = tester.view.physicalSize;
      final top = ((tester.getRect(art).bottom - 3) * 2.75).floorToDouble();
      final bytes = await tester.runAsync(() async {
        final im = await layer.toImage(Rect.fromLTRB(0, top, size.width, size.height));
        final d = await im.toByteData();
        im.dispose();
        return d!.buffer.asUint8List();
      });
      return bytes!;
    }

    final rest = await strip();
    expect(rest.toSet().length, greaterThan(8)); // (there is something in it: the line, the number in its box)
    for (final on in [true, false]) {
      reader(tester).setFull(on);
      await tester.pump();
      for (var i = 0; i < 31; i++) {
        await tester.pump(const Duration(microseconds: 8333));
        if (i % 3 == 0 || i < 4) expect(listEquals(await strip(), rest), isTrue, reason: 'frame $i on the way ${on ? 'in' : 'out'}');
      }
      await tester.pumpAndSettle();
      expect(listEquals(await strip(), rest), isTrue);
    }
  });

  testWidgets('a tap puts the floating search away and brings it back; it steps aside by itself after nine seconds', (tester) async {
    await loadFonts();
    await pumpApp(tester);
    expect(reader(tester).dockOn, isTrue); // shown once at the start
    await tester.pump(const Duration(seconds: 10));
    expect(reader(tester).dockOn, isFalse);
    await tester.tapAt(middle);
    await tester.pump();
    expect(reader(tester).dockOn, isTrue);
    await tester.tapAt(middle);
    await tester.pump();
    expect(reader(tester).dockOn, isFalse);
    // a tap on the page's own buttons is theirs
    await tester.tap(find.bySemanticsLabel('علامة على الصفحة'));
    await tester.pump();
    expect(reader(tester).dockOn, isFalse);
    await tester.pumpAndSettle();
  });

  testWidgets('two fingers enlarge the page, and an enlarged page is moved, not turned', (tester) async {
    await loadFonts();
    await pumpApp(tester);
    final a = await tester.startGesture(const Offset(150, 450), pointer: 1), b = await tester.startGesture(const Offset(240, 450), pointer: 2);
    await tester.pump();
    for (var i = 0; i < 6; i++) {
      await a.moveBy(const Offset(-15, 0));
      await b.moveBy(const Offset(15, 0));
      await tester.pump();
    }
    await a.up();
    await b.up();
    await tester.pumpAndSettle();
    expect(reader(tester).zoom, greaterThan(1.5));
    expect(reader(tester).page, 1);
    await tester.dragFrom(middle, const Offset(150, 0));
    await tester.pumpAndSettle();
    expect(reader(tester).page, 1);
  });

  testWidgets('the bar\'s button turns the night on and off, and the choice is kept', (tester) async {
    await loadFonts();
    await pumpApp(tester);
    await tester.tap(find.bySemanticsLabel('الوضع الليلي'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('الوضع النهاري'), findsOneWidget);
    expect((await SharedPreferences.getInstance()).getString('iqra-theme'), 'dark');
  });

  testWidgets('every button says what it is to a screen reader, in the web app\'s words', (tester) async {
    await loadFonts();
    await pumpApp(tester);
    for (final label in ['الفهرس', 'مساحتي: خططي وأهدافي ونشاطي وعلاماتي وتعليقاتي', 'الحفظ', 'تسميع', 'الإعدادات', 'علامة على الصفحة', 'الصفحة 1', 'البحث والتنقل', 'صفحة المصحف 1']) {
      expect(find.bySemanticsLabel(label), findsOneWidget, reason: label);
    }
  });
}
