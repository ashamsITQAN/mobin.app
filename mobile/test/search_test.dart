// The search finds what the web app's finds. test/fixtures/search-cases.json is what the web app's own search() and
// searchPlaces() (public/index.html) answer for each of these, over the ayat kept with the tests.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/data/ayat.dart';

import 'support.dart';

void main() {
  final ayat = Ayat.parse(File('test/fixtures/search.json').readAsStringSync()), meta = fixtureMeta();
  final cases = jsonDecode(File('test/fixtures/search-cases.json').readAsStringSync()) as List;

  for (final c in cases) {
    test('«${c['q']}» finds what the web app finds', () {
      final found = ayat.search(c['q']);
      expect(found.fuzzy, c['fuzzy']);
      expect([
        for (final h in found.hits) [h.row.key, h.words],
      ], c['hits']);
      expect([
        for (final p in ayat.places(meta, c['q'])) {'title': p.title, 'sub': p.sub, 'page': p.page, 'ayah': p.ayah},
      ], c['places']);
      expect([
        for (final t in ayat.refs(meta, c['q'])) [t.surah, t.ayah, t.ok],
      ], c['refs']);
    });
  }

  // The whole mushaf, where the app's own file is at hand (tool/assets.sh puts it there, as on the build machine): for
  // each of these the web app's count, its first hits, and a sum over all of its hits.
  final whole = File('assets/data/search.json');
  test('over the whole mushaf, the search finds what the web app finds', skip: whole.existsSync() ? false : 'assets/data/search.json is not built here', () {
    final all = Ayat.parse(whole.readAsStringSync());
    int sum(String t) {
      var h = 0x811c9dc5;
      for (var i = 0; i < t.length; i++) {
        h = ((h ^ t.codeUnitAt(i)) * 0x01000193) & 0xFFFFFFFF;
      }
      return h;
    }

    for (final c in jsonDecode(File('test/fixtures/search-cases-full.json').readAsStringSync()) as List) {
      final found = all.search(c['q']),
          hits = [
            for (final h in found.hits) [h.row.key, h.words],
          ];
      expect(found.fuzzy, c['fuzzy'], reason: c['q']);
      expect(hits.length, c['count'], reason: c['q']);
      expect(hits.take(4).toList(), c['first'], reason: c['q']);
      expect(sum(jsonEncode(hits)), c['sum'], reason: c['q']);
      expect(
        [
          for (final p in all.places(meta, c['q'])) {'title': p.title, 'sub': p.sub, 'page': p.page, 'ayah': p.ayah},
        ],
        c['places'],
        reason: c['q'],
      );
      expect(
        [
          for (final t in all.refs(meta, c['q'])) [t.surah, t.ayah, t.ok],
        ],
        c['refs'],
        reason: c['q'],
      );
    }
  });

  test('the app reads its own file away from the screen\'s work, once, and keeps it', skip: whole.existsSync() ? false : 'assets/data/search.json is not built here', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final source = AyatSource(), loading = source.load();
    expect(source.load(), same(loading));
    final all = await loading;
    expect(all.rows.length, 6236);
    expect(source.ready, same(all));
    expect(all.search('ختم الله').hits.single.row.key, '2:7');
  });

  test('a written word is compared without its marks, and with the letters people mistype made one', () {
    expect(fold('ٱلرَّحْمَٰنِ'), 'الرحمن');
    expect(fold('أُولَٰئِكَ هُدًى مُؤْمِنُونَ شَيْءٍ رَحْمَةً إِيَّاكَ آمَنُوا'), 'اوليك هدي مومنون شي رحمه اياك امنوا');
  });

  test('two words are near when a letter or two differ', () {
    expect(near('مرض', 'مرظ', 1), true);
    expect(near('مرض', 'مرضا', 1), true);
    expect(near('مرض', 'رض', 1), true);
    expect(near('مرض', 'قرظ', 1), false);
    expect(near('العالمين', 'العلمين', 1), true);
    expect(near('المفلحون', 'المصلحين', 2), true);
    expect(near('المفلحون', 'الكافرون', 2), false);
    expect(near('المفلحون', 'المفلحين', 2), true);
    expect(near('كتاب', 'كتابهما', 2), false);
  });

  test('nothing is looked for until two letters are written', () {
    expect(ayat.search('ا').hits, isEmpty);
    expect(ayat.search('   ').hits, isEmpty);
    expect(ayat.places(meta, 'ا'), isEmpty);
  });
}
