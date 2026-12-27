// «بياناتي»'s copies elsewhere: the backup file (save, restore, text), the reader's Quran.com account (sign-in with PKCE
// through mobin.app, the three marks synced with the account's reading positions, the choice asked on the first sync)
// and the Google Drive copy (one file in the app's folder, merged both ways). Each held to the web app's own rules
// (mergeMine, qidSync, syncNow in public/index.html, main bb5cf5f).
import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart' show Scrollable, ValueKey;
import 'package:mobin/app.dart';
import 'package:mobin/data/mine.dart';
import 'package:mobin/data/store.dart';
import 'package:mobin/mushaf/reader_screen.dart';
import 'package:mobin/settings/settings_sheet.dart';
import 'package:mobin/sync/drive.dart';
import 'package:mobin/sync/files.dart';
import 'package:mobin/sync/quran_id.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

class FakeFiles implements Files {
  final saved = <String, Uint8List>{};
  Uint8List? toPick;
  @override
  Future<bool> save(String name, Uint8List bytes, String mime) async {
    saved[name] = bytes;
    return true;
  }

  @override
  Future<Uint8List?> pick() async => toPick;
}

class FakeGoogle implements GoogleAuth {
  bool signedIn = false;
  @override
  String? email;
  @override
  Future<String> token({required bool interactive}) async {
    if (!signedIn && !interactive) throw const GoogleQuiet();
    signedIn = true;
    email = 'reader@example.com';
    return 'g-token';
  }

  @override
  Future<void> signOut() async => signedIn = false;
}

/// Quran.com's servers as far as the app uses them: the token endpoint and the three reading positions.
class FakeQuranCom {
  final slots = <int, Map<String, dynamic>>{};
  final calls = <String>[];
  String? verifier;
  late final client = MockClient((r) async {
    calls.add('${r.method} ${r.url.path}');
    if (r.url.path == '/oauth2/token') {
      final f = Uri.splitQueryString(r.body);
      if (f['grant_type'] == 'authorization_code') verifier = f['code_verifier'];
      final idt = 'x.${base64Url.encode(utf8.encode(jsonEncode({'nonce': _nonce, 'first_name': 'أحمد'}))).replaceAll('=', '')}.y';
      return _json({'access_token': 'at', 'refresh_token': 'rt', 'expires_in': 3600, 'id_token': idt});
    }
    if (r.url.path == '/oauth2/revoke') return http.Response('', 200);
    expect(r.headers['x-client-id'], 'fc7dfc80-20f8-4466-9af9-59c25f584447');
    if (r.method == 'GET') return _json({'data': slots.values.toList()});
    if (r.method == 'POST') {
      final b = jsonDecode(r.body) as Map<String, dynamic>;
      slots[b['slot'] as int] = b;
      return _json({});
    }
    if (r.method == 'DELETE') {
      slots.remove(int.parse(r.url.pathSegments.last));
      return http.Response('', 204);
    }
    return http.Response('', 404);
  });
  String _nonce = '';

  /// The browser's part: the page asked for, answered at mobin.app and handed on as app.mobin://qid?code…&state….
  Future<Uri> open(Uri page, String scheme) async {
    final q = page.queryParameters;
    expect(scheme, 'app.mobin');
    expect(q['redirect_uri'], 'https://mobin.app/');
    expect(q['code_challenge_method'], 'S256');
    expect(q['state'], startsWith('app.'));
    _nonce = q['nonce']!;
    challenge = q['code_challenge']!;
    return Uri.parse('app.mobin://qid?code=c1&state=${Uri.encodeComponent(q['state']!)}');
  }

  String challenge = '';
}

http.Response _json(Object? o, [int status = 200]) => http.Response.bytes(utf8.encode(jsonEncode(o)), status, headers: {'content-type': 'application/json'});

