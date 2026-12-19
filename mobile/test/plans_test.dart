// The plans' and goals' reckoning, held to the web app's own answers (test/fixtures/plans.json, made by running the web
// app's planSegs, planClip, planBack, planName and segText on mobin.app, 18 Dec 2026).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/data/plans.dart';

import 'support.dart';

void main() {
  final web = jsonDecode(File('test/fixtures/plans.json').readAsStringSync()) as Map<String, dynamic>;
  final m = Mushaf.of(fixtureMeta());
  List<List<int>> segs(Object? j) => [for (final s in j as List) [(s[0] as num).toInt(), (s[1] as num).toInt()]];

  test('the mushaf counted ayah by ayah', () {
    expect(m.total, web['total']);
    expect(m.gOf('2:1'), 7);
    expect(m.gKey(7), (2, 1));
    expect(m.gPage(0), 1);
    expect(m.gPage(6235), 604);
  });

  test('the divisions of every template and amount are the web app\'s', () {
    for (final t in ['week', 'ten', 'month']) {
      expect(planSegs(m, t, 0, 'page'), segs(web['segs'][t]), reason: t);
    }
    for (final d in [1, 3, 15, 29, 100, 604]) {
      expect(planSegs(m, 'custom', d, 'page'), segs(web['segs']['custom$d']), reason: 'custom $d');
    }
    for (final u in ['page', 'rub', 'rub2', 'hizb', 'juz']) {
      expect(planSegs(m, 'unit', 0, u), segs(web['segs']['unit-$u']), reason: u);
    }
  });

  test('revision cut to the part held by heart, and memorising from the end', () {
    for (final c in web['clip'] as List) {
      final range = [(c['range'][0] as num).toInt(), (c['range'][1] as num).toInt()];
      expect(planClip(planSegs(m, 'unit', 0, 'hizb'), range), segs(c['hizb']));
      expect(planClip(planSegs(m, 'unit', 0, 'page'), range), segs(c['page']));
    }
    for (final u in ['page', 'rub', 'rub2']) {
      expect(planBack(m, planSegs(m, 'unit', 0, u)), segs(web['back'][u]), reason: u);
    }
  });

  test('the plans\' names and a wird\'s words', () {
    final pls = <Map<String, dynamic>>[
      {'tpl': 'week'},
      {'tpl': 'ten'},
      {'tpl': 'month'},
      {'tpl': 'custom', 'segs': List.filled(15, const [0, 0])},
      {'tpl': 'custom', 'segs': List.filled(2, const [0, 0])},
      {'tpl': 'custom', 'segs': List.filled(11, const [0, 0])},
      {'tpl': 'unit', 'unit': 'rub2', 'every': 2, 'kind': 'hifz'},
      {
        'tpl': 'unit',
        'unit': 'hizb',
        'every': 7,
        'kind': 'rev',
        'range': [5672, 6235],
      },
      {'tpl': 'unit', 'unit': 'page', 'kind': 'mem', 'dir': 'end'},
      {'tpl': 'unit', 'unit': 'rub', 'kind': 'mem'},
    ];
    expect([for (final pl in pls) planName(m, pl)], web['names']);
    expect([
      for (final s in const [
        [0, 147],
        [5672, 6235],
        [6000, 6235],
        [293, 293],
      ])
        m.segText(s),
    ], web['seg']);
  });

  test('where a plan stands, and the goals of a day and a week (the week begins on Saturday)', () {
    final start = DateTime(2026, 12, 16).millisecondsSinceEpoch, now = DateTime(2026, 12, 18, 21).millisecondsSinceEpoch;
    final pl = <String, dynamic>{
      'start': start,
      'segs': List.filled(7, const [0, 0]),
      'done': {'0': start + 5},
    };
    expect(planCur(pl), 1);
    expect(planStatus(pl, now), (2, 'متأخر ١ وردًا عن الجدول'));
    pl['done'] = {'0': 1, '1': 1};
    expect(planStatus(pl, now).$2, 'ورد اليوم');
    pl['done'] = {'0': 1, '1': 1, '2': 1};
    expect(planStatus(pl, now).$2, 'متقدّم على الجدول');
    pl['every'] = 2;
    pl['done'] = {'0': 1};
    expect(planStatus(pl, now).$2, 'ورد اليوم');
    expect(planStatus(pl, DateTime(2026, 12, 19, 9).millisecondsSinceEpoch).$2, 'الورد الحالي');
    expect(DateTime.fromMillisecondsSinceEpoch(periodStart('week', now)), DateTime(2026, 12, 12)); // a Saturday
    expect(DateTime.fromMillisecondsSinceEpoch(periodStart('week', DateTime(2026, 12, 12, 8).millisecondsSinceEpoch)), DateTime(2026, 12, 12));
    expect(DateTime.fromMillisecondsSinceEpoch(periodStart('month', now)), DateTime(2026, 12));
    final act = <String, dynamic>{
      's': {
        '1': {
          't': now - 3600000,
          'k': 'r',
          'r': [
            [7, 19],
          ],
        },
        '2': {
          't': now - 7200000,
          'k': 'h',
          'r': [
            [0, 6],
          ],
        },
        '3': {
          't': DateTime(2026, 12, 11).millisecondsSinceEpoch,
          'k': 'h',
          'r': [
            [0, 50],
          ],
        },
      },
      'gd': {'g2': now - 1000},
    };
    expect(goalState({'kind': 'read', 'n': 20, 'per': 'day'}, act, now), (false, 13, 20));
    expect(goalState({'kind': 'hifz', 'n': 100, 'per': 'week'}, act, now), (false, 7, 100));
    expect(goalState({'id': 'g2', 'kind': 'task', 'per': 'day'}, act, now), (true, 1, 1));
    expect(goalTitle({'kind': 'read', 'n': 20}), 'تلاوة بالنظر: ٢٠ آية');
    expect(goalTitle({'kind': 'hifz', 'n': 5, 'title': 'حفظ'}), 'حفظ: ٥ آيات');
  });
}
