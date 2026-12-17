import 'package:flutter/services.dart';

import 'page_data.dart';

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
}
