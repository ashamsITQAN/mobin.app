// Quran ID, the reader's Quran.com account (the web app's qid* functions, Ahmad 17-18 Dec 2026). The three marks (hifz,
// read, rev) are the three "reading positions" of the account, so a reader finds the same place in Mobin, on Quran.com
// and in its apps; nothing else is sent. The app is a public client (no secret) with PKCE, the same client as the web
// app's. The sign-in answers at the one address registered for it, https://mobin.app/, which hands the answer on to the
// app (its state begins "app."). The phone is no browser, so it talks to Quran Foundation's servers itself, not through
// the web app's Worker. On the first sync, a place used on both sides is never overwritten without asking the reader;
// later, the newer wins.
import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../data/meta.dart';
import '../data/mine.dart';
import '../data/plans.dart';
import '../data/store.dart';
import '../ui/colors.dart' show ar;

/// Opens the sign-in page in the phone's browser and gives back the address it answered at (on [scheme]); throws when
/// the reader closed it.
typedef OpenSignIn = Future<Uri> Function(Uri page, String scheme);

class QuranId extends ChangeNotifier {
  QuranId({required this.store, required this.mine, required this.meta, required this.open, http.Client? client, int Function()? clock})
    : _http = client ?? http.Client(),
      _clock = clock ?? (() => DateTime.now().millisecondsSinceEpoch) {
    mine.listeners.add(queue);
  }

  final Store store;
  final Mine mine;
  final Meta meta;
  final OpenSignIn open;
  final http.Client _http;
  final int Function() _clock;

  static const scheme = 'app.mobin';
  static const redirect = 'https://mobin.app/';
  static const slots = {'read': 1, 'hifz': 2, 'rev': 3};

  String get env => store.get('qid-env', 'prod');
  String get client => env == 'prelive' ? '656b1ac4-e0f8-4f96-aaa6-24a146301e70' : 'fc7dfc80-20f8-4466-9af9-59c25f584447';
  String get _auth => env == 'prelive' ? 'https://prelive-oauth2.quran.foundation' : 'https://oauth2.quran.foundation';
  String get _api => env == 'prelive' ? 'https://apis-prelive.quran.foundation' : 'https://apis.quran.foundation';

  /// The mushaf the positions are kept under on Quran.com (1: its default, the KFGQPC Madani pages).
  int get _mushafId => int.tryParse(store.get('qid-mushaf', '1')) ?? 1;

  bool get linked => store.get('qid-rt', '').isNotEmpty;
  bool busy = false;
  String message = '';
  bool bad = false;
  Timer? _timer;
  Future<String>? _tokenP;
  bool _pulling = false;

  void _say(String t, [bool isBad = false]) {
    message = t;
    bad = isBad;
    notifyListeners();
  }

  /// The account's name, as the sign-in gave it.
  String get who => linked ? store.get('qid-who', '') : '';
  int get syncedAt => int.tryParse(store.get('qid-sync-at', '0')) ?? 0;

  /// What the reader is asked to choose: the marks used on both sides at the first sync.
  List<Map<String, dynamic>> get asks {
    if (!linked) return const [];
    try {
      return [for (final x in jsonDecode(store.get('qid-ask', '').isEmpty ? '[]' : store.get('qid-ask', '')) as List) Map<String, dynamic>.from(x as Map)];
    } catch (_) {
      return const [];
    }
  }

  static String _b64(List<int> b) => base64Url.encode(b).replaceAll('=', '');
  static String _rand(int n) {
    final r = Random.secure();
    return _b64([for (var i = 0; i < n; i++) r.nextInt(256)]);
  }

