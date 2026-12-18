// The recitations as the web app finds them (lib/audio/recitations.dart): the site's list of reciters in the web
// app's order and words, a surah's file with its ayat's moments, and the words' and stops' moments.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/audio/recitations.dart';
import 'package:mobin/data/content.dart';
import 'package:mobin/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

// The order a browser gives the site's list of 18 Dec 2026 (the web app's loadReciters(), run under Node).
const webOrder = [
  '35', '40', '123', '193', '182', '11', '36', '13', '41', '125', '14', '130', '42', '43', '192', '44', '129', '197', '136', '128', //
  '45', '37', '124', '181', '16', '190', '131', '132', '134', '133', '126', '15', '38', '39', '31', '32', '127', '135', '12', '153',
];

void main() {
  const api = 'https://fanar.test';
  late Store store;
  final asked = <String>[];
  var down = false;

  // The site's files, and Fanar's answers in their shape (their moments are made up from the site's own).
  ContentSource content() => ContentSource((path) async {
    asked.add(path);
    if (down) throw const SocketException('down');
    final m = RegExp(r'^https://fanar\.test/recitations/(\d+)/\?page=(\d+)&page_size=1$').firstMatch(path);
    if (m != null) return File('test/fixtures/fanar/${m[1]}-${m[2]!.padLeft(3, '0')}.json').readAsStringSync();
    if (path.startsWith('https://')) throw const SocketException('unknown');
    final own = File('../public/$path');
    return (own.existsSync() ? own : File('test/fixtures/site/$path')).readAsStringSync();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    store = await Store.open();
    asked.clear();
    down = false;
  });

  test('the reciters are the site\'s, in the web app\'s order: the timed first, then by name', () async {
    final list = await Recitations(content(), store, api: api).reciters();
    expect([for (final r in list) r.id], webOrder);
    final first = list.first;
    expect((first.name, first.short, first.label, first.timed, first.part), ('إبراهيم بن سعيد الدوسري · حفص عن عاصم', 'إبراهيم بن سعيد الدوسري', 'إبراهيم بن سعيد الدوسري', true, 0));
    expect(first.timedIn(114), isTrue);
    // two recitations of one reciter are told apart by what their titles say of the madd
    expect([for (final r in list.where((r) => r.who == 'صابر عبدالحكم')) r.short], ['صابر عبدالحكم · بالتوسط', 'صابر عبدالحكم · بقصر المنفصل']);
    final untimed = list.firstWhere((r) => r.id == '135');
    expect((untimed.label, untimed.timedIn(1)), ('عبد الباسط محمد عبد الصمد (غير مزمّنة)', false));
    expect(list.firstWhere((r) => r.id == '11').source, isNotEmpty);
  });

  test('the list is kept on the phone for when the site cannot be read', () async {
    await Recitations(content(), store, api: api).reciters();
    final kept = jsonDecode(store.get('reciters3', 'null')) as Map<String, dynamic>;
    expect((kept['list'] as List).length, 40);
    expect(((kept['list'] as List).first as Map).keys, containsAll(['id', 'name', 'timed', 'part', 'tset', 'who', 'riw', 'pub']));
    down = true;
    final again = await Recitations(content(), store, api: api).reciters();
    expect([for (final r in again) r.id], webOrder);
    expect(again.first.timedIn(2), isTrue);
  });

  test('with neither the site nor a kept list there are no reciters, and the next asking tries again', () async {
    down = true;
    final r = Recitations(content(), store, api: api);
    await expectLater(r.reciters(), throwsStateError);
    down = false;
    expect(await r.reciters(), hasLength(40));
  });

  test('names stand in the order of the alphabet whatever form their letters take', () {
    final names = ['محمد', 'أحمد', 'إبراهيم', 'آدم', 'عبد الله', 'عبد الرحمن', 'عبدالله', 'مُحسن'];
    expect(names..sort(byArabic), ['إبراهيم', 'أحمد', 'آدم', 'عبد الرحمن', 'عبد الله', 'عبدالله', 'مُحسن', 'محمد']);
  });

  test('a surah\'s file comes with its ayat\'s moments, as Fanar gives them', () async {
    final r = Recitations(content(), store, api: api), t = await r.track('11', 1);
    expect(t.url, endsWith('/11/001.mp3'));
    expect((t.at!.length, t.at![1], t.at![7], t.duration, t.own), (7, (5610, 9570), (33970, 46440), 47000, false));
    await r.track('11', 1);
    expect(asked.where((p) => p.startsWith(api)), hasLength(1)); // (asked once)
  });

  test('a recitation Fanar has no moments for takes the app\'s own, where it has them; else it is untimed', () async {
    final r = Recitations(content(), store, api: api);
    final own = await r.track('131', 1);
    expect((own.own, own.at![1], own.at!.length), (true, (6630, 11395), 7));
    final none = await r.track('135', 1);
    expect((none.at, none.own, none.duration), (null, false, 52000));
  });

  test('a file that cannot be had is asked for again the next time', () async {
    final r = Recitations(content(), store, api: api);
    await expectLater(r.track('11', 5), throwsA(anything));
    down = true;
    await expectLater(r.track('11', 1), throwsA(anything));
    down = false;
    expect((await r.track('11', 1)).at, hasLength(7));
  });

  test('the words\' and the stops\' moments: each stop numbered within its ayah, the words between two moments', () async {
    final r = Recitations(content(), store, api: api), f = (await r.fine('11', 2))!;
    expect(f.groups.length, 820);
    expect(f.count.values.reduce((a, b) => a + b), 820);
    final inAyah = f.groups.where((g) => g.from == 282).toList();
    expect(inAyah.length, greaterThan(5));
    expect([for (final g in inAyah) g.place], [for (var i = 1; i <= inAyah.length; i++) i]);
    expect(f.count[282], inAyah.length);
    // the words of the first stop of ayah 2 are its words from the first to the last recited in it
    final g = f.groups[1], words = f.wordsIn(2, g.from, g.to, g.start, g.end);
    expect(words.first, '2:2:1');
    expect(words, everyElement(startsWith('2:2:')));
    expect(f.wordsIn(2, 1, 1, 0, 1), isEmpty);
    expect(await r.fine('135', 1), isNull); // (a recitation with none)
    expect(await r.fine('11', 115), isNull);
  });

  test('what a recitation is timed down to is said under its name', () async {
    final r = Recitations(content(), store, api: api), list = await r.reciters(), fine = await r.fineSurahs();
    String say(String id) => timedDownTo(list.firstWhere((x) => x.id == id), fine[id] ?? const [], (s) => 'س$s');
    expect(say('11'), 'مزمّنة على مستوى الكلمة - الجملة - الآية');
    expect(say('40'), 'مزمّنة على مستوى الآية');
    expect(say('135'), 'غير مزمّنة');
    final some = Reciter(id: 'x', name: 'x', timed: true, part: 30, surahs: [for (var i = 1; i <= 30; i++) i]);
    expect(timedDownTo(some, const [], (s) => ''), 'مزمّنة على مستوى الآية في ٣٠ سورة');
    expect(timedDownTo(some, const [1], (s) => 'الفاتحة'), 'مزمّنة على مستوى الكلمة - الجملة - الآية (الكلمة والجملة في سورة الفاتحة فقط، والآية في ٣٠ سورة)');
    expect(timedDownTo(list.firstWhere((x) => x.id == '40'), const [1, 2], (s) => ''), 'مزمّنة على مستوى الكلمة - الجملة - الآية (الكلمة والجملة في ٢ سورة فقط)');
  });
}
