// Google Drive: one file in the app's own hidden Drive folder, merged both ways (the newer item wins), as the web app's
// syncNow does, with the same file name, so the phone and the web app share one copy. The recordings of sessions and the
// voice notes are not made on the phone yet, so only the data file is synced here.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart' show AuthorizationRequestDetails, ClientAuthorizationTokensForScopesParameters, GoogleSignInPlatform;
import 'package:http/http.dart' as http;

import '../data/mine.dart';
import '../data/store.dart';
import '../ui/colors.dart' show ar;

/// The Google account the copy is kept in: a token for Drive's app folder ([interactive]: Google's own windows may ask
/// the reader; otherwise [GoogleQuiet] when they would be needed), the account's address, and the way out.
abstract class GoogleAuth {
  Future<String> token({required bool interactive});
  String? get email;
  Future<void> signOut();
}

/// Google's windows were needed, and the reader did not press anything.
class GoogleQuiet implements Exception {
  const GoogleQuiet();
}

/// The phone's own Google sign-in. Google knows the app by its identifier and the fingerprint of its signing key (an
/// Android client of the Google Cloud project that owns the web app's client), and by the web app's client id here.
/// That Android client was made by Ahmad on 19 Dec 2026 for the trial builds (mobin.app.preview, the trial key's SHA-1),
/// in the project mobin-518204 of his personal account (his work account's project is no longer used):
/// 211770488344-9u22e3k7f9up76ikmu908249p8shpmh5. The app does
/// not name it: Google finds it by the two.
class PhoneGoogle implements GoogleAuth {
  static const webClient = '211770488344-avd9qseh2p1nspfb18gidlg0frd6n775.apps.googleusercontent.com';
  // (on iPhone the app's own client, 211770488344-7890muom8d1qvsselvcau0i05mrceb47, is named in ios/Runner/Info.plist: GIDClientID)
  static const scopes = ['https://www.googleapis.com/auth/drive.appdata'];

  PhoneGoogle({this.lastEmail});

  /// The address of the account the copy was last kept in, as the app remembers it (none: never linked).
  final String? Function()? lastEmail;
  Future<void>? _ready;
  GoogleSignInAccount? _who;

  @override
  String? get email => _who?.email;

  @override
  Future<String> token({required bool interactive}) async {
    final g = GoogleSignIn.instance;
    await (_ready ??= g.initialize(serverClientId: webClient));
    try {
      // On Android the «lightweight» sign-in is not quiet: Google's own sheet «جارٍ تسجيل الدخول» rises over the app,
      // and with no account to pick by itself it asks for one. The copy is synced each time the app opens, so the sheet
      // came over the opening screen every time (Ahmad, 26 Dec 2026, with a picture of the app installed from Google
      // Play: «كل ما افتحها تفعل هكذا»). Asked quietly, the token is taken from the permission given before, for the
      // account remembered, with nothing shown; where that needs a window, it waits for the reader's own press.
      if (_who == null && !interactive && defaultTargetPlatform == TargetPlatform.android) {
        final mail = lastEmail?.call() ?? '';
        final got = await GoogleSignInPlatform.instance.clientAuthorizationTokensForScopes(
          ClientAuthorizationTokensForScopesParameters(
            request: AuthorizationRequestDetails(scopes: scopes, userId: null, email: mail.isEmpty ? null : mail, promptIfUnauthorized: false),
          ),
        );
        if (got == null) throw const GoogleQuiet();
        return got.accessToken;
      }
      _who ??= await g.attemptLightweightAuthentication();
      if (_who == null) {
        if (!interactive) throw const GoogleQuiet();
        _who = await g.authenticate(scopeHint: scopes);
      }
      final now = await _who!.authorizationClient.authorizationForScopes(scopes);
      if (now != null) return now.accessToken;
      if (!interactive) throw const GoogleQuiet();
      return (await _who!.authorizationClient.authorizeScopes(scopes)).accessToken;
    } on GoogleSignInException catch (e) {
      if (!interactive) throw const GoogleQuiet();
      throw Exception(switch (e.code) {
        GoogleSignInExceptionCode.canceled => 'canceled',
        GoogleSignInExceptionCode.clientConfigurationError || GoogleSignInExceptionCode.providerConfigurationError => 'config',
        final c => c.name,
      });
    }
  }

  @override
  Future<void> signOut() async {
    _who = null;
    try {
      await GoogleSignIn.instance.disconnect();
    } catch (_) {}
  }
}

class DriveSync extends ChangeNotifier {
  DriveSync({required this.store, required this.mine, required this.google, http.Client? client, int Function()? clock})
    : _http = client ?? http.Client(),
      _clock = clock ?? (() => DateTime.now().millisecondsSinceEpoch) {
    mine.listeners.add(queue);
  }

  final Store store;
  final Mine mine;
  final GoogleAuth google;
  final http.Client _http;
  final int Function() _clock;
  static const name = 'iqra-quran-data.json', api = 'https://www.googleapis.com';