void main() {
  setUpAll(loadFonts);
  const t = 1766000000000;

  Future<(Store, Mine)> fresh([Map<String, Object> kept = const {}]) async {
    SharedPreferences.setMockInitialValues(kept);
    final store = await Store.open();
    return (store, Mine(store));
  }

  group('a copy taken in (mergeMine)', () {
    test('the newer of each item wins; sessions are joined; settings only from a file', () async {
      final (store, mine) = await fresh({
        'iqra-notes': jsonEncode({
          'ayah:2:7': {'t': 'هنا', 'u': t + 5, 'page': 3},
          'ayah:2:8': {'t': 'قديم', 'u': t, 'page': 3},
        }),
        'iqra-marks': jsonEncode({
          'hifz': {'key': '2:7', 'page': 3, 't': t + 5},
        }),
        'iqra-activity': jsonEncode({
          's': {
            '1': {'k': 'r'},
          },
          'pt': t,
          'plans': [],
        }),
        'iqra-theme': 'light',
        'iqra-hzsets': jsonEncode([
          {'name': 'أ'},
        ]),
      });
      final copy = {
        'app': 'iqra-quran-app',
        'notes': {
          'ayah:2:7': {'t': 'هناك', 'u': t, 'page': 3},
          'ayah:2:8': {'t': 'أحدث', 'u': t + 9, 'page': 3},
          'ayah:2:9': {'del': true, 'u': t},
        },
        'marks': {
          'hifz': {'key': '2:9', 'page': 3, 't': t},
          'read': {'key': '2:9', 'page': 3, 't': t},
          'odd': {'key': '2:9', 'page': 3, 't': t},
        },
        'activity': {
          's': {
            '1': {'del': true, 't': 1},
            '2': {'k': 'h'},
          },
          'pt': t + 1,
          'plans': [
            {'id': 'p'},
          ],
          'rn': 7,
        },
        'prefs': {
          'theme': 'dark',
          'qid-rt': 'never',
          'drive': '1',
          'hzsets': jsonEncode([
            {'name': 'أ'},
            {'name': 'ب'},
          ]),
        },
      };
      final fromDrive = mine.merge(copy);
      expect(fromDrive.prefs, 0);
      expect(store.get('theme', ''), 'light');
      expect(mine.notes['ayah:2:7']!['t'], 'هنا');
      expect(mine.notes['ayah:2:8']!['t'], 'أحدث');
      expect(mine.notes.containsKey('ayah:2:9'), isFalse);
      expect(mine.marks['hifz']!['key'], '2:7');
      expect(mine.marks['read']!['key'], '2:9');
      expect(mine.marks.containsKey('odd'), isFalse);
      expect((mine.sessions['1'] as Map)['del'], isTrue);
      expect(mine.sessions.containsKey('2'), isTrue);
      expect(mine.activity['rn'], 7);
      expect((jsonDecode(store.get('hzsets', '[]')) as List).length, 2);
      // ayah:2:8, ayah:2:9, read, session 1, session 2, plans, hzsets
      expect(fromDrive.n, 7);
      final fromFile = mine.merge(copy, fromFile: true);
      expect(fromFile.prefs, 1);
      expect(store.get('theme', ''), 'dark');
      expect(store.get('qid-rt', ''), '');
      expect(store.get('drive', ''), '');
      expect(() => mine.merge({'app': 'x'}), throwsFormatException);
    });

    test('the backup holds what the web app\'s holds, and leaves out sign-ins and caches', () async {
      final (_, mine) = await fresh({'iqra-theme': 'dark', 'iqra-qid-rt': 'secret', 'iqra-drive-file': 'f', 'iqra-page': '3', 'iqra-author': 'أحمد'});
      final d = mine.exportObj(now: DateTime.utc(2026, 12, 18));
      expect(d['app'], 'iqra-quran-app');
      expect(d['version'], 1);
      expect(d['exported'], '2026-12-18T00:00:00.000Z');
      expect(d['prefs'], {'theme': 'dark', 'author': 'أحمد'});
    });
  });

  group('Quran ID', () {
    test('sign-in with PKCE through mobin.app; the first sync asks where both sides are used', () async {
      final (store, mine) = await fresh();
      mine.setMark('hifz', key: '2:7', page: 3, now: t);
      mine.setMark('rev', key: '2:12', page: 3, now: t);
      final qc = FakeQuranCom()
        ..slots[2] = {'slot': 2, 'type': 'ayah', 'key': 3, 'verseNumber': 5, 'clientUpdatedAt': '2025-12-18T00:00:00Z'}
        ..slots[1] = {'slot': 1, 'type': 'ayah', 'key': 2, 'verseNumber': 20, 'clientUpdatedAt': '2025-12-18T00:00:00Z'};
      final q = QuranId(store: store, mine: mine, meta: fixtureMeta(), open: qc.open, client: qc.client, clock: () => t + 1000);
      await q.signIn();
      expect(base64Url.encode(sha256.convert(utf8.encode(qc.verifier!)).bytes).replaceAll('=', ''), qc.challenge);
      expect(q.linked, isTrue);
      expect(q.who, 'أحمد');
      // read: only there, taken; rev: only here, sent; hifz: both, asked
      expect(mine.marks['read']!['key'], '2:20');
      expect(qc.slots[3]!['verseNumber'], 12);
      expect(qc.slots[3]!['name'], 'المراجعة');
      expect(q.asks.single['k'], 'hifz');
      expect(q.message, 'آخر مزامنة مع Quran.com: الآن · وصلت ١ من علاماتك · أُرسلت ١ · بقي اختيارك أدناه');
      await q.resolve('hifz', false);
      expect(mine.marks['hifz']!['key'], '3:5');
      expect(q.asks, isEmpty);
      // later the newer wins, without asking
      mine.setMark('hifz', key: '2:30', page: 5, now: t + 2 * 86400000);
      await q.sync();
      expect(qc.slots[2]!['verseNumber'], 30);
      await q.unlink();
      expect(q.linked, isFalse);
      await pumpEventQueue();
      expect(qc.calls.last, 'POST /oauth2/revoke');
      q.dispose();
    });

    test('a sign-in closed, or answered for another request, keeps nothing', () async {
      final (store, mine) = await fresh();
      final q = QuranId(store: store, mine: mine, meta: fixtureMeta(), open: (_, _) async => Uri.parse('app.mobin://qid?code=x&state=app.other'), client: FakeQuranCom().client);
      await q.signIn();
      expect(q.linked, isFalse);
      expect(q.bad, isTrue);
      final closed = QuranId(store: store, mine: mine, meta: fixtureMeta(), open: (_, _) async => throw Exception('closed'), client: FakeQuranCom().client);
      await closed.signIn();
      expect(closed.message, 'أُلغي الدخول.');
      q.dispose();
      closed.dispose();
    });
  });

  group('Google Drive', () {
    test('the first sync makes the file; a newer item there comes here; an equal copy is not sent again', () async {
      final (store, mine) = await fresh();
      mine.setNote('ayah:2:7', {'t': 'هنا', 'page': 3}, now: t);
      Map<String, dynamic>? there;
      final calls = <String>[];
      final client = MockClient((r) async {
        calls.add('${r.method} ${r.url.path}');
        expect(r.headers['Authorization'], 'Bearer g-token');
        final files = there == null
            ? []
            : [
                {'id': 'F'},
              ];
        if (r.method == 'GET' && r.url.path == '/drive/v3/files') return _json({'files': files});
        if (r.method == 'GET') return _json(there);
        if (r.method == 'POST') {
          expect(r.headers['Content-Type'], startsWith('multipart/related; boundary=iqra'));
          expect(r.body, contains('"parents":["appDataFolder"]'));
          expect(r.body, contains('"name":"iqra-quran-data.json"'));
          there = jsonDecode(r.body.split('\r\n\r\n')[2].split('\r\n--')[0]) as Map<String, dynamic>;
          return _json({'id': 'F'});
        }
        if (r.method == 'PATCH') {
          there = jsonDecode(r.body) as Map<String, dynamic>;
          return _json({});
        }
        return http.Response('', 404);
      });
      final google = FakeGoogle();
      var firsts = 0;
      final d = DriveSync(store: store, mine: mine, google: google, client: client, clock: () => t)..onFirst = () => firsts++;
      await d.sync();
      expect(calls, isEmpty); // not linked, and nobody pressed
      await d.sync(interactive: true);
      expect(calls, ['GET /drive/v3/files', 'POST /upload/drive/v3/files']);
      expect(d.linked, isTrue);
      expect(d.who, 'reader@example.com');
      expect(firsts, 1);
      expect((there!['notes'] as Map)['ayah:2:7']['t'], 'هنا');
      // another device wrote a newer note: it comes here, and the copy is then the same (nothing sent)
      there = jsonDecode(jsonEncode(there)) as Map<String, dynamic>;
      (there!['notes'] as Map)['ayah:2:8'] = {'t': 'من جهاز آخر', 'u': t + 1, 'page': 3};
      calls.clear();
      await d.sync();
      expect(calls, ['GET /drive/v3/files/F'], reason: d.message);
      expect(mine.notes['ayah:2:8']?['t'], 'من جهاز آخر', reason: d.message);
      expect(d.message, 'آخر مزامنة: الآن · وصل ١ عنصرًا من أجهزتك الأخرى');
      // a change here is sent
      mine.setNote('ayah:2:9', {'t': 'جديد', 'page': 3}, now: t + 2);
      calls.clear();
      await d.sync();
      expect(calls, ['GET /drive/v3/files/F', 'PATCH /upload/drive/v3/files/F']);
      await d.unlink();
      expect(d.linked, isFalse);
      expect(google.signedIn, isFalse);
      d.dispose();
    });
  });

  group('in «بياناتي»', () {
    ReaderScreenState reader(WidgetTester tester) => tester.state<ReaderScreenState>(find.byType(ReaderScreen));
    Future<void> open(WidgetTester tester, {Files? files, OpenSignIn? signIn, http.Client? web, Map<String, Object> more = const {}}) async {
      await pumpApp(tester, page: 3, files: files, signIn: signIn, web: web, google: FakeGoogle(), more: {'iqra-wmark': '', ...more});
      reader(tester).setSettings(true);
      await tester.pumpAndSettle();
      tester.widget<SettingsSheet>(find.byType(SettingsSheet)).onTab(SettingsTab.mine);
      await tester.pumpAndSettle();
    }

    Future<void> press(WidgetTester tester, String key) async {
      await tester.scrollUntilVisible(find.byKey(ValueKey(key)), 80, scrollable: find.byType(Scrollable).last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey(key)));
      await tester.pumpAndSettle();
    }

    testWidgets('a backup saved, and one brought back', (tester) async {
      final files = FakeFiles();
      await open(
        tester,
        files: files,
        more: {
          'iqra-notes': jsonEncode({
            'ayah:2:7': {'t': 'تعليقي', 'u': t, 'c': t, 'page': 3},
          }),
        },
      );
      await press(tester, 'mine-save');
      final name = files.saved.keys.single;
      expect(name, matches(RegExp(r'^mobin\.app-backup-\d{4}-\d\d-\d\d\.json$')));
      final d = jsonDecode(utf8.decode(files.saved[name]!)) as Map<String, dynamic>;
      expect((d['notes'] as Map)['ayah:2:7']['t'], 'تعليقي');
      expect(find.text('نُزّلت النسخة الاحتياطية.'), findsOneWidget);
      await press(tester, 'mine-text');
      expect(utf8.decode(files.saved.entries.last.value), contains('تعليقي'));
      // a file of another device's notes
      (d['notes'] as Map)['ayah:2:8'] = {'t': 'من الملف', 'u': t + 1, 'c': t, 'page': 3};
      files.toPick = utf8.encode(jsonEncode(d));
      await press(tester, 'mine-load');
      expect(find.text('استُرجع ١ عنصرًا من الملف.'), findsOneWidget);
      expect(reader(tester).mine.notes['ayah:2:8']!['t'], 'من الملف');
      files.toPick = utf8.encode('{"app":"other"}');
      await press(tester, 'mine-load');
      expect(find.text('تعذّرت قراءة الملف. اختر ملف نسخة احتياطية من هذا التطبيق.'), findsOneWidget);
    });

    testWidgets('settings in a backup start the app again with them', (tester) async {
      final files = FakeFiles()
        ..toPick = utf8.encode(
          jsonEncode({
            'app': 'iqra-quran-app',
            'marks': {},
            'notes': {},
            'prefs': {'theme': 'dark'},
          }),
        );
      await open(tester, files: files);
      final before = reader(tester);
      await press(tester, 'mine-load');
      expect(find.text('استُرجع ١ عنصرًا من الملف. استُرجعت الإعدادات، ويُعاد فتح التطبيق الآن لتظهر.'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1900));
      await tester.pumpAndSettle();
      expect(reader(tester), isNot(same(before)));
      expect(reader(tester).widget.store.get('theme', ''), 'dark');
    });

    testWidgets('Drive linked from «بياناتي»: the first sync says what is synced, once', (tester) async {
      Map<String, dynamic>? there;
      final client = MockClient((r) async {
        if (r.method == 'GET' && r.url.path == '/drive/v3/files') return _json({'files': []});
        if (r.method == 'POST') {
          there = {'id': 'F'};
          return _json(there);
        }
        return _json({});
      });
      await open(tester, web: client);
      expect(find.byKey(const ValueKey('dr-status')), findsOneWidget);
      expect(find.text('غير مربوط. بياناتك على هذا الجهاز فقط.'), findsOneWidget);
      await press(tester, 'dr-link');
      expect(there, isNotNull);
      expect(reader(tester).syncIntroOpen, isTrue);
      expect(find.text('تمّت أول مزامنة'), findsOneWidget);
      // (held to the web app's own panel: /tmp/shots/si.js on main bb5cf5f)
      await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/syncintro.png'));
      await tester.tap(find.byKey(const ValueKey('si-ok')));
      await tester.pumpAndSettle();
      expect(reader(tester).syncIntroOpen, isFalse);
      expect(find.byType(SettingsSheet), findsOneWidget);
      expect(find.text('عن طريق الحساب: \u2068reader@example.com\u2069'), findsOneWidget);
      await press(tester, 'dr-sync');
      expect(reader(tester).syncIntroOpen, isFalse);
      await press(tester, 'dr-unlink');
      // (as on the web, the section is drawn again at once and says what is so now)
      expect(find.text('غير مربوط. بياناتك على هذا الجهاز فقط.'), findsOneWidget);
      expect(find.byKey(const ValueKey('dr-link')), findsOneWidget);
    });

    testWidgets('the Quran.com account: in, the marks synced, out', (tester) async {
      final qc = FakeQuranCom()..slots[1] = {'slot': 1, 'type': 'ayah', 'key': 2, 'verseNumber': 20, 'clientUpdatedAt': '2025-12-18T00:00:00Z'};
      await open(tester, signIn: qc.open, web: qc.client);
      expect(find.text('غير مربوط.'), findsOneWidget);
      await press(tester, 'qid-link');
      expect(find.text('الحساب: \u2068أحمد\u2069'), findsOneWidget);
      expect(find.text('آخر مزامنة مع Quran.com: الآن · وصلت ١ من علاماتك'), findsOneWidget);
      expect(reader(tester).mine.marks['read']!['key'], '2:20');
      expect(reader(tester).lit.bookmarks, [('read', '2:20')]);
      await press(tester, 'qid-unlink');
      expect(find.text('خرجت من حسابك في Quran.com. علاماتك باقية هنا وهناك كما هي.'), findsOneWidget);
      expect(find.byKey(const ValueKey('qid-link')), findsOneWidget);
    });
  });
}
