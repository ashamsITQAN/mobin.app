import 'package:flutter/services.dart';

import 'page_data.dart';

/// Where the pages come from. The app's own are in its bundle (assets/pages/NNN.mbn, built by tool/assets.sh).
class PageSource {
  PageSource([this._read]);
  final Future<ByteData> Function(int page)? _read;
  final _cache = <int, Future<MushafPage>>{}; // in the order asked for

  Future<MushafPage> page(int n) {
    final hit = _cache.remove(n);
    final f = hit ?? _load(n);
    _cache[n] = f; // the most recently asked for is kept longest
    if (_cache.length > 8) _cache.remove(_cache.keys.first);
    return f;
  }

  Future<MushafPage> _load(int n) async {
    try {
      final d = await (_read ?? _bundled)(n);
      return MushafPage.parse(d.buffer.asUint8List(d.offsetInBytes, d.lengthInBytes));
    } catch (e) {
      _cache.remove(n); // asked again, it is read again
      rethrow;
    }
  }

  static Future<ByteData> _bundled(int n) => rootBundle.load('assets/pages/${n.toString().padLeft(3, '0')}.mbn');
}
