// The phone's own Google sign-in, asked quietly on Android (Ahmad, 26 Dec 2026, with a picture of the app installed
// from Google Play: Google's sheet «جارٍ تسجيل الدخول» came over the opening screen, «كل ما افتحها تفعل هكذا»). The
// copy is synced each time the app opens; that quiet asking must show nothing.
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:mobin/sync/drive.dart';

class _Google extends GoogleSignInPlatform {
  _Google(this.granted);
  final String? granted; // the token of a permission given before (none: a window would be needed)
  final asked = <AuthorizationRequestDetails>[];
  int sheets = 0; // how many times Google's own sheet was called for

  @override
  Future<void> init(InitParameters params) async {}

  @override
  Future<AuthenticationResults?>? attemptLightweightAuthentication(AttemptLightweightAuthenticationParameters params) async {
    sheets++;
    return null;
  }

  @override
  bool supportsAuthenticate() => true;

  @override
  Future<AuthenticationResults> authenticate(AuthenticateParameters params) async {
    sheets++;
    throw const GoogleSignInException(code: GoogleSignInExceptionCode.canceled);
  }

  @override
  bool authorizationRequiresUserInteraction() => false;

  @override
  Future<ClientAuthorizationTokenData?> clientAuthorizationTokensForScopes(ClientAuthorizationTokensForScopesParameters params) async {
    asked.add(params.request);
    return granted == null ? null : ClientAuthorizationTokenData(accessToken: granted!);
  }

  @override
  Future<ServerAuthorizationTokenData?> serverAuthorizationTokensForScopes(ServerAuthorizationTokensForScopesParameters params) async => null;

  @override
  Future<void> signOut(SignOutParams params) async {}

  @override
  Future<void> disconnect(DisconnectParams params) async {}
}

void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('Android, asked quietly: the token of the permission given before, for the account remembered, and no sheet', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final g = GoogleSignInPlatform.instance = _Google('tok');
    expect(await PhoneGoogle(lastEmail: () => 'reader@example.com').token(interactive: false), 'tok');
    expect(g.sheets, 0);
    expect(g.asked.single.email, 'reader@example.com');
    expect(g.asked.single.promptIfUnauthorized, isFalse);
    expect(g.asked.single.scopes, PhoneGoogle.scopes);
    debugDefaultTargetPlatformOverride = null;
  });

  test('Android, asked quietly, and a window would be needed: it waits for the reader, and still no sheet', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final g = GoogleSignInPlatform.instance = _Google(null);
    await expectLater(PhoneGoogle(lastEmail: () => '').token(interactive: false), throwsA(isA<GoogleQuiet>()));
    expect(g.sheets, 0);
    expect(g.asked.single.email, isNull);
    debugDefaultTargetPlatformOverride = null;
  });

  test('Android, the reader pressed: Google\'s own windows may come', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final g = GoogleSignInPlatform.instance = _Google('tok');
    await expectLater(PhoneGoogle().token(interactive: true), throwsA(isA<Exception>())); // (this Google gives the windows up)
    expect(g.sheets, greaterThan(0));
    debugDefaultTargetPlatformOverride = null;
  });
}