  bool get linked => store.get('drive', '') == '1';
  int get syncedAt => int.tryParse(store.get('drive-at', '0')) ?? 0;
  String get who => linked ? store.get('gmail', '') : '';
  bool busy = false;
  String message = '';
  bool bad = false;
  Timer? _timer;

  /// Told the first time a sync ends well on this device (the web app's panel «تمّت أول مزامنة»).
  VoidCallback? onFirst;

  /// Told when something came from the reader's other devices.
  VoidCallback? onGot;

  void _say(String t, [bool isBad = false]) {
    message = t;
    bad = isBad;
    notifyListeners();
  }

  Future<Object?> _call(String token, String method, String url, {Object? body, Map<String, String>? headers}) async {
    final rq = http.Request(method, Uri.parse(url))..headers.addAll({'Authorization': 'Bearer $token', ...?headers});
    if (body is String) rq.body = body;
    final r = await http.Response.fromStream(await _http.send(rq));
    if (r.statusCode < 200 || r.statusCode >= 300) throw _Status(r.statusCode);
    try {
      return jsonDecode(utf8.decode(r.bodyBytes));
    } catch (_) {
      return null;
    }
  }

  Future<void> sync({bool interactive = false}) async {
    if (busy || (!interactive && !linked)) return;
    busy = true;
    _say('جارٍ المزامنة…');
    try {
      final t = await google.token(interactive: interactive);
      var file = store.get('drive-file', '');
      if (file.isEmpty) {
        final q = Uri.encodeComponent("name='$name'");
        final l = await _call(t, 'GET', '$api/drive/v3/files?spaces=appDataFolder&fields=files(id)&q=$q');
        final files = l is Map && l['files'] is List ? l['files'] as List : const [];
        file = files.isNotEmpty && files.first is Map ? (files.first['id'] ?? '') as String : '';
      }
      Object? remote;
      if (file.isNotEmpty) {
        try {
          remote = await _call(t, 'GET', '$api/drive/v3/files/$file?alt=media');
        } on _Status catch (e) {
          if (e.code != 404) rethrow;
          file = '';
        }
      }
      var got = 0;
      if (remote != null) {
        got = mine.merge(remote).n;
        if (got > 0) {
          mine.savedFrom();
          onGot?.call();
        }
      }
      final same = remote is Map<String, dynamic> && mine.sameAs(remote) == mine.sameHere;
      if (!same) {
        final body = jsonEncode(mine.exportObj());
        if (file.isNotEmpty) {
          await _call(t, 'PATCH', '$api/upload/drive/v3/files/$file?uploadType=media', body: body, headers: {'Content-Type': 'application/json'});
        } else {
          final b = 'iqra${_clock()}';
          final multi =
              '--$b\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n${jsonEncode({
                'name': name,
                'parents': ['appDataFolder'],
              })}\r\n--$b\r\nContent-Type: application/json\r\n\r\n$body\r\n--$b--';
          final made = await _call(t, 'POST', '$api/upload/drive/v3/files?uploadType=multipart&fields=id', body: multi, headers: {'Content-Type': 'multipart/related; boundary=$b'});
          file = (made is Map ? made['id'] : null) as String? ?? '';
        }
      }
      store.set('drive', '1');
      store.set('drive-file', file);
      store.set('drive-at', '${_clock()}');
      if (google.email != null) store.set('gmail', google.email!);
      if (store.get('sync-intro', '').isEmpty) {
        store.set('sync-intro', '1');
        onFirst?.call();
      }
      _say('آخر مزامنة: الآن${got > 0 ? ' · وصل ${ar(got)} عنصرًا من أجهزتك الأخرى' : ''}');
    } catch (e) {
      final quiet = !interactive && (e is GoogleQuiet || '$e'.contains('canceled'));
      _say(
        quiet
            ? 'للمزامنة اضغط «مزامنة الآن».'
            : '$e'.contains('config')
            ? 'لم تتم المزامنة: لم يُسجَّل التطبيق عند Google بعد.'
            : '$e'.contains('drive-scope')
            ? 'لم تتم المزامنة: اسمح في صفحة Google بحفظ بيانات التطبيق في Drive ثم أعد المحاولة.'
            : 'لم تتم المزامنة (${e is _Status ? 'drive ${e.code}' : '$e'.replaceFirst('Exception: ', '')}).',
        true,
      );
    }
    busy = false;
    notifyListeners();
  }

  /// A change of the reader's: synced a moment later.
  void queue() {
    if (!linked) return;
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 2500), () => sync());
  }

  /// The app came back to the screen: synced when the last sync is five minutes old.
  void resumed() {
    if (linked && _clock() - syncedAt > 300000) unawaited(sync());
  }

  Future<void> unlink() async {
    store.set('drive', '');
    store.set('drive-file', '');
    store.set('gmail', '');
    await google.signOut();
    _say('أُلغي الربط. بياناتك باقية على هذا الجهاز، ونسختها في Drive لم تُحذف.');
  }

  @override
  void dispose() {
    _timer?.cancel();
    mine.listeners.remove(queue);
    super.dispose();
  }
}

class _Status implements Exception {
  const _Status(this.code);
  final int code;
  @override
  String toString() => 'drive $code';
}
