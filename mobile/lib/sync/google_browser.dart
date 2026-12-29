// The Google account of the Drive copy, signed in to in the phone's browser: for phones with no Google services (Huawei's,
// Ahmad, 29 Dec 2026), where the phone's own Google sign-in does not work. The copy is the same one: the same file in the
// same hidden folder, so it is shared with the web app and the reader's other phones. The app is a public client (an
// Android client of the same Google Cloud project, with «custom URI scheme» on) with PKCE and no secret. The sign-in asks
// once; after that a new token is taken quietly with the refresh token, kept in the app's own store and in no backup file
// (Store.skip holds every «drive…» key).
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import '../data/store.dart';
import 'drive.dart';
import 'quran_id.dart' show OpenSignIn;

class BrowserGoogle implements GoogleAuth {
  BrowserGoogle({required this.store, required this.open, required this.client, http.Client? web, int Function()? clock})
    : _http = web ?? http.Client(),
      _clock = clock ?? (() => DateTime.now().millisecondsSinceEpoch);

  final Store store;
  final OpenSignIn open;

  /// The client's id, without «.apps.googleusercontent.com» ('': none made yet, and the reader is told so).
  final String client;
  final http.Client _http;
  final int Function() _clock;

  static const drive = 'https://www.googleapis.com/auth/drive.appdata';
  static const _servers = 'https://oauth2.googleapis.com';
  String get _id => '$client.apps.googleusercontent.com';

  /// The address Google answers at: the client's own id turned round, which only this app opens (AndroidManifest.xml).
  String get scheme => 'com.googleusercontent.apps.$client';
  String get redirect => '$scheme:/oauth2redirect';

  String? _email;
  Future<String?>? _renewing;

  @override
  String? get email => _email;

  static String _b64(List<int> b) => base64Url.encode(b).replaceAll('=', '');
  static String _rand(int n) {
    final r = Random.secure();
    return _b64([for (var i = 0; i < n; i++) r.nextInt(256)]);
  }

  @override
  Future<String> token({required bool interactive}) async {
    if (client.isEmpty) throw interactive ? Exception('config') : const GoogleQuiet();
    final have = store.get('drive-tok', '');
    if (have.isNotEmpty && (int.tryParse(store.get('drive-exp', '0')) ?? 0) > _clock() + 60000) return have;
    if (store.get('drive-rt', '').isNotEmpty) {
      final t = await (_renewing ??= _renew().whenComplete(() => _renewing = null));
      if (t != null) return t;
    }
    if (!interactive) throw const GoogleQuiet();
    return _signIn();
  }

  /// A new token with nothing shown; null when Google no longer takes the permission given before (the reader removed it
  /// from their account): then the sign-in is needed again. With no connection it throws, and the permission stays.
  Future<String?> _renew() async {
    final (status, j) = await _post('/token', {'grant_type': 'refresh_token', 'client_id': _id, 'refresh_token': store.get('drive-rt', '')});
    if (status == 200 && j['access_token'] is String) return _keep(j);
    if (j['error'] == 'invalid_grant') {
      _forget();
      return null;
    }
    throw Exception('token $status');
  }

  Future<String> _signIn() async {
    final v = _rand(48), st = _rand(16), last = store.get('gmail', '');
    final page = Uri.https('accounts.google.com', '/o/oauth2/v2/auth', {
      'response_type': 'code',
      'client_id': _id,
      'redirect_uri': redirect,
      'scope': 'openid email $drive',
      'state': st,
      'code_challenge': _b64(sha256.convert(utf8.encode(v)).bytes),
      'code_challenge_method': 'S256',
      'hl': 'ar',
      if (last.isNotEmpty) 'login_hint': last,
    });
    Uri back;
    try {
      back = await open(page, scheme);
    } catch (_) {
      throw Exception('canceled');
    }
    final q = back.queryParameters;
    if (q['error'] != null) throw Exception(q['error'] == 'access_denied' ? 'canceled' : q['error']);
    if (q['state'] != st || q['code'] == null) throw Exception('state');
    final (status, j) = await _post('/token', {'grant_type': 'authorization_code', 'client_id': _id, 'code': q['code']!, 'redirect_uri': redirect, 'code_verifier': v});
    if (status != 200 || j['access_token'] is! String) throw Exception(j['error'] ?? 'token $status');
    // (Google's page lets the reader leave the Drive folder unticked: without it there is nowhere to keep the copy)
    if (!'${j['scope'] ?? ''}'.split(' ').contains(drive)) throw Exception('drive-scope');
    try {
      _email = (jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize((j['id_token'] as String).split('.')[1])))) as Map)['email'] as String?;
    } catch (_) {
      _email = null;
    }
    return _keep(j);
  }

  String _keep(Map<String, dynamic> j) {
    final t = j['access_token'] as String;
    store.set('drive-tok', t);
    store.set('drive-exp', '${_clock() + ((j['expires_in'] as num?) ?? 3600).toInt() * 1000}');
    if (j['refresh_token'] is String) store.set('drive-rt', j['refresh_token'] as String);
    return t;
  }

  void _forget() {
    for (final k in ['drive-tok', 'drive-exp', 'drive-rt']) {
      store.set(k, '');
    }
  }

  Future<(int, Map<String, dynamic>)> _post(String path, Map<String, String> form) async {
    final r = await _http.post(Uri.parse('$_servers$path'), body: form);
    try {
      return (r.statusCode, jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>);
    } catch (_) {
      return (r.statusCode, <String, dynamic>{});
    }
  }

  @override
  Future<void> signOut() async {
    final t = store.get('drive-rt', '');
    _email = null;
    _forget();
    if (t.isEmpty) return;
    try {
      await _post('/revoke', {'token': t});
    } catch (_) {
      // (no connection: this phone has forgotten it all the same)
    }
  }
}
