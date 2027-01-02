// The welcome round, «جديد في «مبين»», and the settings' «جديد التطبيق» and «تواصل معنا», as the web app's #welcome,
// #news, paintNewsAll and #ct-form. Held to the web app's own pictures.
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobin/app.dart';
import 'package:mobin/data/place.dart';
import 'package:mobin/mushaf/reader_screen.dart';
import 'package:mobin/settings/settings_sheet.dart';
import 'package:mobin/sheet/note_card.dart';
import 'package:mobin/ui/exact_text.dart';
import 'package:mobin/data/news.dart';
import 'package:mobin/data/news_entry.dart';
import 'package:mobin/ui/news_window.dart';
import 'package:mobin/ui/welcome.dart';

import 'support.dart';

void main() {
  setUpAll(loadFonts);
  ReaderScreenState reader(WidgetTester tester) => tester.state<ReaderScreenState>(find.byType(ReaderScreen));
  Finder key(String k) => find.byKey(ValueKey(k));
  String said(WidgetTester tester, String k) => tester.widget<ExactText>(key(k)).text;
  const quiet = {'iqra-wmark': '', 'iqra-apptour': '9', 'iqra-tstour': '9'};

  Future<void> settle(WidgetTester tester) async {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
  }

  group('the welcome round', () {
    for (final (name, at) in const [('wl-0', 0), ('wl-1', 1), ('wl-6', 6)]) {
      testWidgets(name, (tester) async {
        debugDisableShadows = false;
        await pumpApp(tester, page: 3, more: quiet);
        reader(tester).showWelcome(at);
        await settle(tester);
        await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/$name.png'));
        debugDisableShadows = true;
      });
    }

    testWidgets('page by page: «ابدأ», «التالي», «السابق»; «تخطَّ» ends it and the buttons are not shown', (tester) async {
      await pumpApp(tester, page: 3, more: quiet);
      final r = reader(tester);
      r.showWelcome();
      await settle(tester);
      expect(said(tester, 'wl-n'), '١ من ٧');
      expect(key('wl-try'), findsNothing); // (the first page has nothing to try)
      await tester.tap(find.text('ابدأ'));
      await settle(tester);
      expect(r.welcomeAt, 1);
      expect(said(tester, 'wl-title'), 'اقرأ وتدبّر');
      await tester.tap(find.text('السابق'));
      await settle(tester);
      expect(r.welcomeAt, 0);
      await tester.tap(find.text('تخطَّ'));
      await settle(tester);
      expect(r.welcomeOpen, isFalse);
      expect(r.tours.on, isFalse);
      expect(r.widget.store.get('apptour', ''), '1');
      expect(r.widget.store.get('welcome', ''), '1');
    });

    testWidgets('«تعرّف على الأزرار» on the last page: the round of the buttons follows', (tester) async {
      await pumpApp(tester, page: 3, more: quiet);
      final r = reader(tester);
      r.showWelcome(6);
      await settle(tester);
      await tester.tap(find.text('تعرّف على الأزرار'));
      await settle(tester);
      expect(r.welcomeOpen, isFalse);
      expect(r.tours.on, isTrue);
      r.tours.end();
      await settle(tester);
    });

    testWidgets('«جرّبه» opens the service; «أكمل الجولة ←» closes it and goes on to the next page', (tester) async {
      await pumpApp(tester, page: 3, more: quiet);
      final r = reader(tester);
      r.showWelcome(1);
      await settle(tester);
      await tester.tap(key('wl-try'));
      await settle(tester);
      await settle(tester);
      expect(r.welcomeOpen, isFalse);
      expect(r.page, 42);
      expect(r.place?.ayah, '2:255');
      expect(r.level, Level.ayah);
      expect(r.resumeShown, isTrue);
      await tester.tap(key('wl-resume'));
      await settle(tester);
      expect(r.place, isNull);
      expect(r.welcomeAt, 2);
      expect(r.resumeShown, isFalse);
      // the reader's notes on the first ayah of the page read
      r.showWelcome(5);
      await settle(tester);
      await tester.tap(key('wl-try'));
      await settle(tester);
      expect(r.place?.ayah, '2:253');
      expect(find.byType(NoteCard), findsOneWidget);
    });

    testWidgets('a first visit greets with the round, and counts every new thing as seen', (tester) async {
      await pumpApp(tester, page: 3, more: const {'iqra-wmark': ''}, greet: true);
      final r = reader(tester);
      await tester.pump(const Duration(seconds: 2));
      await settle(tester);
      expect(r.welcomeAt, 0);
      expect(r.widget.store.get('news', ''), '$newsTop');
      // the device's back closes it, as «تخطَّ»
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(r.welcomeOpen, isFalse);
      expect(r.widget.store.get('apptour', ''), '1');
    });
  });

  group('what is new', () {
    testWidgets('news-1', (tester) async {
      debugDisableShadows = false;
      await pumpApp(tester, page: 3, more: {...quiet, 'iqra-news': '40', 'iqra-welcome': '1'}, greet: true);
      await tester.pump(const Duration(seconds: 2));
      await settle(tester);
      expect(reader(tester).newsOpen, isTrue);
      await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/news-1.png'));
      debugDisableShadows = true;
    });

    testWidgets('one thing to a page, «تم» on the last; then counted as seen', (tester) async {
      final since = news.map((x) => x.n).firstWhere((n) => newsSince(n).length >= 3); // (fixes and designs do not count: far enough back for three features)
      await pumpApp(tester, page: 3, more: {...quiet, 'iqra-news': '$since'});
      final n = newsSince(since).length; // (an entry may hold more than one)
      expect(n, inInclusiveRange(3, 9));
      String digit(int v) => String.fromCharCode(0x660 + v);
      final r = reader(tester);
      r.showNews();
      await settle(tester);
      expect(said(tester, 'news-n'), '١ من ${digit(n)}');
      for (var i = 1; i < n; i++) {
        await tester.tap(find.text('التالي'));
        await settle(tester);
      }
      expect(said(tester, 'news-n'), '${digit(n)} من ${digit(n)}');
      await tester.tap(find.text('تم'));
      await settle(tester);
      expect(r.newsOpen, isFalse);
      expect(r.widget.store.get('news', ''), '$newsTop');
      r.showNews();
      await settle(tester);
      expect(r.newsOpen, isFalse); // (nothing new)
      expect(newsSince(0, all: true).length, greaterThan(50));
    });

    testWidgets('«حول التطبيق» at the head of «جديد التطبيق» says the app\'s number', (tester) async {
      expect(versionWords('1.0.0', '103', 'mobin.app'), '١.٠.٠ (١٠٣)');
      expect(versionWords('0.1.0', '57', 'mobin.app.preview'), '٠.١.٠ (٥٧) · نسخة تجريبية');
      await pumpApp(tester, page: 3, more: quiet, version: versionWords('1.0.0', '103', 'mobin.app'));
      reader(tester).setSettings(true);
      await settle(tester);
      tester.widget<SettingsSheet>(find.byType(SettingsSheet)).onTab(SettingsTab.news);
      await settle(tester);
      final said = [for (final e in find.descendant(of: find.byKey(const ValueKey('news-about')), matching: find.byType(ExactText)).evaluate()) (e.widget as ExactText).text];
      expect(said, ['حول التطبيق', 'مبين – القرآن الكريم', 'نسخة الجوال · رقم الإصدار: ١.٠.٠ (١٠٣)', 'تعرّف على مبين، والمصادر، وكيف بُني التطبيق ←']);
    });

    testWidgets('set-news', (tester) async {
      await pumpApp(tester, page: 3, more: quiet, version: versionWords('1.0.0', '104', 'mobin.app'));
      reader(tester).setSettings(true);
      await settle(tester);
      tester.widget<SettingsSheet>(find.byType(SettingsSheet)).onTab(SettingsTab.news);
      await settle(tester);
      expect(reader(tester).widget.store.get('news', ''), '$newsTop');
      await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/set-news.png'));
    });

    testWidgets('the last seven things, and «المزيد» for what came before them', (tester) async {
      await pumpApp(tester, page: 3, more: quiet);
      reader(tester).setSettings(true);
      await settle(tester);
      void tab(SettingsTab t) => tester.widget<SettingsSheet>(find.byType(SettingsSheet)).onTab(t);
      int shown() => find.descendant(of: find.byKey(const ValueKey('news-all')), matching: find.byType(NewsCard)).evaluate().length;
      tab(SettingsTab.news);
      await settle(tester);
      expect(shown(), 7);
      final more = find.byKey(const ValueKey('news-more'));
      await tester.ensureVisible(more);
      await settle(tester);
      await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/set-news-more.png'));
      await tester.tap(more);
      await settle(tester);
      expect(shown(), 27);
      while (more.evaluate().isNotEmpty) {
        await tester.ensureVisible(more);
        await settle(tester);
        await tester.tap(more);
        await settle(tester);
      }
      expect(shown(), newsCount);
      tab(SettingsTab.look);
      await settle(tester);
      tab(SettingsTab.news);
      await settle(tester);
      expect(shown(), 7);
    });

    test('the window at the opening tells of new features only', () {
      expect([for (final x in newsSince(67)) x.title], ['شارك التطبيق', 'إظهار إطار رقم الصفحة أو إخفاؤه', 'زخرفة المصحف', 'التجويد الملوّن في مصحف ١٤٠٥', 'القارئ المفضل', 'الشريط أسفل الشاشة إن شئت', 'مفتاح الصفحة التالية']);
      expect(
        newsSince(
          68,
          from: const [
            NewsEntry(69, '', [('إصلاح', 'وصف')], {0}),
          ],
        ),
        isEmpty,
      );
      expect(newsSince(0, all: true), hasLength(newsCount));
    });
  });

  group('«تواصل معنا»', () {
    Future<(List<http.Request>, List<Uri>)> open(
      WidgetTester tester, {
      int status = 200,
      Map<String, dynamic> answer = const {'ok': true, 'id': 'abcd1234', 'key': 'k20'},
      Map<String, Object> more = const {},
    }) async {
      final sent = <http.Request>[], opened = <Uri>[];
      await pumpApp(
        tester,
        page: 3,
        more: {...quiet, 'iqra-author': 'أحمد', ...more},
        openLink: opened.add,
        web: MockClient((r) async {
          sent.add(r);
          return http.Response.bytes(utf8.encode(jsonEncode(answer)), status, headers: {'content-type': 'application/json'});
        }),
      );
      reader(tester).setSettings(true);
      await settle(tester);
      tester.widget<SettingsSheet>(find.byType(SettingsSheet)).onTab(SettingsTab.contact);
      await settle(tester);
      return (sent, opened);
    }

    testWidgets('set-contact', (tester) async {
      await open(tester);
      await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/set-contact.png'));
    });

    testWidgets('set-contact-mine', (tester) async {
      await open(
        tester,
        more: {
          'iqra-myreqs': jsonEncode([
            {'id': 'abcd1234', 'key': 'k', 'type': 'bug', 'title': 'الصفحة لا تنقلب', 't': 1766000000000},
            {'id': 'efgh5678', 'key': 'k2', 'type': 'dev', 'title': 'إضافة تفسير جديد', 't': 1765900000000},
          ]),
        },
      );
      await tester.drag(find.byKey(const PageStorageKey('settings-contact')), const Offset(0, -2000));
      await settle(tester);
      await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/set-contact-mine.png'));
      await tester.tap(find.textContaining('الصفحة لا تنقلب'));
    });

    testWidgets('checked before it goes; sent as the site sends it; kept under «رسائلي»', (tester) async {
      final (sent, opened) = await open(tester);
      Future<void> send() async {
        await tester.ensureVisible(key('ct-send'));
        await tester.tap(key('ct-send'));
        await settle(tester);
      }

      await send();
      expect(said(tester, 'ct-msg'), 'اكتب عنوانًا للرسالة.');
      await tester.enterText(key('ct-title'), 'الصفحة لا تنقلب');
      await send();
      expect(said(tester, 'ct-msg'), 'اكتب التفاصيل.');
      await tester.enterText(key('ct-body'), 'أسحب الصفحة فلا تنقلب.');
      await send();
      expect(said(tester, 'ct-msg'), 'اكتب بريدًا إلكترونيًّا صحيحًا ليصلك الرد.');
      expect(sent, isEmpty);
      await tester.ensureVisible(key('ct-bug'));
      await tester.tap(key('ct-bug'));
      await settle(tester);
      expect(said(tester, 'ct-help'), 'شيء لا يعمل كما ينبغي. اذكر ما فعلته، وما توقّعته، وما حدث.');
      expect(key('ct-env'), findsOneWidget);
      await tester.enterText(key('ct-email'), 'reader@example.com');
      await send();
      expect(sent, hasLength(1));
      final r = sent.single, body = jsonDecode(r.body) as Map<String, dynamic>;
      expect(r.url.toString(), 'https://mobin-stats.a-shams.workers.dev/req');
      expect(r.headers['Origin'], 'https://mobin.app');
      expect(body['type'], 'bug');
      expect(body['title'], 'الصفحة لا تنقلب');
      expect(body['email'], 'reader@example.com');
      expect(body['name'], 'أحمد');
      expect(body['env'], endsWith(' · 390×844 · الصفحة 3'));
      expect(find.textContaining('وصلت رسالتك، جزاك الله خيرًا.', findRichText: true), findsOneWidget);
      expect(key('ct-mine-0'), findsOneWidget);
      final kept = jsonDecode(reader(tester).widget.store.get('myreqs', '[]')) as List;
      expect(kept.single['id'], 'abcd1234');
      expect(tester.widget<SettingsSheet>(find.byType(SettingsSheet)).tab, SettingsTab.contact);
      expect(opened, isEmpty);
    });

    testWidgets('too many messages today: said in words', (tester) async {
      final (sent, _) = await open(tester, status: 429, answer: const {'ok': false, 'why': 'busy'});
      await tester.enterText(key('ct-title'), 'عنوان');
      await tester.enterText(key('ct-body'), 'تفاصيل');
      await tester.enterText(key('ct-email'), 'a@b.co');
      await tester.ensureVisible(key('ct-send'));
      await tester.tap(key('ct-send'));
      await settle(tester);
      expect(sent, hasLength(1));
      expect(said(tester, 'ct-msg'), 'وصلنا اليوم رسائل كثيرة. أعد المحاولة غدًا.');
    });
  });

  test('the news is the site\'s, word for word', () {
    expect(newsTop, 80);
    expect(newsDays().first.$1, '٢ يناير ٢٠٢٧');
    expect(welcomePages, hasLength(7));
  });
}
