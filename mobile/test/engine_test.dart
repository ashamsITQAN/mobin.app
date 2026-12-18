// The gate of the feedback engine (lib/recite/engine.dart): on every published case that carries heads, every number
// must match within the file's tolerance and every flag exactly, at every set the case carries. The vectors are
// Quran Lab's, the same files the web app's engine is held to (tests/engine.test.js). A failure is a fault in the
// engine, never in the vectors.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/recite/engine.dart';

Head head(Map<String, dynamic> h) => Head(h['frames'] as int, h['classes'] as int, Float32List.sublistView(Uint8List.fromList(base64Decode(h['float32le_base64'] as String))));

void main() {
  const dir = '../tests/fixtures/engine-vectors';
  final index = jsonDecode(File('$dir/index.json').readAsStringSync()) as Map<String, dynamic>;
  Map<String, dynamic> read(Map<String, dynamic> f) => jsonDecode(File('$dir/${f['calibration_sha256']}.json').readAsStringSync()) as Map<String, dynamic>;

  for (final f in (index['files'] as List).cast<Map<String, dynamic>>()) {
    test('the vectors of model ${f['model_id']} (${f['version']})', () {
      final file = read(f), tol = file['tolerance'] as Map<String, dynamic>, cases = (file['cases'] as List).cast<Map<String, dynamic>>(), byId = {for (final c in cases) c['id']: c};
      final presets = file['presets'] as Map<String, dynamic>, siteSets = (presets['sites'] as List).cast<String>(), lengthSets = (presets['lengthening'] as List).cast<String>();
      final fails = <String>[];
      var checked = 0, numbers = 0;
      void near(String id, String what, double? got, Object? want, num t) {
        numbers++;
        final w = (want as num?)?.toDouble();
        if (w == null || got == null) {
          if (w != got) fails.add('$id: $what: got $got, want $want');
        } else if (!((got - w).abs() <= t)) {
          fails.add('$id: $what: got $got, want $want');
        }
      }

      void same(String id, String what, Object? got, Object? want) {
        if (jsonEncode(got) != jsonEncode(want)) fails.add('$id: $what: got ${jsonEncode(got)}, want ${jsonEncode(want)}');
      }

      for (final c in cases) {
        final src = c['heads'] != null ? c : (c['heads_from'] != null ? byId[c['heads_from']] : null);
        if (src == null || src['heads'] == null) continue;
        final cal = jsonDecode(file['calibration'] as String) as Map<String, dynamic>;
        ((c['calibration_changes'] as Map<String, dynamic>?) ?? const {}).forEach((path, v) {
          final ks = path.split('.');
          dynamic o = cal;
          for (final k in ks.sublist(0, ks.length - 1)) {
            o = o[k];
          }
          o[ks.last] = v;
        });
        final input = c['input'] as Map<String, dynamic>;
        final r = runEngine(
          heads: {for (final e in (src['heads'] as Map<String, dynamic>).entries) e.key: head(e.value as Map<String, dynamic>)},
          calibration: cal,
          context: c['context'] as String,
          units: (input['units'] as List).cast<int>(),
          words: (input['words'] as List).cast<int>(),
          lengthening: ((input['lengthening'] as List?) ?? const []).cast<Map<String, dynamic>>(),
          geminate: ((input['geminate'] as List?) ?? const []).cast<int>(),
          sets: siteSets,
          lengthSets: lengthSets,
          optIn: ((c['opt_in'] as List?) ?? const []).cast<String>(),
        );
        checked++;
        final id = c['id'] as String;
        same(id, 'path', r.path, c['path']);
        same(id, 'path_word', r.pathWord, c['path_word']);
        same(id, 'spans', r.spans, c['spans']);
        final sites = (c['sites'] as List).cast<Map<String, dynamic>>();
        if (r.sites.length != sites.length) fails.add('$id: sites: ${r.sites.length} for ${sites.length}');
        for (final (k, w) in sites.indexed) {
          if (k >= r.sites.length) break;
          final g = r.sites[k], wc = w['classes'] as Map<String, dynamic>;
          same(id, 'site ${w['i']} window', [g.i, g.window, g.word], [w['i'], w['window'], w['word']]);
          same(id, 'site ${w['i']} classes', g.classes.keys.toList()..sort(), wc.keys.toList()..sort());
          wc.forEach((cls, x) {
            final y = g.classes[cls];
            if (y == null) return;
            same(id, 'site ${w['i']} $cls alternative', y.alternative, x['alternative']);
            near(id, 'site ${w['i']} $cls llr_log_probs', y.llrLogProbs, x['llr_log_probs'], tol['llr'] as num);
            near(id, 'site ${w['i']} $cls llr_inter1', y.llrInter1, x['llr_inter1'], tol['llr'] as num);
            near(id, 'site ${w['i']} $cls fused', y.fused, x['fused'], tol['llr'] as num);
          });
          same(id, 'site ${w['i']} flagged', {
            for (final e in g.flagged.entries) e.key: {'classes': e.value.classes, 'site_class': e.value.siteClass},
          }, w['flagged']);
        }
        same(id, 'must_flag', {
          for (final set in siteSets)
            set: [
              for (final s in r.sites)
                if (s.flagged[set]!.siteClass != null) [s.i, s.flagged[set]!.siteClass],
            ],
        }, c['must_flag']);
        final cw = ((c['words'] as List?) ?? const []).cast<Map<String, dynamic>>();
        if (r.words.length != cw.length) fails.add('$id: words: ${r.words.length} for ${cw.length}');
        for (final (k, w) in cw.indexed) {
          if (k >= r.words.length) break;
          final g = r.words[k];
          near(id, 'word ${w['word']} fused', g.fused, w['fused'], tol['llr'] as num);
          same(id, 'word ${w['word']} class', g.cls, w['class']);
          same(id, 'word ${w['word']} flagged', g.flagged, w['flagged']);
        }
        final madd = c['madd'] as Map<String, dynamic>, items = (madd['items'] as List).cast<Map<String, dynamic>>();
        near(id, 'short vowel median', r.shortVowelMedian, madd['short_vowel_median_frames'], tol['ratio'] as num);
        same(
          id,
          'madd items',
          [
            for (final x in r.madd) [x.i, x.cls, x.scoring, x.aaredAtStop, x.count, x.flagged],
          ],
          [
            for (final x in items) [x['i'], x['class'], x['scoring'], x['aared_at_stop'], x['count'], x['flagged']],
          ],
        );
        for (final (k, w) in items.indexed) {
          if (k < r.madd.length) near(id, 'madd ${w['i']} ratio', r.madd[k].ratio, w['ratio'], tol['ratio'] as num);
        }
        final qal = (c['qalqalah'] as List).cast<Map<String, dynamic>>(), gem = (c['gemination'] as List).cast<Map<String, dynamic>>();
        same(
          id,
          'qalqalah',
          [
            for (final x in r.qalqalah) [x.i, x.flagged],
          ],
          [
            for (final x in qal) [x['i'], x['flagged']],
          ],
        );
        for (final (k, w) in qal.indexed) {
          if (k < r.qalqalah.length) near(id, 'qalqalah ${w['i']}', r.qalqalah[k].p, w['p_burst'], tol['probability'] as num);
        }
        same(
          id,
          'gemination',
          [
            for (final x in r.gemination) [x.i, x.flagged],
          ],
          [
            for (final x in gem) [x['i'], x['flagged']],
          ],
        );
        for (final (k, w) in gem.indexed) {
          if (k < r.gemination.length) near(id, 'gemination ${w['i']}', r.gemination[k].p, w['p_held'], tol['probability'] as num);
        }
      }
      // ignore: avoid_print
      print('engine vectors ${f['model_id']}: $checked cases, $numbers numbers compared, ${fails.length} mismatches');
      expect(checked, greaterThan(0));
      expect(fails.take(40).toList(), isEmpty);
    });
  }

  test('the windowed likelihood is the full forward\'s on changed paths', () {
    final file = read((index['files'] as List).first as Map<String, dynamic>), c = (file['cases'] as List).cast<Map<String, dynamic>>().firstWhere((x) => x['heads'] != null);
    final h = head((c['heads'] as Map<String, dynamic>)['log_probs'] as Map<String, dynamic>),
        values = Float64List.fromList(h.values),
        p = (c['path'] as List).cast<int>(),
        lat = lattice(values, h.frames, h.classes, p);
    for (final (i, k) in [(0, 2), (3, 1), (p.length - 1, 1), (5, 2)]) {
      for (final alt in alternatives(p.sublist(i, i + k))) {
        final changed = [...p.sublist(0, i), ...alt.w, ...p.sublist(i + k)];
        final full = lattice(values, h.frames, h.classes, changed).ll, win = llAlt(values, h.frames, h.classes, p, lat, i, k, alt.w);
        expect((full - win).abs() < 1e-8, isTrue, reason: 'at $i+$k ${alt.w}: full $full, windowed $win');
      }
    }
  });
}
