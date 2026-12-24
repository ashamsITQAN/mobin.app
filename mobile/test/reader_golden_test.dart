// The reading screen, drawn and kept as pictures. docs/native/screens holds the web app's own screens of the same size
// (01-main.jpg, 02-main-dark.jpg) to compare them with.
import 'dart:ui';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/app.dart';

import 'support.dart';

void main() {
  setUpAll(loadFonts);

  // («تمييز الكلمات»: the ghareeb until the reader chooses; then the recurring phrases, the words the readers differ
  // on, and the hukums of tajweed letter by letter, each held against the web app's page in the same colours)
  // («التفصيل الموضوعي»: every subject shaded in one of two colours in turn, a bar before its first word, at the three
  // strengths; held against the web app's page the same way)
  for (final (name, page, brightness, more) in <(String, int, Brightness, Map<String, Object>)>[
    ('page-001', 1, Brightness.light, {}),
    ('page-001-dark', 1, Brightness.dark, {}),
    ('page-002', 2, Brightness.light, {}),
    ('page-003', 3, Brightness.light, {}),
    ('page-176', 176, Brightness.light, {}),
    ('page-604', 604, Brightness.light, {}),
    ('page-003-mut', 3, Brightness.light, {'iqra-wmark': 'mut'}),
    ('page-003-qir', 3, Brightness.light, {'iqra-wmark': 'qir'}),
    ('page-003-tajweed', 3, Brightness.light, {'iqra-wmark': 'tj'}),
    ('page-003-tajweed-dark', 3, Brightness.dark, {'iqra-wmark': 'tj'}),
    ('page-001-tajweed', 1, Brightness.light, {'iqra-wmark': 'tj'}),
    // (a printed mushaf's way of colouring, by day and by night: the paper colours, lightened on the dark page)
    ('page-003-tajweed-dar', 3, Brightness.light, {'iqra-wmark': 'tj', 'iqra-tjscheme': 'dar-al-maarifa'}),
    ('page-003-tajweed-dar-dark', 3, Brightness.dark, {'iqra-wmark': 'tj', 'iqra-tjscheme': 'dar-al-maarifa'}),
    ('page-003-topics', 3, Brightness.light, {'iqra-wmark': '', 'iqra-topics': '1'}),
    ('page-003-topics-quiet', 3, Brightness.light, {'iqra-wmark': '', 'iqra-topics': '1', 'iqra-tpi': '1'}),
    ('page-003-topics-strong', 3, Brightness.light, {'iqra-wmark': '', 'iqra-topics': '1', 'iqra-tpi': '3'}),
    ('page-003-topics-dark', 3, Brightness.dark, {'iqra-wmark': '', 'iqra-topics': '1'}),
    ('page-001-topics', 1, Brightness.light, {'iqra-wmark': '', 'iqra-topics': '1'}),
  ]) {
    testWidgets(name, (tester) async {
      debugDisableShadows = false; // the page number and the search button carry real shadows
      await pumpApp(tester, page: page, brightness: brightness, more: more);
      await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/$name.png'));
      debugDisableShadows = true;
    });
  }
}
