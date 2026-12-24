// What test/follow_test.dart needs to stand where the web page stands in tool/follow_cases.mjs: the made-up units of
// the written words, the pages and their lines, and the whole state of the following as one line. Every rule here is
// the tool's, line for line: the two must write the same line for the same state.
import 'dart:convert';
import 'dart:io';

import 'package:mobin/data/ayat.dart';
import 'package:mobin/recite/follow.dart';

const _letters = 'ءبتثجحخدذرزسشصضطظعغفقكلمنهوي';

/// Made-up units from the written words (NOT the model's: the following only compares units).
AyahUnits unitsOf(List<String> words) {
  final units = <int>[], wordsOf = <int>[];
  var w = 0;
  void push(int id) {
    units.add(id);
    wordsOf.add(w);
  }

  final noon = 2 + _letters.indexOf('ن');
  for (var wi = 0; wi < words.length; wi++) {
    if (wi > 0) {
      units.add(1);
      wordsOf.add(w - 1);
    }
    final cs = words[wi].runes.toList(), marked = cs.any((c) => (c >= 0x64b && c <= 0x652) || c == 0x670), n0 = units.length;
    for (var i = 0; i < cs.length; i++) {
      var c = cs[i];
      final next = i + 1 < cs.length ? cs[i + 1] : 0, last = units.length > n0 ? units.last : 0, vowelNext = next >= 0x64b && next <= 0x650;
      if (c == 0x623 || c == 0x625 || c == 0x624 || c == 0x626) c = 0x621;
      if (c == 0x629) c = 0x62a;
      if (!marked) {
        final k = _letters.indexOf(String.fromCharCode(c == 0x627 || c == 0x649 ? 0x621 : c));
        if (k < 0) continue;
        if (units.length > n0) {
          units.add(1);
          wordsOf.add(w);
          w += 1;
        }
        push(2 + k);
        push(34);
      } else if (c == 0x64e) {
        push(31);
      } else if (c == 0x650) {
        push(32);
      } else if (c == 0x64f) {
        push(33);
      } else if (c == 0x64b) {
        push(31);
        push(noon);
      } else if (c == 0x64d) {
        push(32);
        push(noon);
      } else if (c == 0x64c) {
        push(33);
        push(noon);
      } else if (c == 0x670 || c == 0x627 || c == 0x649) {
        if (last == 31) {
          units[units.length - 1] = 34;
        } else if (c == 0x670) {
          push(34);
        }
      } else if (c == 0x622) {
        push(2);
        push(34);
      } else if (c == 0x648 && last == 33 && !vowelNext) {
        units[units.length - 1] = 36;
      } else if (c == 0x64a && last == 32 && !vowelNext) {
        units[units.length - 1] = 35;
      } else {
        final k = _letters.indexOf(String.fromCharCode(c));
        if (k >= 0) push(2 + k);
      }
    }
    if (units.length == n0) push(2);
    w += 1;
  }
  return AyahUnits(units, wordsOf, w);
}

/// The ayat the cases are read from, and the names of their surahs.
class FollowData {
  FollowData(this.rows, this.names) {
    for (final r in rows) {
      for (var i = 0; i < r.words.length; i++) {
        final k = '${r.key}:${i + 1}';
        pageOf[k] = r.page;
        (pageWords[r.page] ??= []).add(k);
      }
    }
  }
  factory FollowData.read() {
    final j = jsonDecode(File('test/fixtures/follow-rows.json').readAsStringSync()) as Map<String, dynamic>;
    return FollowData(
      [for (final r in j['rows'] as List) AyahRow(r[0], r[1], r[2], List<String>.from(r[3]))],
      {for (final e in (j['names'] as Map<String, dynamic>).entries) int.parse(e.key): e.value as String},
    );
  }
  final List<AyahRow> rows;
  final Map<int, String> names;
  final pageOf = <String, int>{};
  final pageWords = <int, List<String>>{};
  late final units = [for (final r in rows) unitsOf(r.words)];
}

