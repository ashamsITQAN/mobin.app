// The page's border as the page's room opens and closes: full screen, and the player's bar at the foot (Ahmad, 1 Jan 2027:
// «هناك اهتزاز عند الدخول في الانتقال لملء الشاشة والخروج منه مع إطارات الصفحات»، «وفي ايفون الخط يتجاوز الإطار بالعرض»).
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/mushaf/page_source.dart';
import 'package:mobin/mushaf/reader_screen.dart';
import 'package:mobin/ui/themes.dart';

import 'support.dart';

void main() {
  setUpAll(() async {
    await loadFonts();
    OrnArt.bundled = (k) async => File('../public/ornaments/$k.json').readAsStringSync();
  });
  tearDown(() => wearing = null);
  final border = find.byKey(const ValueKey('page-border')), art = find.byKey(const ValueKey('page-art'));

  for (final theme in ornThemes.where((t) => t.key != 'm1405c')) {
    for (final (name, size, more) in <(String, Size, Map<String, Object>)>[
      ('an iPhone', const Size(402, 874), {}),
      ('a leaf of the book look', const Size(411, 882), {'iqra-spine': '1'}),
    ]) {
      testWidgets('${theme.key}, $name: the border and the writing in it keep their measure all the way into full screen and out', (t) async {
        wearing = await t.runAsync(() => OrnArt.load(theme));
        await pumpApp(
          t,
          page: 3,
          size: size,
          source: PageSource((n) async => ByteData.sublistView(File('test/fixtures/${n.toString().padLeft(3, '0')}.mbn').readAsBytesSync())),
          more: {'iqra-ornament': theme.key, 'iqra-ornframe-${theme.key}': '1', 'iqra-wmark': '', ...more},
        );
        await t.pumpAndSettle();
        final reader = t.state<ReaderScreenState>(find.byType(ReaderScreen));
        (BorderLook, double) look() {
          final b = t.getRect(border.first), a = t.getRect(art.first), stand = t.widget<PageBorder>(find.byType(PageBorder).first).stand;
          final i = stand.plan.inside, k = b.width / stand.size.width;
          expect(k, 1);
          // (the writing's place is inside the border's inner line, on all four sides, at this very step)
          expect(a.left - b.left, greaterThanOrEqualTo(i.left + 1));
          expect(b.right - a.right, greaterThanOrEqualTo(stand.size.width - i.right + .9));
          expect(a.top - b.top, greaterThanOrEqualTo(i.top + .9));
          expect(b.bottom - a.bottom, greaterThanOrEqualTo(stand.size.height - i.bottom + .9));
          expect(stand.stretch(b.width, b.height), inInclusiveRange(.85, 1.15));
          expect(stand.cut, inInclusiveRange(i.top, b.height / 3));
          return ((stand: stand, left: a.left - b.left, top: double.parse((a.top - b.top).toStringAsFixed(6))), b.height);
        }

        final (was, low) = look();
        for (final on in [true, false]) {
          reader.setFull(on);
          for (var i = 0; i < 18; i++) {
            await t.pump(const Duration(milliseconds: 16));
            expect(look().$1, was);
          }
          await t.pumpAndSettle();
          final (now, high) = look();
          expect(now, was);
          expect(high, on ? greaterThan(low + 20) : closeTo(low, 1.01));
        }
        expect(t.takeException(), isNull);
      });
    }
  }

  testWidgets('a tablet: the page keeps its shape and its border as the room opens', (t) async {
    wearing = await t.runAsync(() => OrnArt.load(ornTheme('m1443')!));
    await pumpApp(
      t,
      page: 3,
      size: const Size(1280, 800),
      source: PageSource((n) async => ByteData.sublistView(File('test/fixtures/${n.toString().padLeft(3, '0')}.mbn').readAsBytesSync())),
      more: {'iqra-ornament': 'm1443', 'iqra-wmark': ''},
    );
    await t.pumpAndSettle();
    final stand = t.widget<PageBorder>(find.byType(PageBorder).first).stand, was = t.getSize(border.first);
    t.state<ReaderScreenState>(find.byType(ReaderScreen)).setFull(true);
    var before = was;
    for (var i = 0; i < 18; i++) {
      await t.pump(const Duration(milliseconds: 16));
      final now = t.getSize(border.first);
      expect(t.widget<PageBorder>(find.byType(PageBorder).first).stand, same(stand));
      expect(now.width, greaterThanOrEqualTo(before.width));
      before = now;
    }
    expect(before.width / before.height, closeTo(was.width / was.height, .01));
  });
}

typedef BorderLook = ({Object stand, double left, double top});
