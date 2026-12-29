// The Google sign-in in the browser (phones with no Google services): asked once, renewed quietly, and forgotten.
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobin/data/store.dart';
import 'package:mobin/sync/drive.dart';
import 'package:mobin/sync/google_browser.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response _json(Object? j, [int status = 200]) => http.Response.bytes(utf8.encode(jsonEncode(j)), status, headers: {'content-type': 'application/json; charset=utf-8'});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const scope = 'openid email ${BrowserGoogle.drive}';
  final idToken = 'x.${base64Url.encode(utf8.encode(jsonEncode({'email': 'reader@example.com'}))).replaceAll('=', '')}.y';
  late Store store;
  var now = 1000000;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    store = await Store.open();
    now = 1000000;
  });

  test('signed in with PKCE and no secret; the token is kept, renewed quietly, and left out of a backup', () async {
    final forms = <Map<String, String>>[];
    Uri? asked;
    final web = MockClient((r) async {
      expect(r.url.host, 'oauth2.googleapis.com');
      forms.add(r.bodyFields);
      return r.bodyFields['grant_type'] == 'refresh_token'
          ? _json({'access_token': 'two', 'expires_in': 3600})
          : _json({'access_token': 'one', 'expires_in': 3600, 'refresh_token': 'keep', 'scope': scope, 'id_token': idToken});
    });
    var opened = 0;
    final g = BrowserGoogle(
      store: store,
      client: '1-a',
      web: web,
      clock: () => now,
      open: (page, scheme) async {
        opened++;
        asked = page;
        expect(scheme, 'com.googleusercontent.apps.1-a');
        return Uri.parse('$scheme:/oauth2redirect?code=c&state=${page.queryParameters['state']}');
      },
    );
    await expectLater(g.token(interactive: false), throwsA(isA<GoogleQuiet>())); // nobody pressed: nothing opens
    expect(opened, 0);
    expect(await g.token(interactive: true), 'one');
    expect(g.email, 'reader@example.com');
    expect(asked!.queryParameters['client_id'], '1-a.apps.googleusercontent.com');
    expect(asked!.queryParameters['redirect_uri'], 'com.googleusercontent.apps.1-a:/oauth2redirect');
    expect(forms.single.containsKey('client_secret'), isFalse);
    expect(asked!.queryParameters['code_challenge'], base64Url.encode(sha256.convert(utf8.encode(forms.single['code_verifier']!)).bytes).replaceAll('=', ''));
    expect(await g.token(interactive: false), 'one'); // still good
    now += 3600 * 1000;
    expect(await Future.wait([g.token(interactive: false), g.token(interactive: false)]), ['two', 'two']);
    expect(forms.length, 2); // (one renewal for both)
    expect(store.prefsOut().keys.where((k) => k.startsWith('drive')), isEmpty);
    expect(opened, 1);
  });

  test('closed, answered for another request, or with Drive left unticked: nothing is kept', () async {
    BrowserGoogle google(Future<Uri> Function(Uri, String) open, {String granted = scope}) =>
        BrowserGoogle(store: store, client: '1-a', open: open, web: MockClient((r) async => _json({'access_token': 'one', 'refresh_token': 'keep', 'scope': granted})));
    Future<void> fails(BrowserGoogle g, String why) => expectLater(g.token(interactive: true), throwsA(predicate((e) => '$e'.contains(why))));
    await fails(google((_, _) async => throw Exception('closed')), 'canceled');
    await fails(google((_, s) async => Uri.parse('$s:/oauth2redirect?code=c&state=other')), 'state');
    await fails(google((p, s) async => Uri.parse('$s:/oauth2redirect?code=c&state=${p.queryParameters['state']}'), granted: 'openid email'), 'drive-scope');
    await fails(BrowserGoogle(store: store, client: '', open: (_, _) async => throw Exception('never')), 'config');
    expect(store.get('drive-rt', ''), '');
  });

  test('a permission taken back is asked for again; no connection keeps it; signing out forgets it', () async {
    store
      ..set('drive-rt', 'keep')
      ..set('drive-tok', 'old')
      ..set('drive-exp', '1');
    var online = false;
    final paths = <String>[];
    final g = BrowserGoogle(
      store: store,
      client: '1-a',
      clock: () => now,
      open: (_, _) async => throw Exception('closed'),
      web: MockClient((r) async {
        if (!online) throw http.ClientException('offline');
        paths.add(r.url.path);
        return _json({'error': 'invalid_grant'}, 400);
      }),
    );
    await expectLater(g.token(interactive: false), throwsA(isA<http.ClientException>()));
    expect(store.get('drive-rt', ''), 'keep');
    online = true;
    await g.signOut();
    expect(paths, ['/revoke']);
    expect(store.get('drive-rt', ''), '');
    store.set('drive-rt', 'keep');
    await expectLater(g.token(interactive: false), throwsA(isA<GoogleQuiet>()));
    expect(store.get('drive-rt', ''), '');
  });
}