/// The page stood in for: nine words to a line, one page in sight or two.
class TestHost implements FollowHost {
  TestHost(this.data);
  final FollowData data;
  late Follow follow;
  final log = <String>[];
  double clock = 1000;
  var shown = [1];
  bool two = false;
  @override
  int page = 1;
  @override
  List<int> get pages => shown;
  @override
  double get now => clock;

  void turn(int p) {
    page = p;
    shown = two ? [p - ((p - 1) % 2), p - ((p - 1) % 2) + 1] : [p];
  }

  @override
  bool inSight(String word) => data.pageOf.containsKey(word) && shown.contains(data.pageOf[word]);

  @override
  String? lineStart(String word, int up) {
    if (!inSight(word)) return null;
    final firsts = <String>[];
    var at = -1;
    for (final p in shown) {
      final ws = data.pageWords[p] ?? const <String>[];
      for (var i = 0; i < ws.length; i += 9) {
        if (p == data.pageOf[word] && ws.indexOf(word) ~/ 9 == i ~/ 9) at = firsts.length;
        firsts.add(ws[i]);
      }
    }
    return at < 0 ? null : firsts[at - up < 0 ? 0 : at - up];
  }

  @override
  String surahName(int surah) => 'سورة ${data.names[surah]}';
  @override
  void say(String text) => log.add('say:$text');
  @override
  void paint(bool move) {
    log.add(move ? 'p1' : 'p0');
    final k = follow.now;
    if (!move || k.isEmpty || inSight(k)) return;
    final row = data.rows[follow.ix[k.substring(0, k.lastIndexOf(':'))]!];
    turn(!shown.contains(row.page) ? row.page : (shown.fold(page, (a, b) => a > b ? a : b) + 1).clamp(1, 604));
  }

  @override
  void bar() {}
  @override
  void shake() => log.add('shake');
  @override
  void hint(List<String> words, int ms) => log.add('hint:${words.join(',')}:$ms');
  @override
  void recited(int surah, int from, int to) => log.add('rec:$surah:$from:$to');
}

String _n(Object? v) => v == null ? '-' : '$v';
String _b(bool v) => v ? '1' : '0';

/// The whole state as one line; what was said and painted since the last line goes with it.
String stateLine(Follow f, TestHost h) {
  final a = f.away, e = f.edge, o = f.open, t = f.take;
  final out = [
    _n(f.pos), _n(f.from), f.now, _n(f.heardFrom), '${f.seen}', '${f.cut}', '${f.bad}', '${f.walked}', '${f.notes}', '${f.hinted}', _n(f.g1), _n(f.g2), //
    _b(f.awayBar), _b(f.jumpHidden), _b(f.imam), _b(f.hide),
    a == null ? '-' : [a.cut, a.hit == null ? '-' : '${a.hit!.from}>${a.hit!.pos}', _b(a.shown), _b(a.hold), _n(a.heldAt), a.cand == null ? '-' : '${a.cand!.from}>${a.cand!.pos}'].join(','),
    e == null ? '-' : [e.pos, e.h, _b(e.said), _b(e.no), _n(e.skip)].join(','),
    o == null ? '-' : [_n(o.ist), _n(o.bsm), _b(o.done), _b(o.said)].join(','),
    f.miss == null ? '-' : f.miss!.join(','),
    f.fat == null ? '-' : [f.fat!.cut, f.fat!.end, f.fat!.rest, f.fat!.runs ? 1 : 0].join(','),
    [for (final d in f.done.entries) '${d.key}=${d.value[0]}-${d.value[1]}'].join(' '), f.skipW.join(' '), f.full.join(' '), f.gs.join(' '),
    t == null ? '-' : [_n(t.startPos), _n(t.endPos), _n(t.low), _b(t.away), _b(t.extra), _b(t.back), _b(t.judge), _b(t.ended)].join(','),
    '${h.page}', h.log.join('¦'),
  ].join('|');
  h.log.clear();
  return out;
}

int hashOf(String s) {
  var h = 2166136261;
  for (final c in s.codeUnits) {
    h ^= c;
    h = (h * 16777619) & 0xFFFFFFFF;
  }
  return h;
}
