// A page of a print the app does not carry is made into a page file in another isolate: only the page's text may go there.
import 'dart:io';
import 'dart:isolate';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/mushaf/page_source.dart';

class Holder {
  final port = RawReceivePort(); // (as a client that holds open connections: it cannot be sent to another isolate)
  Future<String> fetch(String path) => File('test/fixtures/1405/${path.split('/').last}').readAsString();
}

void main() {
  test('a page of the 1405 print is made apart though the reader of the site cannot be sent', () async {
    final h = Holder();
    final read = PageSource.site('pages-1405', null, h.fetch);
    final d = await read(3);
    expect(d.lengthInBytes, greaterThan(1000));
    h.port.close();
  });
}
