import 'dart:io';
import 'dart:ui';

import 'package:flutter/services.dart';

import 'page_data.dart';
import 'svg_pages.dart';

/// A surah's name as the mushaf draws it, in its frame: every name's frame is one height, and the word «سورة» is one
/// size and stands at one height in all of them (scripts/surah_names.py).
class NameInk {
  NameInk(this.size, this.outline);
  final Size size;
  final Path outline;
}

/// Where the pages come from. The app's own are in its bundle (assets/pages/NNN.mbn, built by tool/assets.sh), and so are
/// the surahs' names as the mushaf draws them, for the head of the page (assets/surah-names/NNN.svg): [PageSource.new]'s
/// second reader gives them, and with none the head carries the written name.
class PageSource {
  PageSource([this._read, this._name, this._juz]);
  final Future<ByteData> Function(int page)? _read;
  final Future<String> Function(int surah)? _name;

  /// The third reader: the juz's names as the running heads of the printed mushaf have them (assets/juz-names/NN.svg).
  final Future<String> Function(int juz)? _juz;
  final _names = <int, NameInk>{};
  final _naming = <int, Future<NameInk?>>{};

  /// The head of a page carries the surah's name drawn, not written.
  bool get drawsNames => _name != null;

  /// The drawn name if it has been read already.
  NameInk? peekName(int surah) => _names[surah];

  /// The drawn name of a surah; nothing where the app does not hold it or cannot read it (the written name stands then).
  Future<NameInk?> name(int surah) => _naming[surah] ??= _nameOf(surah);

  /// The same of a juz (kept with the surahs', under numbers below nothing).
  bool get drawsJuz => _juz != null;
  NameInk? peekJuz(int juz) => _names[-juz];
  Future<NameInk?> juzName(int juz) => _naming[-juz] ??= _nameOf(-juz);

  Future<NameInk?> _nameOf(int surah) async {
    try {
      final o = oneOutline(await (surah < 0 ? _juz!(-surah) : _name!(surah))), p = Path()..fillType = o.evenOdd ? PathFillType.evenOdd : PathFillType.nonZero;
      for (final (op, v) in o.steps) {
        switch (op) {
          case 'M':
            p.moveTo(v[0], v[1]);
          case 'L':
            p.lineTo(v[0], v[1]);
          case 'Q':
            p.quadraticBezierTo(v[0], v[1], v[2], v[3]);
          case 'C':
            p.cubicTo(v[0], v[1], v[2], v[3], v[4], v[5]);
          default:
            p.close();
        }
      }
      return _names[surah] = NameInk(Size(o.width, o.height), p);
    } catch (_) {
      return null;
    }
  }

  /// The names the app carries in its bundle.
  static Future<String> bundledName(int surah) => rootBundle.loadString('assets/surah-names/${surah.toString().padLeft(3, '0')}.svg');

  static Future<String> bundledJuz(int juz) => rootBundle.loadString('assets/juz-names/${juz.toString().padLeft(2, '0')}.svg');

  /// Two pages lie open with two on each side of them, and each shows the first word of the page after it: seven, and two
  /// more are asked for as a turn ends. (With eight kept, the pages just turned back to were let go of as they landed:
  /// Ahmad, 30 Dec 2026, «التقليب للرجوع يجعل الصفحة تهز».)
  static const _most = 12;
  final _cache = <int, Future<MushafPage>>{}; // in the order asked for
  final _ready = <int, MushafPage>{}; // those of them already read

  /// The page if it has been read already: a page turned to is drawn at once, with no word of waiting in between.
  MushafPage? peek(int n) => _ready[n];

  Future<MushafPage> page(int n) {
    final hit = _cache.remove(n);
    final f = hit ?? _load(n);
    _cache[n] = f; // the most recently asked for is kept longest
    if (_cache.length > _most) {
      final old = _cache.keys.first;
      _ready.remove(old);
      _cache.remove(old);
    }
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

  // (the first two pages changed once more that day: the ayah's ring was too large on them)
  static DateTime _renewed(int n) => n <= 2 ? DateTime.utc(2026, 12, 31, 16, 30) : DateTime.utc(2026, 12, 31, 13, 50);

  static Future<ByteData> _bundled(int n) => rootBundle.load('assets/pages/${n.toString().padLeft(3, '0')}.mbn');

  /// The pages of a print the app does not carry (pages-1405): each read from the site as the web app reads it, the
  /// first time it is shown, made into the app's own page file and kept on the phone in [kept].
  /// A page kept before [renewed] (when the 1405 print's pages changed on the site: quran.ws's own, divided into letters) is
  /// read again; without a connection the kept one is shown.
  static Future<ByteData> Function(int n) site(String dir, Directory? kept, Future<String> Function(String path) fetch, {bool apart = true, DateTime? renewed}) => (n) async {
    final name = n.toString().padLeft(3, '0'), file = kept == null ? null : File('${kept.path}/$dir/$name.mbn');
    final has = file != null && await file.exists();
    if (has && !(await file.lastModified()).isBefore(renewed ?? _renewed(n))) return ByteData.sublistView(await file.readAsBytes());
    final Uint8List bytes;
    try {
      final svg = await fetch('$dir/$name.svg');
      bytes = apart ? await mbnApart(svg) : mbnOf(svg); // (made apart from the screen's work)
    } catch (_) {
      if (has) return ByteData.sublistView(await file.readAsBytes());
      rethrow;
    }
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
