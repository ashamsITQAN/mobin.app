import 'dart:io';
import 'dart:isolate';

import 'package:flutter/services.dart';

import 'page_data.dart';
import 'svg_pages.dart';

/// Where the pages come from. The app's own are in its bundle (assets/pages/NNN.mbn, built by tool/assets.sh).
class PageSource {
  PageSource([this._read]);
  final Future<ByteData> Function(int page)? _read;
  final _cache = <int, Future<MushafPage>>{}; // in the order asked for
  final _ready = <int, MushafPage>{}; // those of them already read

  /// The page if it has been read already: a page turned to is drawn at once, with no word of waiting in between.
  MushafPage? peek(int n) => _ready[n];

  Future<MushafPage> page(int n) {
    final hit = _cache.remove(n);
    final f = hit ?? _load(n);
    _cache[n] = f; // the most recently asked for is kept longest
    if (_cache.length > 8) _ready.remove(_cache.keys.first);
    if (_cache.length > 8) _cache.remove(_cache.keys.first);
    return f;
  }

  Future<MushafPage> _load(int n) async {
    try {
      final d = await (_read ?? _bundled)(n);
      final p = MushafPage.parse(d.buffer.asUint8List(d.offsetInBytes, d.lengthInBytes));
      if (_cache.containsKey(n)) _ready[n] = p;
      return p;
    } catch (e) {
      _cache.remove(n); // asked again, it is read again
      rethrow;
    }
  }

  static Future<ByteData> _bundled(int n) => rootBundle.load('assets/pages/${n.toString().padLeft(3, '0')}.mbn');

  /// The pages of a print the app does not carry (pages-1405): each read from the site as the web app reads it, the
  /// first time it is shown, made into the app's own page file and kept on the phone in [kept].
  static Future<ByteData> Function(int n) site(String dir, Directory? kept, Future<String> Function(String path) fetch, {bool apart = true}) => (n) async {
    final name = n.toString().padLeft(3, '0'), file = kept == null ? null : File('${kept.path}/$dir/$name.mbn');
    if (file != null && await file.exists()) return ByteData.sublistView(await file.readAsBytes());
    final svg = await fetch('$dir/$name.svg'), bytes = apart ? await Isolate.run(() => mbnOf(svg)) : mbnOf(svg); // (made apart from the screen's work)
    if (file != null) {
      try {
        await file.parent.create(recursive: true);
        final part = File('${file.path}.part');
        await part.writeAsBytes(bytes, flush: true);
        await part.rename(file.path);
      } catch (_) {
        // (not kept: read from the site again next time)
      }
    }
    return ByteData.sublistView(bytes);
  };
}
