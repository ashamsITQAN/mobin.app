// The usage counts (lib/data/stats.dart): what is counted, that it carries nothing of the reader, and that nothing is lost
// when it does not arrive.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobin/data/mine.dart';
import 'package:mobin/data/place.dart';
import 'package:mobin/data/stats.dart';
import 'package:mobin/data/store.dart';
import 'package:mobin/mushaf/reader_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

void main() {
  late DateTime now;
  late List<Map<String, dynamic>> sent;
  late bool up;
  late Stats s;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    now = DateTime(2026, 12, 31, 10);
    sent = [];
    up = true;
    s = Stats(
      await Store.open(),
      MockClient((r) async {
        if (!up) return http.Response('', 500);
        expect(r.headers['Origin'], 'https://mobin.app');
        sent.add(jsonDecode(r.body) as Map<String, dynamic>);
        return http.Response('{"ok":true}', 200);
      }),
      letters: () async => [10, 20, 30],
      system: 'ios',
      now: () => now,
    );
  });
  const sums = {5: (letters: 80, ayat: 3), 6: (letters: 160, ayat: 4)}; // (10 seconds and 20)
  void watch(int seconds, List<int> pages) {
    for (var i = 0; i < seconds; i++) {
      now = now.add(const Duration(seconds: 1));
      s.second(pages, sums);
    }
  }

  test('the first of the day says the device and its system once; then only what is new', () async {
    s.shown();
    await s.flush();
    expect(sent.single, {
      'd': '2026-12-31',
      'n': 1,
      'o': 1,
      'p': 0,
      's': 0,
      'rs': 0,
      'rm': 0,
      'l': 0,
      'e': {'ios': 1},
    });
    await s.flush();
    expect(sent, hasLength(1));
    s.viewed('tafsir-muyassar');
    await s.session(60, {0, 2});
    now = now.add(const Duration(seconds: 90));
    await s.hidden();
    expect(sent.last, {
      'd': '2026-12-31',
      'n': 0,
      'o': 0,
      'p': 0,
      's': 90,
      'rs': 1,
      'rm': 60,
      'l': 40,
      'e': {'cv': 1, 'c.tafsir-muyassar': 1, 'at': 2},
    });
  });

  test('what does not arrive is sent the next time, a day older than yesterday is let go', () async {
    up = false;
    s.shown();
    s.ev('tg');
    await s.flush();
    now = now.add(const Duration(days: 1));
    s.ev('nt');
    up = true;
    await s.flush();
    expect(sent, hasLength(2));
    expect((sent[0]['d'], sent[0]['n'], sent[0]['o']), ('2026-12-31', 1, 1));
    expect(sent[0]['e'], {'tg': 1, 'ios': 1});
    expect((sent[1]['d'], sent[1]['n']), ('2027-01-01', 1));
    expect(sent[1]['e'], {'nt': 1, 'ios': 1});
    up = false;
    s.ev('nt');
    await s.flush();
    now = now.add(const Duration(days: 3));
    up = true;
    sent.clear();
    await s.flush();
    expect([for (final x in sent) x['d']], ['2027-01-04']);
  });

  test('a page is read when it had its letters\' time and is turned from; once a day; not a screen left alone', () async {
    s.shown();
    watch(9, [5]);
    s.read();
    await s.flush();
    expect(sent.every((x) => x['p'] == 0), isTrue);
    watch(1, [5]);
    s.read();
    s.read();
    await s.flush();
    expect(sent.last['p'], 1);
    expect(sent.last['e'], containsPair('pl', 80));
    expect(sent.last['e'], containsPair('ar', 3));
    // two pages side by side need the time of both together
    watch(29, [5, 6]);
    s.read();
    watch(1, [5, 6]);
    s.read();
    await s.flush();
    expect(sent.last['p'], 1); // (5 is read already)
    now = now.add(const Duration(days: 1));
    s.touched();
    watch(400, [6]);
    s.read(); // five minutes with no touch took its time back
    await s.flush();
    expect(sent.last['p'], 0);
  });

  test('back after a while is the app opened anew; a moment away is not', () async {
    s.shown();
    await s.hidden();
    now = now.add(const Duration(minutes: 5));
    s.shown();
    await s.hidden();
    now = now.add(const Duration(minutes: 31));
    s.shown();
    await s.flush();
    expect(sent.fold<num>(0, (n, x) => n + (x['o'] as num)), 2);
  });

  test('only the counts agreed on are kept', () async {
    s.ev('name');
    s.ev('c.تفسير');
    await s.flush();
    expect(sent.single['e'], {'ios': 1});
  });

  test('every page\'s letters and ayat', () async {
    final m = await pageSums(wholeAyat());
    expect(m![1]!.ayat, 7);
    expect(m.length, 604);
  });

  testWidgets('in the app: a page that had its time is read when it is turned from, not one under a window; a content is named', (tester) async {
    await loadFonts();
    final t0 = tester.binding.clock.now();
    s = Stats(s.store, s.web, letters: s.letters, system: 'ios', now: () => DateTime(2026, 12, 31, 10).add(tester.binding.clock.now().difference(t0)));
    stats = s;
    addTearDown(() => stats = null);
    num sum(String k, String part) => sent.fold<num>(0, (n, x) => n + ((part == 'e' ? (x['e'] as Map)[k] : x[k]) as num? ?? 0));
    await pumpApp(tester, page: 3, ayat: wholeAyat());
    final reader = tester.state<ReaderScreenState>(find.byType(ReaderScreen));
    Future<void> pass(int seconds) async {
      for (var i = 0; i < seconds; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
        await tester.pump(const Duration(seconds: 1));
      }
    }

    await pass(10);
    reader.openAbout();
    await pass(150);
    reader.closeAbout();
    unawaited(reader.go(1));
    await pass(3);
    await s.flush();
    expect((sum('o', 'k'), sum('p', 'k')), (1, 0)); // (the window stood over the page)
    unawaited(reader.go(-1));
    await tester.tapAt(const Offset(195, 400)); // (the reader is there)
    await pass(150);
    unawaited(reader.go(1));
    await pass(3);
    await s.flush();
    expect(sum('p', 'k'), 1);
    expect(sum('ar', 'e'), greaterThan(5));
    expect(sum('cv', 'e'), 0);
    reader.open(const Place(page: 4, surah: 2, ayah: '2:17'), Level.ayah);
    await pass(3);
    await s.flush();
    expect(sum('cv', 'e'), 1);
    expect(sent.any((x) => (x['e'] as Map).keys.any((k) => '$k'.startsWith('c.'))), isTrue);
    await tester.pumpWidget(const SizedBox());
  });

  test('khatmas completed, by kind: a plan at its end, and the counts kept without a plan', () async {
    stats = s;
    addTearDown(() => stats = null);
    final mine = Mine(await Store.open());
    Map<String, dynamic> plan(String k) => {'id': k, 'kind': k, 'start': 0, 'segs': [[0, 1], [2, 3]], 'done': <String, dynamic>{}, 'n': 0};
    for (final k in ['read', 'listen', 'hifz', 'rev', 'voice', 'mem']) {
      final p = plan(k);
      mine.planMark(p, 0, true);
      mine.planMark(p, 1, true);
    }
    mine.listened([0, 1, 2], 4);
    mine.listened([3], 4);
    mine.session(t0: 1, seconds: 1, kind: 'r', ayat: {0, 1, 2, 3}, total: 4);
    mine.session(t0: 2, seconds: 1, kind: 'h', ayat: {0, 1, 2}, total: 4);
    mine.session(t0: 3, seconds: 1, kind: 'h', ayat: {3}, total: 4); // (from memory: not also as read aloud)
    await s.flush();
    expect(sent.single['e'], {'ios': 1, 'kr': 1, 'kl': 2, 'kh': 2, 'kv': 1, 'ko': 2, 'km': 1});
  });
}
