import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/mushaf/page_data.dart';
import 'package:mobin/mushaf/page_hits.dart';
import 'package:mobin/mushaf/page_layout.dart';

MushafPage fixture(int n) => MushafPage.parse(File('test/fixtures/${n.toString().padLeft(3, '0')}.mbn').readAsBytesSync());

void main() {
  // test/fixtures/hits-NNN.json: the bands the web app gave every word and ayah number of the page on a phone of
  // 390 x 844 (mobin.app, 18 Dec 2026), in the units of its drawing.
  for (final n in [1, 3]) {
    test('the bands that take a touch on page $n are the web app\'s', () {
      final web = jsonDecode(File('test/fixtures/hits-${n.toString().padLeft(3, '0')}.json').readAsStringSync()) as Map<String, dynamic>;
      final page = fixture(n), layout = PageLayout.fit(page, 376, 719), hits = PageHits.of(page, layout);
      final vb = (web['viewBox'] as String).split(' ').map(double.parse).toList();
      expect([layout.viewBox.left, layout.viewBox.top, layout.viewBox.width, layout.viewBox.height], [for (final v in vb) closeTo(v, .03)]);
      Rect of(List<dynamic> v) => Rect.fromLTRB(
        math.min(v[0] as num, v[2] as num).toDouble(),
        math.min(v[1] as num, v[3] as num).toDouble(),
        math.max(v[0] as num, v[2] as num).toDouble(),
        math.max(v[1] as num, v[3] as num).toDouble(),
      );
      void same(Rect mine, Rect theirs, String what) {
        for (final d in [mine.left - theirs.left, mine.top - theirs.top, mine.right - theirs.right, mine.bottom - theirs.bottom]) {
          expect(d.abs(), lessThan(.06), reason: '$what: $mine, the web app $theirs');
        }
      }

      final words = web['words'] as Map<String, dynamic>, marks = web['marks'] as Map<String, dynamic>;
      expect(hits.words.map((h) => h.word).toSet(), words.keys.toSet());
      expect(hits.marks.map((h) => h.ayah).toSet(), marks.keys.toSet());
      for (final h in hits.words) {
        same(h.rect, of(words[h.word] as List<dynamic>), 'the word ${h.word}');
      }
      for (final h in hits.marks) {
        same(h.rect, of(marks[h.ayah] as List<dynamic>), 'the number of ${h.ayah}');
      }
      final banners = web['banners'] as List<dynamic>;
      expect(hits.banners.length, banners.length);
      for (var i = 0; i < banners.length; i++) {
        same(hits.banners[i].rect, of((banners[i] as List<dynamic>).sublist(1)), 'the banner');
      }
    });
  }
}
