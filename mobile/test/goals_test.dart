// «الخطط والأهداف» in «مساحتي»: a reading plan of the week (its second day, the first wird done), three goals, and the
// form of a new plan; held to the web app's own pictures of the same activity on the same day (mobin.app, 18 Dec 2026).
// The wird's shade on the page, «هل أنهيت وردك؟», the reminders, a wird gone to, and the goals' ticks.
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/app.dart';
import 'package:mobin/data/ayat.dart';
import 'package:mobin/data/reminders.dart';
import 'package:mobin/mushaf/page_hits.dart';
import 'package:mobin/mushaf/page_painter.dart';
import 'package:mobin/mushaf/reader_screen.dart';
import 'package:mobin/space/space_window.dart';

import 'support.dart';

/// A canvas that keeps the colour of each rectangle drawn on it.
class _Rects implements Canvas {
  final of = <Rect, Color>{};
  @override
  void drawRect(Rect rect, Paint paint) => of[rect] = paint.color;
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

/// A phone that answers the question with these, one after another.
class _Asked extends NoReminders {
  _Asked(this.says, {this.let = false});
  final List<bool> says;
  final bool let;
  int asked = 0;
  @override
  Future<bool> ask() async => says[asked++];
  @override
  Future<bool> allowed() async => let;
}

void main() {
  setUpAll(loadFonts);
  ReaderScreenState reader(WidgetTester tester) => tester.state<ReaderScreenState>(find.byType(ReaderScreen));
  final now = DateTime(2026, 12, 18, 21).millisecondsSinceEpoch, day0 = DateTime(2026, 12, 16).millisecondsSinceEpoch;
  Map<String, dynamic> act({bool hl = true, bool rem = false}) => {
    's': {
      '${now - 3600000}': {
        't': now - 3600000,
        'd': 600,
        'k': 'r',
        'r': [
          [7, 19],
        ],
      },
      '${now - 7200000}': {
        't': now - 7200000,
        'd': 300,
        'k': 'h',
        'r': [
          [0, 6],
        ],
      },
    },
    'goals': [
      {'id': 'g1', 'kind': 'read', 'n': 20, 'per': 'day'},
      {'id': 'g2', 'kind': 'task', 'title': 'ضبط المتشابه', 'per': 'day'},
      {'id': 'g3', 'kind': 'hifz', 'n': 100, 'per': 'week', 'title': 'مراجعة'},
    ],
    'gd': {'g2': now - 1000},
    'plans': [
      {
        'id': 'p1',
        'kind': 'read',
        'tpl': 'week',
        'days': 0,
        'start': day0,
        'segs': [
          [0, 668],
          [669, 1363],
          [1364, 2028],
          [2029, 2931],
          [2932, 3787],
          [3788, 4629],
          [4630, 6235],
        ],
        'done': {'0': day0 + 50000000},
        'hl': hl,
        'n': 1,
        'rem': {'on': rem, 'at': '06:00'},
      },
    ],
  };

  Future<void> open(WidgetTester tester, {SpaceTab? tab, Map<String, dynamic>? activity, int page = 3, Reminders? reminders, AyatSource? ayat}) async {
    await pumpApp(tester, page: page, more: {'iqra-activity': jsonEncode(activity ?? act())}, clock: () => now, reminders: reminders, ayat: ayat);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    if (tab != null) {
      reader(tester).openSpace(tab);
      await tester.pumpAndSettle();
    }
  }

  testWidgets('goals-1', (tester) async {
    debugDisableShadows = false;
    await open(tester, tab: SpaceTab.goals);
    await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/goals-1.png'));
    // further down, as the web app's pictures were taken: 600 at a time
    final body = tester.state<ScrollableState>(find.descendant(of: find.byKey(const ValueKey('space-body-goals')), matching: find.byType(Scrollable)).first).position;
    for (var i = 2; i <= 3; i++) {
      body.jumpTo(((i - 1) * 600.0).clamp(0, body.maxScrollExtent));
      await tester.pumpAndSettle();
      await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/goals-$i.png'));
    }
    debugDisableShadows = true;
  });

  testWidgets('home-goals', (tester) async {
    debugDisableShadows = false;
    await open(tester, tab: SpaceTab.home, ayat: wholeAyat());
    // (the web app's picture was taken 132 down: the list kept where the other tab had been scrolled to)
    final body = tester.state<ScrollableState>(find.descendant(of: find.byKey(const ValueKey('space-body-home')), matching: find.byType(Scrollable)).first).position;
    body.jumpTo(132);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('resume-read')), findsOneWidget);
    await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/home-goals.png'));
    debugDisableShadows = true;
  });

  testWidgets('plan-form-1', (tester) async {
    debugDisableShadows = false;
    await open(tester, tab: SpaceTab.goals, activity: {});
    await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/plan-form-1.png'));
    debugDisableShadows = true;
  });

  for (final kind in const ['hifz', 'rev', 'mem']) {
    testWidgets('plan-form-$kind', (tester) async {
      debugDisableShadows = false;
      await open(tester, tab: SpaceTab.goals, activity: {});
      await tester.tap(find.byKey(const ValueKey('plan-kind')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('choice-$kind')));
      await tester.pumpAndSettle();
      await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/plan-form-$kind.png'));
      debugDisableShadows = true;
    });
  }

  testWidgets('a task goal is ticked and unticked; a ready goal is added and taken away', (tester) async {
    await open(tester, tab: SpaceTab.goals);
    await tester.ensureVisible(find.byKey(const ValueKey('goal-tick-g2')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('goal-tick-g2')));
    await tester.pumpAndSettle();
    expect(reader(tester).mine.goals.length, 3);
    expect((reader(tester).mine.activity['gd'] as Map).containsKey('g2'), isFalse);
    await tester.tap(find.byKey(const ValueKey('goal-tick-g2')));
    await tester.pumpAndSettle();
    expect((reader(tester).mine.activity['gd'] as Map).containsKey('g2'), isTrue);
    final ready = find.byKey(const ValueKey('goal-ready-حفظ ٥ آيات كل يوم'));
    await tester.ensureVisible(ready);
    await tester.pumpAndSettle();
    await tester.tap(ready);
    await tester.pumpAndSettle();
    final goals = reader(tester).mine.goals;
    expect(goals.length, 4);
    expect(goals.last['kind'], 'hifz');
    final del = find.byKey(ValueKey('goal-del-${goals.last['id']}'));
    await tester.ensureVisible(del);
    await tester.pumpAndSettle();
    await tester.tap(del);
    await tester.pumpAndSettle();
    expect(reader(tester).mine.goals.length, 3);
  });

  // a plan of three wirds, the second from Al-Baqarah 1 (page 2) to Al-Baqarah 16 (page 3)
  Map<String, dynamic> short({bool hl = true}) => {
    ...act(hl: hl),
    'plans': [
      {
        ...(act()['plans'] as List).first as Map<String, dynamic>,
        'segs': [
          [0, 6],
          [7, 22],
          [23, 6235],
        ],
        'hl': hl,
      },
    ],
  };

  testWidgets('today\'s wird is shaded on its page; at its end, after 8 seconds, «هل أنهيت وردك؟» marks it done', (tester) async {
    await open(tester, page: 2, activity: short());
    expect(reader(tester).litOf(2).wird, containsAll(['2:1', '2:5']));
    expect(reader(tester).litOf(1).wird, isEmpty);
    expect(reader(tester).litOf(3).wird, containsAll(['2:6', '2:16']));
    expect(reader(tester).litOf(4).wird, isEmpty);
    await tester.pump(const Duration(seconds: 9));
    expect(find.byKey(const ValueKey('wird-ask')), findsNothing);
    reader(tester).go(1);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 9));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('wird-ask')), findsOneWidget);
    debugDisableShadows = false;
    await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/wird-ask.png'));
    debugDisableShadows = true;
    await tester.tap(find.byKey(const ValueKey('wird-yes')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('wird-ask')), findsNothing);
    final pl = reader(tester).mine.planOf('read')!;
    expect((pl['done'] as Map).keys.toSet(), {'0', '1'});
    // the shade goes on to the next wird
    expect(reader(tester).litOf(3).wird, isEmpty);
    expect(reader(tester).litOf(4).wird, contains('2:17'));
  });

  // (the note's colour was left on the ayah's number alone while its ayah was in the day's wird: Ahmad, 24 Dec 2026)
  testWidgets('a note is shaded over the wird: the whole ayah, or the word it is on', (tester) async {
    await open(tester, page: 2, activity: short());
    final painter = tester.widgetList<CustomPaint>(find.byType(CustomPaint)).map((w) => w.painter).whereType<PagePainter>().first;
    const note = Color(0xFFF2C200);
    final page = painter.page, layout = painter.layout;
    final noted = PagePainter(
      page,
      layout,
      painter.colors,
      const PageLit(
        wird: {'2:1', '2:2', '2:3'},
        ground: PageGround(noted: {'ayah:2:2': note, 'word:2:3:1': note}),
      ),
    );
    final canvas = _Rects();
    noted.paint(canvas, const Size(400, 600));
    final hits = PageHits.of(page, layout);
    expect(hits.words.where((w) => w.ayah == '2:2'), isNotEmpty);
    for (final w in hits.words.where((w) => const {'2:1', '2:2', '2:3'}.contains(w.ayah))) {
      final want = w.ayah == '2:2' ? .42 : (w.word == '2:3:1' ? .62 : .09);
      expect(canvas.of[w.rect]?.a, closeTo(want, .005), reason: w.word);
    }
  });

  testWidgets('no shade when the plan says so', (tester) async {
    await open(tester, page: 2, activity: short(hl: false));
    expect(reader(tester).litOf(2).wird, isEmpty);
  });

  testWidgets('a reminder turned on is set on the phone with the current wird', (tester) async {
    final rem = NoReminders();
    await open(tester, tab: SpaceTab.goals, reminders: rem);
    final tick = find.byKey(const ValueKey('plan-rem-read'));
    await tester.ensureVisible(tick);
    await tester.pumpAndSettle();
    await tester.tap(tick);
    await tester.pumpAndSettle();
    expect(rem.set_.length, 1);
    expect(rem.set_.single.title, 'وردك من ختمة تلاوة');
    expect(rem.set_.single.body, startsWith('الورد ٢ من ٧: من المائدة ١ (ص ١٠٦)'));
    expect((rem.set_.single.hour, rem.set_.single.minute), (6, 0));
    expect(rem.set_.single.page, 106);
  });

  group('after «ابدأ الخطة»', () {
    Future<void> tap(WidgetTester tester, Finder f) async {
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    Future<void> start(WidgetTester tester, Reminders rem) async {
      await open(tester, tab: SpaceTab.goals, activity: {}, reminders: rem);
      final go = find.byKey(const ValueKey('plan-start-go'));
      await tester.ensureVisible(go);
      await tester.pumpAndSettle();
      await tap(tester, go);
    }

    final yes = find.byKey(const ValueKey('rem-step-yes')), no = find.byKey(const ValueKey('rem-step-no'));

    testWidgets('«نعم», the time, the phone\'s leave: the reminder is set', (tester) async {
      final rem = _Asked([true]);
      await start(tester, rem);
      expect(find.text('هل تريد الإشعار بالورد اليومي؟'), findsOneWidget);
      expect(reader(tester).mine.planOf('read'), isNotNull);
      await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/rem-step.png'));
      await tap(tester, yes);
      expect(find.text('متى يصلك الإشعار كل يوم؟'), findsOneWidget);
      // back from the time: the question again
      await tap(tester, find.text('رجوع'));
      await tap(tester, yes);
      await tap(tester, find.text('التالي'));
      expect(find.text('فعّل الإشعارات على هاتفك'), findsOneWidget);
      expect(rem.asked, 0);
      await tap(tester, yes);
      expect(rem.asked, 1);
      expect((rem.set_.single.hour, rem.set_.single.minute), (6, 0));
      expect(reader(tester).mine.planOf('read')!['rem'], {'on': true, 'at': '06:00'});
    });

    testWidgets('«لا»: the plan goes on with no reminder, and the phone is not asked', (tester) async {
      final rem = _Asked([true]);
      await start(tester, rem);
      await tap(tester, no);
      expect(find.byKey(const ValueKey('rem-step')), findsNothing);
      expect(reader(tester).mine.planOf('read')!['rem'], isNull);
      expect((rem.asked, rem.set_.length), (0, 0));
    });

    testWidgets('the leave there already: no third step', (tester) async {
      final rem = _Asked([], let: true);
      await start(tester, rem);
      await tap(tester, yes);
      await tap(tester, find.text('التالي'));
      expect(find.byKey(const ValueKey('rem-step')), findsNothing);
      expect((rem.asked, rem.set_.length), (0, 1));
    });

    testWidgets('refused: where to allow it, then set once allowed', (tester) async {
      final rem = _Asked([false, true]);
      await start(tester, rem);
      await tap(tester, yes);
      await tap(tester, find.text('التالي'));
      await tap(tester, yes);
      expect(find.text('الإشعارات ممنوعة لمبين على هذا الهاتف'), findsOneWidget);
      expect(rem.set_, isEmpty);
      await tap(tester, yes);
      expect(rem.set_.length, 1);
    });
  });

  testWidgets('«ابدأ الورد» of a reading plan goes to the first ayah of the wird', (tester) async {
    await open(tester, tab: SpaceTab.goals);
    await tester.tap(find.byKey(const ValueKey('plan-go-read')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('space')), findsNothing);
    expect(reader(tester).lit.ayahs, {'5:1'});
  });
}
