// The reading screen, drawn and kept as pictures. docs/native/screens holds the web app's own screens of the same size
// (01-main.jpg, 02-main-dark.jpg) to compare them with.
import 'dart:ui';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/app.dart';

import 'support.dart';

void main() {
  setUpAll(loadFonts);

  for (final (name, page, brightness) in [
    ('page-001', 1, Brightness.light),
    ('page-001-dark', 1, Brightness.dark),
    ('page-002', 2, Brightness.light),
    ('page-003', 3, Brightness.light),
    ('page-176', 176, Brightness.light),
    ('page-604', 604, Brightness.light),
  ]) {
    testWidgets(name, (tester) async {
      debugDisableShadows = false; // the page number and the search button carry real shadows
      await pumpApp(tester, page: page, brightness: brightness);
      await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/$name.png'));
      debugDisableShadows = true;
    });
  }
}
