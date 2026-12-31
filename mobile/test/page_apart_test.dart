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

  test('a page of 1405 kept from before the print changed on the site is read again, or shown as kept with no connection', () async {
    final kept = await Directory.systemTemp.createTemp('kept'), f = File('${kept.path}/pages-1405/121.mbn');
    addTearDown(() => kept.delete(recursive: true));
    await f.create(recursive: true);
    await f.writeAsBytes([1, 2, 3]);
    final before = DateTime.utc(2026, 12, 30), svg = await File('test/fixtures/1405/121.svg').readAsString();
    await f.setLastModified(before);
    var asked = 0;
    expect((await PageSource.site('pages-1405', kept, (_) async => throw const SocketException('none'), apart: false)(121)).lengthInBytes, 3);
    final read = PageSource.site('pages-1405', kept, (_) async => ++asked > 0 ? svg : '', apart: false, renewed: DateTime.utc(2026, 12, 31));
    expect((await read(121)).lengthInBytes, greaterThan(1000));
    expect((await read(121)).lengthInBytes, greaterThan(1000));
    expect(asked, 1);
  });
}
