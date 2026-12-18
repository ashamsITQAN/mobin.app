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
  for (final (name, page, brightness, mark) in [
    ('page-001', 1, Brightness.light, null),
    ('page-001-dark', 1, Brightness.dark, null),
    ('page-002', 2, Brightness.light, null),
    ('page-003', 3, Brightness.light, null),
    ('page-176', 176, Brightness.light, null),
    ('page-604', 604, Brightness.light, null),
    ('page-003-mut', 3, Brightness.light, 'mut'),
    ('page-003-qir', 3, Brightness.light, 'qir'),
    ('page-003-tajweed', 3, Brightness.light, 'tj'),
    ('page-003-tajweed-dark', 3, Brightness.dark, 'tj'),
    ('page-001-tajweed', 1, Brightness.light, 'tj'),
  ]) {
    testWidgets(name, (tester) async {
      debugDisableShadows = false; // the page number and the search button carry real shadows
      await pumpApp(tester, page: page, brightness: brightness, more: {'iqra-wmark': ?mark});
      await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/$name.png'));
      debugDisableShadows = true;
    });
  }
}
