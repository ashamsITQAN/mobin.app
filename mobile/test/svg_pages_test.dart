// The 1405 print's pages, read from the site as SVG, are made into the app's page files exactly as tool/pages.py makes
// them (the files beside each SVG are pages.py's own).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/data/edition.dart';
import 'package:mobin/data/meta.dart';
import 'package:mobin/mushaf/page_data.dart';
import 'package:mobin/mushaf/svg_pages.dart';

import 'support.dart';

void main() {
  for (final n in ['003', '121']) {
    test('page $n of 1405 is made byte for byte as pages.py makes it', () {
      final made = mbnOf(File('test/fixtures/1405/$n.svg').readAsStringSync()), want = File('test/fixtures/1405/$n.mbn').readAsBytesSync();
      expect(made.length, want.length);
      var first = -1;
      for (var i = 0; i < want.length; i++) {
        if (made[i] != want[i]) {
          first = i;
          break;
        }
      }
      expect(first, -1);
      final page = MushafPage.parse(made);
      expect(page.number, int.parse(n));
    });
  }

  test("the 1405 print: an ayah's content is found in the current print's files, and its own page in its own index", () {
    final printed = fixtureMeta(), old = Meta.parse(File('test/fixtures/1405/meta-1405.json').readAsStringSync()), ed = Edition('1405', old, printed);
    // page 121 of 1405 begins with 5:77, which the current print has on its page 120
    expect(ed.filedAt('5:77', 121), 120);
    expect(ed.filedAt('5:78', 121), 121);
    expect(ed.filedAt('5:77:3', 121), 120);
    expect(ed.filedPages(121), [120, 121]);
    expect(ed.filedPages(3), [3]);
    expect(ed.pageOf('5:77'), 121);
    expect(ed.pageOf('5:76'), 120);
    expect(Edition('1439', printed, printed).filedAt('5:77', 121), 121);
  });
}
