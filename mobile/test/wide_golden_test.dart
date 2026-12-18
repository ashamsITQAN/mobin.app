// The reading screen on a wide screen, drawn and kept as pictures: a phone held sideways (one page in a box, as wide
// as 620, that scrolls, under the slim bar with the app's name and the search box) and a tablet. Held to the web
// app's own pictures of the same sizes (mobin.app, 18 Dec 2026).
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/app.dart';

import 'support.dart';

void main() {
  setUpAll(loadFonts);
  for (final (name, size) in const [('wide-phone-003', Size(844, 390)), ('wide-phone2-003', Size(932, 430))]) {
    testWidgets(name, (tester) async {
      debugDisableShadows = false;
      await pumpApp(tester, page: 3, size: size, more: {'iqra-wmark': ''});
      await expectLater(find.byType(MobinApp), matchesGoldenFile('goldens/$name.png'));
      debugDisableShadows = true;
    });
  }
}
