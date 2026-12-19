// The following of a recitation is the web app's own, held to it here: every sitting of
// test/fixtures/follow-cases.jsonl.gz was followed by the web's code (tool/follow_cases.mjs runs the functions of
// public/index.html as they are), and the Dart port must reach the same place and the same whole state after every
// event: the same words shown, the same things said, the same takes ended.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/recite/follow.dart';

import 'follow_support.dart';

void main() {
  final data = FollowData.read();
  final cases = [
    for (final l in const LineSplitter().convert(utf8.decode(gzip.decode(File('test/fixtures/follow-cases.jsonl.gz').readAsBytesSync()))))
      if (l.isNotEmpty) jsonDecode(l) as Map<String, dynamic>,
  ];

  test('the made-up units of the fixture are those the cases were made with', () {
    expect(data.rows.length, greaterThan(500));
    expect(unitsOf(data.rows.first.words).wordCount, data.rows.first.words.length);
  });

  test('every sitting is followed as the web follows it (${cases.length} sittings)', () {
    var events = 0;
    for (final c in cases) {
      final set = c['set'] as Map<String, dynamic>, host = TestHost(data), f = Follow(host);
      host.follow = f;
      f.index(data.rows, data.units, blank: 0, wordBar: 1);
      f
        ..strict = set['strict'] == true
        ..hide = set['hide'] != false
        ..hints = set['hint'] != false
        ..feedback = set['fb'] != false;
      host.two = set['two'] == true;
      host.turn((set['page'] as int?) ?? 1);
      f.begin();
      f.sitting();
      if (set['imam'] == true) f.setImam(true);
      var tokens = <int>[];
      final ev = c['ev'] as List, out = c['out'] as List;
      for (var i = 0; i < ev.length; i++) {
        final e = ev[i] as List;
        switch (e[0] as String) {
          case 'take':
            f.newTake('c');
            tokens = [];
          case 'c':
            tokens = [...tokens.take(e[1] as int), ...(e[2] as List).cast<int>()];
            f.heard(tokens, e[3] as int, e[4] == 1);
          case 'cut':
            final judge = f.cutNow((e[1] as num).toDouble(), e[2] == 1);
            if (judge != null) f.endTake(judge);
          case 'end':
            f.endTake(e[1] == 1);
          case 'clock':
            host.clock += e[1] as num;
          case 'hint':
            f.hint();
          case 'imam':
            f.setImam(e[1] == 1);
          case 'jump':
            f.jump();
          case 'page':
            host.turn(e[1] as int);
          case 'strict':
            f.strict = e[1] == 1;
        }
        final line = stateLine(f, host), want = out[i] as List;
        if (hashOf(line) != want[0]) {
          fail(
            '«${c['name']}», event $i ${jsonEncode(e).length > 120 ? e[0] : jsonEncode(e)}: the web reached ${want[1]}; here:\n$line\n(the web\'s line: SHOW="${c['name']}:$i" node tool/follow_cases.mjs)',
          );
        }
        events++;
      }
    }
    expect(events, greaterThan(5000));
  });
}
