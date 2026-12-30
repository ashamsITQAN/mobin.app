// «القارئ المفضل» in the settings' «التسميع والتلاوة» (Ahmad, 30 Dec 2026), held to the web app's #set-favrec.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobin/app.dart';
import 'package:mobin/audio/player.dart';
import 'package:mobin/mushaf/reader_screen.dart';
import 'package:mobin/settings/settings_sheet.dart';
import 'package:mobin/ui/exact_text.dart';

import 'support.dart';

void main() {
  ReaderScreenState reader(WidgetTester tester) => tester.state<ReaderScreenState>(find.byType(ReaderScreen));
  setUpAll(loadFonts);
  Finder at(String k) => find.byKey(ValueKey(k));
  Future<void> press(WidgetTester t, String k) async {
    await t.ensureVisible(at(k));
    await t.pumpAndSettle();
    await t.tap(at(k));
    await t.pumpAndSettle();
  }

  Future<void> open(WidgetTester t) async {
    reader(t).setSettings(true);
    await t.pumpAndSettle();
    t.widget<SettingsSheet>(find.byType(SettingsSheet)).onTab(SettingsTab.recite);
    await t.pumpAndSettle();
  }

  String name(WidgetTester t) => t.widget<ExactText>(find.descendant(of: at('set-favrec'), matching: find.byType(ExactText)).first).text;
  Map<String, Object> kept(String last, [String? fav]) => {
    'iqra-hifz': jsonEncode({'reciter': last}),
    'iqra-favrec': ?fav,
  };

  testWidgets('the favourite is chosen from the list, is heard from then on, and another on the way does not change it', (tester) async {
    await pumpApp(tester, page: 3, more: kept('11'));
    final r = reader(tester);
    expect(r.recital.hz.reciter, '11');
    await open(tester);
    expect(name(tester), 'آخر قارئ استمعت إليه');
    await press(tester, 'set-favrec');
    await press(tester, 'rp-135');
    expect(r.widget.store.get('favrec', ''), '135');
    expect(r.recital.hz.reciter, '135');
    expect(Hz.read(r.widget.store).reciter, '135');
    r.recital.keep(r.recital.hz.copyWith(reciter: '11'));
    await press(tester, 'opt-tsmark'); // (another setting changed does not bring him back)
    expect(r.recital.hz.reciter, '11');
    expect(r.widget.store.get('favrec', ''), '135');
    await press(tester, 'set-favrec');
    await press(tester, 'rp-');
    expect(r.widget.store.get('favrec', 'x'), '');
    expect(r.recital.hz.reciter, '11');
  });

  testWidgets('the next opening begins with him', (tester) async {
    await pumpApp(tester, page: 3, more: kept('11', '135'));
    expect(reader(tester).recital.hz.reciter, '135');
    await open(tester);
    expect(name(tester), isNot('آخر قارئ استمعت إليه'));
  });

  testWidgets('the star in the list of a listening: he stands first and in sight, and who is heard now is not changed', (tester) async {
    await pumpApp(tester, page: 3, more: kept('11'));
    final r = reader(tester);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    r.openListenNow();
    await tester.pumpAndSettle();
    await press(tester, 'ln-reciter');
    expect(find.text('المفضل'), findsNothing);
    await press(tester, 'star-135');
    expect(find.text('المفضل'), findsOneWidget);
    expect(r.widget.store.get('favrec', ''), '135');
    expect(r.recital.hz.reciter, '11');
    // above the list that moves, so it is always in sight
    expect(find.descendant(of: at('rp-list'), matching: at('rp-135')), findsNothing);
    expect(tester.getTopLeft(at('rp-135')).dy, lessThan(tester.getTopLeft(at('rp-11')).dy));
    await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/reciters-star.png'));
    await press(tester, 'star-135');
    expect(r.widget.store.get('favrec', 'x'), '');
    expect(find.descendant(of: at('rp-list'), matching: at('rp-135')), findsOneWidget);
    await press(tester, 'star-135');
    await press(tester, 'rp-135');
    expect(r.recital.hz.reciter, '135');
    expect(at('rp-list'), findsNothing);
  });
}