  /// The sign-in: the page of Quran.com's accounts in the phone's browser, then the code changed for the tokens.
  Future<void> signIn() async {
    final v = _rand(48), st = 'app.${_rand(16)}', no = _rand(16), ch = _b64(sha256.convert(utf8.encode(v)).bytes);
    final page = Uri.parse('$_auth/oauth2/auth').replace(
      queryParameters: {
        'response_type': 'code',
        'client_id': client,
        'redirect_uri': redirect,
        'scope': 'openid offline_access bookmark',
        'state': st,
        'nonce': no,
        'code_challenge': ch,
        'code_challenge_method': 'S256',
        'ui_locales': 'ar',
      },
    );
    Uri back;
    try {
      back = await open(page, scheme);
    } catch (_) {
      _say('أُلغي الدخول.');
      return;
    }
    final q = back.queryParameters, error = q['error'];
    if (error != null) return _say(error == 'access_denied' ? 'أُلغي الدخول.' : 'لم يتم الدخول ($error).', error != 'access_denied');
    if (q['state'] != st || q['code'] == null) return _say('لم يتم الدخول: الرد لا يطابق الطلب، فأُلغي احتياطًا.', true);
    final (ok, status, j) = await _post('/token', {'grant_type': 'authorization_code', 'client_id': client, 'code': q['code']!, 'redirect_uri': redirect, 'code_verifier': v});
    if (!ok) return _say('لم يتم الدخول (${j['error'] ?? status}).', true);
    Map<String, dynamic>? id;
    try {
      final part = (j['id_token'] as String).split('.')[1];
      id = jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(part)))) as Map<String, dynamic>;
    } catch (_) {}
    if (id != null && id['nonce'] != no) return _say('لم يتم الدخول: الرد لا يطابق الطلب، فأُلغي احتياطًا.', true);
    _forget();
    _keep(j);
    final name = id == null ? '' : [id['first_name'], id['last_name']].whereType<String>().where((x) => x.isNotEmpty).join(' ');
    store.set('qid-who', name.isNotEmpty ? name : (id?['name'] ?? id?['email'] ?? '') as String);
    await sync(interactive: true);
  }

  void _keep(Map<String, dynamic> j) {
    store.set('qid-at', (j['access_token'] ?? '') as String);
    store.set('qid-exp', '${_clock() + ((j['expires_in'] as num?) ?? 3600) * 1000}');
    if (j['refresh_token'] is String) store.set('qid-rt', j['refresh_token'] as String);
  }

  void _forget() {
    for (final k in ['qid-rt', 'qid-at', 'qid-exp', 'qid-who', 'qid-last', 'qid-ask', 'qid-sync-at']) {
      store.set(k, '');
    }
  }

  Future<(bool, int, Map<String, dynamic>)> _post(String path, Map<String, String> form) async {
    final r = await _http.post(Uri.parse('$_auth/oauth2$path'), headers: {'Content-Type': 'application/x-www-form-urlencoded'}, body: form);
    Map<String, dynamic> j;
    try {
      j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      j = {};
    }
    return (r.statusCode >= 200 && r.statusCode < 300, r.statusCode, j);
  }

  Future<String> _token() {
    final at = store.get('qid-at', '');
    if (at.isNotEmpty && (int.tryParse(store.get('qid-exp', '0')) ?? 0) > _clock() + 60000) return Future.value(at);
    // one refresh at a time: each one replaces the refresh token
    return _tokenP ??= () async {
      try {
        final (ok, status, j) = await _post('/token', {'grant_type': 'refresh_token', 'client_id': client, 'refresh_token': store.get('qid-rt', '')});
        if (!ok) {
          if (status == 400 || status == 401) {
            _forget();
            throw const _SignIn();
          }
          throw Exception('token $status');
        }
        _keep(j);
        return j['access_token'] as String;
      } finally {
        _tokenP = null;
      }
    }();
  }

  Future<Object?> _call(String method, String path, [Map<String, dynamic>? body]) async {
    for (var tries = 0; ; tries++) {
      final t = await _token();
      final rq = http.Request(method, Uri.parse('$_api/auth/v1$path'))..headers.addAll({'x-auth-token': t, 'x-client-id': client, if (body != null) 'content-type': 'application/json'});
      if (body != null) rq.body = jsonEncode(body);
      final r = await http.Response.fromStream(await _http.send(rq));
      if (r.statusCode == 401 && tries == 0) {
        store.set('qid-exp', '0');
        continue;
      }
      if (r.statusCode < 200 || r.statusCode >= 300) throw Exception('Quran.com ${r.statusCode}');
      if (r.statusCode == 204) return null;
      try {
        return jsonDecode(utf8.decode(r.bodyBytes));
      } catch (_) {
        return null;
      }
    }
  }

  Mushaf get _mushaf => Mushaf.of(meta);
  int _pageOf(String key) => _mushaf.gPage(_mushaf.gOf(key));

  /// A position of the account as a mark of the app: {key, page, t}, {del, t} when cleared, or null.
  Map<String, dynamic>? remote(Map<String, dynamic>? s) {
    if (s == null) return null;
    final t = [s['clientUpdatedAt'], s['updatedAt'], s['createdAt']].whereType<String>().map((x) => DateTime.tryParse(x)?.millisecondsSinceEpoch).firstWhere((x) => x != null, orElse: () => 0)!;
    if (s['type'] == null || s['key'] == null) return {'del': true, 't': t};
    String? key;
    final k = s['key'] is num ? (s['key'] as num).toInt() : int.tryParse('${s['key']}');
    if (k == null) return null;
    if (s['type'] == 'ayah' && s['verseNumber'] != null) {
      key = '$k:${s['verseNumber']}';
    } else if (s['type'] == 'surah' && meta.surahs.containsKey(k)) {
      key = '$k:1';
    } else if (s['type'] == 'page') {
      final pm = meta.pages.where((x) => x.page == k);
      if (pm.isNotEmpty) key = pm.first.first;
    }
    if (key == null || !meta.surahs.containsKey(int.tryParse(key.split(':')[0]))) return null;
    return {'key': key, 'page': s['type'] == 'page' ? k : _pageOf(key), 't': t};
  }

  String where(String key) {
    final a = key.split(':');
    return '${meta.surahName(int.parse(a[0]))} ${ar(int.parse(a[1]))}';
  }

  Future<void> _push(String k, Map<String, dynamic>? m) async {
    final slot = slots[k]!, name = Mine.markKinds.firstWhere((x) => x.$1 == k).$3;
    if (m == null || m['del'] == true) {
      await _call('DELETE', '/reading-bookmarks/$slot');
      return;
    }
    final a = (m['key'] as String).split(':').map(int.parse).toList();
    await _call('POST', '/reading-bookmarks', {
      'type': 'ayah',
      'key': a[0],
      'verseNumber': a[1],
      'mushafId': _mushafId,
      'slot': slot,
      'name': name,
      'clientUpdatedAt': DateTime.fromMillisecondsSinceEpoch(((m['t'] as num?) ?? _clock()).toInt(), isUtc: true).toIso8601String(),
    });
  }

  void _take(String k, Map<String, dynamic> rm) {
    _pulling = true;
    try {
      mine.takeMark(k, rm['del'] == true ? {'del': true, 't': rm['t']} : {'key': rm['key'], 'page': rm['page'], 't': rm['t']});
    } finally {
      _pulling = false;
    }
  }

  Future<void> sync({bool interactive = false}) async {
    if (!linked || busy) return;
    busy = true;
    _say('جارٍ المزامنة مع Quran.com…');
    try {
      final got = await _call('GET', '/reading-bookmarks?mushafId=$_mushafId');
      final slotted = <int, Map<String, dynamic>>{};
      if (got is Map && got['data'] is List) {
        for (final s in got['data'] as List) {
          if (s is Map<String, dynamic> && s['slot'] is num) slotted[(s['slot'] as num).toInt()] = s;
        }
      }
      final first = store.get('qid-last', '').isEmpty, ask = <Map<String, dynamic>>[];
      var pulled = 0, pushed = 0;
      for (final e in slots.entries) {
        final lm = mine.rawMarks[e.key] as Map<String, dynamic>?, rm = remote(slotted[e.value]);
        final lk = lm != null && lm['del'] != true ? lm['key'] as String? : null, rk = rm != null && rm['del'] != true ? rm['key'] as String? : null;
        if (lk == rk) continue;
        if (first && lk != null && rk != null) {
          ask.add({'k': e.key, 'here': lk, 'there': rk, 'rm': rm}); // both sides used: the reader chooses
          continue;
        }
        if (rm == null || (lm != null && ((lm['t'] as num?) ?? 0) > (rm['t'] as num))) {
          if (lm != null) {
            await _push(e.key, lm);
            pushed += 1;
          }
        } else {
          _take(e.key, rm);
          pulled += 1;
        }
      }
      store.set('qid-last', '1');
      store.set('qid-sync-at', '${_clock()}');
      store.set('qid-ask', ask.isEmpty ? '' : jsonEncode(ask));
      _say('آخر مزامنة مع Quran.com: الآن${pulled > 0 ? ' · وصلت ${ar(pulled)} من علاماتك' : ''}${pushed > 0 ? ' · أُرسلت ${ar(pushed)}' : ''}${ask.isNotEmpty ? ' · بقي اختيارك أدناه' : ''}');
    } on _SignIn {
      _say('انتهى الدخول إلى Quran.com، فادخل مرة أخرى.', interactive);
    } catch (e) {
      _say('لم تتم المزامنة مع Quran.com (${e is Exception ? e.toString().replaceFirst('Exception: ', '') : e}).', true);
    }
    busy = false;
    notifyListeners();
  }

  /// A change of the reader's: synced a moment later (qidQueue).
  void queue() {
    if (!linked || _pulling) return;
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 2500), () => sync());
  }

  /// The app came back to the screen: synced when the last sync is five minutes old.
  void resumed() {
    if (linked && _clock() - syncedAt > 300000) unawaited(sync());
  }

  Future<void> resolve(String k, bool keepHere) async {
    final x = asks.where((y) => y['k'] == k).firstOrNull;
    if (x == null) return;
    try {
      if (keepHere) {
        final lm = mine.rawMarks[k] as Map<String, dynamic>?;
        if (lm != null && lm['del'] != true) await _push(k, {...lm, 't': _clock()});
      } else {
        _take(k, {...(x['rm'] as Map<String, dynamic>), 't': _clock()});
      }
      final left = asks.where((y) => y['k'] != k).toList();
      store.set('qid-ask', left.isEmpty ? '' : jsonEncode(left));
    } catch (e) {
      _say('لم يُحفظ الاختيار ($e). حاول مرة أخرى.', true);
    }
    notifyListeners();
  }

  Future<void> unlink() async {
    final rt = store.get('qid-rt', '');
    _forget();
    if (rt.isNotEmpty) unawaited(_post('/revoke', {'token': rt, 'token_type_hint': 'refresh_token', 'client_id': client}).then((_) {}, onError: (_) {}));
    _say('خرجت من حسابك في Quran.com. علاماتك باقية هنا وهناك كما هي.');
  }

  @override
  void dispose() {
    _timer?.cancel();
    mine.listeners.remove(queue);
    super.dispose();
  }
}

class _SignIn implements Exception {
  const _SignIn();
}
