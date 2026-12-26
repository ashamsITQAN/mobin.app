// The method of a memorising session (lib/audio/tikrar.dart) held to the web app's own component, public/tikrar.js:
// 150 sessions it ran (test/fixtures/tikrar-cases.jsonl, made by tool/tikrar_cases.mjs), each with its plan, its
// length, and a run of reports with what the component answered to each.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/audio/tikrar.dart';

void main() {
  final cases = [for (final l in File('test/fixtures/tikrar-cases.jsonl').readAsLinesSync()) jsonDecode(l) as Map<String, dynamic>];
  TikrarOptions options(Map<String, dynamic> o) => TikrarOptions(
    talqin: o['talqin'] as int,
    wasl: o['wasl'] as int,
    sard: o['sard'] as int,
    kind: TikrarKind.values.byName(o['kind'] as String),
    listen: o['mode'] == 'listen',
    gap: o['gap'] == 'manual' ? null : o['gap'] as num,
    speed: o['speed'] as num,
  );
  List<TikrarUnit> units(Map<String, dynamic> c) => [for (final u in c['units'] as List) TikrarUnit((u as List)[0] as num, u[1] as num)];

  test('the cases are the web app\'s component\'s of today', () {
    expect(cases, hasLength(150));
    expect(File('../public/tikrar.js').readAsStringSync(), contains('export const VERSION = "2.1.0";'));
  });

  test('the plan and its length are the component\'s, in every case', () {
    for (final (i, c) in cases.indexed) {
      final o = options(c['options'] as Map<String, dynamic>), steps = tikrarPlan(units(c), o);
      expect(planText(steps), c['plan'], reason: 'case $i');
      expect(remainingMs(steps, o), c['total'], reason: 'case $i');
    }
  });

  test('a session answers every report as the component does', () {
    var reports = 0;
    final seen = <String>{};
    for (final (i, c) in cases.indexed) {
      final s = TikrarSession(units(c), options(c['options'] as Map<String, dynamic>));
      for (final (j, r) in (c['run'] as List).indexed) {
        final [what, arg, said, step, rep, phase, left] = r as List;
        final a = switch (what as String) {
          'start' => s.start(),
          'ended' => s.ended(),
          'resume' => s.resume(),
          'next' => s.next(),
          'previous' => s.previous(),
          'restart' => s.restart(),
          _ => s.goTo(arg as int),
        };
        expect((a?.toString() ?? 'none', s.step, s.rep, s.phase, s.remaining), (said, step, rep, phase, left), reason: 'case $i, report $j ($what)');
        reports++;
        seen.add((said as String).split(':').first);
      }
    }
    expect(reports, greaterThan(4000));
    expect(seen, {'play', 'wait', 'await', 'done', 'none'}); // (every kind of answer was met)
  });

  test('the passage being recited at a moment is found as the component finds it', () {
    for (final (i, c) in cases.indexed) {
      for (final w in c['where'] as List) {
        expect(locate(units(c), (w as List)[0] as num), w[1], reason: 'case $i at ${w[0]}');
      }
    }
  });

  test('the method in a small example: three ayat, each alone, each joined to the first, then all', () {
    const u = [TikrarUnit(0, 1000), TikrarUnit(1000, 3000), TikrarUnit(3000, 6000)];
    expect(
      planText(tikrarPlan(u, const TikrarOptions(talqin: 2, wasl: 1, sard: 1))),
      'talqin:0-0x2@0-1000;talqin:1-1x2@1000-3000;wasl:0-1x1@0-3000;talqin:2-2x2@3000-6000;wasl:0-2x1@0-6000;sard:0-2x1@0-6000',
    );
    expect(planText(tikrarPlan(u, const TikrarOptions(talqin: 1, wasl: 1, sard: 1, kind: TikrarKind.plain))), 'talqin:0-0x1@0-1000;talqin:1-1x1@1000-3000;talqin:2-2x1@3000-6000');
    // a pause as long as the hearing, at one and a half times the speed
    const o = TikrarOptions(talqin: 1, wasl: 0, sard: 0, speed: 1.5);
    expect((heardMs(0, 1000, o), gapMs(0, 1000, o)), (667, 667));
    expect(gapMs(0, 1000, const TikrarOptions(gap: null)), 0);
  });
}
