// «إبلاغ عن خطأ»: the report of a mistake in a service's content, sent to its publisher through Fanar (by the worker
// that adds the app's key), as the web app's openReport and its #report window. Held to the web app's own picture.
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobin/app.dart';
import 'package:mobin/data/place.dart';
import 'package:mobin/mushaf/reader_screen.dart';
import 'package:mobin/ui/exact_text.dart';

import 'support.dart';

void main() {
  setUpAll(loadFonts);
  ReaderScreenState reader(WidgetTester tester) => tester.state<ReaderScreenState>(find.byType(ReaderScreen));
  Finder key(String k) => find.byKey(ValueKey(k));
  String said(WidgetTester tester, String k) => tester.widget<ExactText>(key(k)).text;

  Future<List<http.Request>> open(
    WidgetTester tester, {
    int status = 201,
    Map<String, dynamic> answer = const {'id': 1, 'created': true},
    String? raw,
    Brightness brightness = Brightness.light,
  }) async {
    final sent = <http.Request>[];
    await pumpApp(
      tester,
      page: 3,
      brightness: brightness,
      more: const {'iqra-wmark': ''},
      web: MockClient((r) async {
        sent.add(r);
        return http.Response.bytes(utf8.encode(raw ?? jsonEncode(answer)), status, headers: {'content-type': raw == null ? 'application/json' : 'text/html'});
      }),
    );
    reader(tester).open(const Place(page: 3, surah: 2, ayah: '2:7'), Level.ayah);
    await tester.pumpAndSettle();
    await tester.tap(key('sheet-report'));
    await tester.pumpAndSettle();
    return sent;
  }

  Future<void> send(WidgetTester tester) async {
    await tester.tap(key('rp-submit'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
  }

  for (final (name, dark) in const [('report-003', false), ('report-003-dark', true)]) {
    testWidgets(name, (tester) async {
      debugDisableShadows = false;
      await open(tester, brightness: dark ? Brightness.dark : Brightness.light);
      await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/$name.png'));
      debugDisableShadows = true;
    });
  }

  testWidgets('the service and the place; sent with the asset, the ayah and the device\'s own id; the window closes and says so', (tester) async {
    final sent = await open(tester);
    expect(said(tester, 'rp-proj'), 'المختصر في تفسير القرآن الكريم (العربية)');
    expect(said(tester, 'rp-where'), 'سورة البقرة 2:7 · الصفحة 3');
    await tester.enterText(key('rp-text'), 'خطأ مطبعي في الكلمة الثالثة');
    await tester.enterText(key('rp-email'), 'reader@example.com');
    await send(tester);
    expect(sent, hasLength(1));
    final r = sent.single, body = jsonDecode(r.body) as Map<String, dynamic>;
    expect(r.url.toString(), 'https://mobin-fanar-report.a-shams.workers.dev/issue-reports/');
    expect(r.headers['X-External-User-Id'], matches(RegExp(r'^m[0-9a-f]{20}$')));
    expect(r.headers['Origin'], 'https://mobin.app');
    expect(body['context'], {'surah': 2, 'ayah': 7});
    expect(body['contact_email'], 'reader@example.com');
    expect(body['asset_id'], isA<int>());
    expect(body['description'], startsWith('[بلاغ من تطبيق مبين للقرآن الكريم]\nالمشروع: المختصر في تفسير القرآن الكريم (العربية) (الأصل '));
    expect(body['description'], endsWith('\nالمستوى: الآية\nالموضع: سورة البقرة 2:7 · الصفحة 3\n\nخطأ مطبعي في الكلمة الثالثة'));
    expect(reader(tester).reportOpen, isFalse);
    expect(reader(tester).toastNow, 'وصل بلاغك إلى ناشر المحتوى عبر فنار، وسيصلك ردّه على بريدك. جزاك الله خيرًا.');
    expect(reader(tester).place, isNotNull); // (the place window stays)
  });

  testWidgets('nothing is sent without a description or with a wrong address; Fanar\'s refusals are said in words', (tester) async {
    final sent = await open(tester, status: 429, answer: const {'error_name': 'throttled', 'message': 'slow down'});
    await send(tester);
    expect(said(tester, 'rp-msg'), 'اكتب وصف الخطأ أولًا.');
    await tester.enterText(key('rp-text'), 'وصف الخطأ هنا');
    await tester.enterText(key('rp-email'), 'not an address');
    await send(tester);
    expect(said(tester, 'rp-msg'), 'البريد غير صحيح. صحّحه أو اتركه فارغًا.');
    expect(sent, isEmpty);
    await tester.enterText(key('rp-email'), '');
    await send(tester);
    expect(sent, hasLength(1));
    expect(said(tester, 'rp-msg'), 'أُرسلت بلاغات كثيرة في ساعة واحدة. انتظر قليلًا ثم أرسل، أو انسخ نص البلاغ.');
    expect(reader(tester).reportOpen, isTrue);
    // the device's back closes the report alone
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(reader(tester).reportOpen, isFalse);
    expect(reader(tester).place, isNotNull);
  });

  testWidgets('no go-between at the address (a 404 that is not Fanar\'s answer): said in words, not as a number', (tester) async {
    await open(tester, status: 404, raw: '<html>There is nothing here yet</html>');
    await tester.enterText(key('rp-text'), 'وصف الخطأ هنا');
    await send(tester);
    expect(said(tester, 'rp-msg'), 'خدمة إرسال البلاغات إلى فنار لم تُفعَّل بعد. انسخ نص البلاغ وأرسله إلى فريق فنار.');
  });
}
