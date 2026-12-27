// A mushaf page as the app reads it: the tree the web app reads from the page's SVG (line, ayah-fragment, word, letter,
// marks), with every outline already in page units. The file is written by tool/pages.py, which documents the format.
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';

class MNode {
  MNode(this.tag, this.cls, this.attrs, this.box, this.children, this.path);
  final String tag, cls;
  final Map<String, String> attrs;

  /// The ink's exact box in page units, or null where the node holds no ink.
  final Rect? box;
  final List<MNode> children;

  /// The outline, for a path node.
  final Path? path;
  MNode? parent;

  // (where the outline is written in the page's file, read again for [svgPath])
  Uint8List? _src;
  int _at = 0;
  double _scale = 1;

  /// The outline as the "d" of an SVG path, in page units (for the printed document).
  String? get svgPath {
    final b = _src;
    if (b == null) return null;
    final r = _Reader(b)..at = _at, out = StringBuffer();
    var x = 0, y = 0;
    String nx() => _num((x += r.z()) / _scale);
    String ny() => _num((y += r.z()) / _scale);
    for (var n = r.v(); n > 0; n--) {
      switch (b[r.at++]) {
        case 0:
          out.write('M${nx()} ${ny()}');
        case 1:
          out.write('L${nx()} ${ny()}');
        case 2:
          out.write('Q${nx()} ${ny()} ${nx()} ${ny()}');
        case 3:
          out.write('C${nx()} ${ny()} ${nx()} ${ny()} ${nx()} ${ny()}');
        case 4:
          out.write('Z');
      }
    }
    return out.toString();
  }

  bool get isLine => cls == 'line';
  bool get isWord => cls == 'word';
  String? operator [](String name) => attrs[name];

  /// This node and everything under it, in the order of the page.
  Iterable<MNode> get all sync* {
    yield this;
    for (final c in children) {
      yield* c.all;
    }
  }

  Iterable<MNode> byClass(String c) => all.where((n) => n.cls == c);

  MNode? closest(String c) {
    for (MNode? n = this; n != null; n = n.parent) {
      if (n.cls == c) return n;
    }
    return null;
  }
}

class MushafPage {
  MushafPage(this.number, this.width, this.height, this.root);
  final int number;
  final double width, height;
  final MNode root;

  late final MNode? content = root.all.cast<MNode?>().firstWhere((n) => n!['id'] == 'content', orElse: () => null);
  late final List<MNode> lines = root.byClass('line').toList();

  static MushafPage parse(Uint8List bytes) {
    final r = _Reader(bytes);
    if (bytes.length < 5 || String.fromCharCodes(bytes.sublist(0, 4)) != 'MBNP' || bytes[4] != 2) {
      throw const FormatException('not a mushaf page (MBNP 2)');
    }
    r.at = 5;
    final number = r.v(), scale = r.v().toDouble(), w = r.v() / 100, h = r.v() / 100;
    final strings = List<String>.generate(r.v(), (_) {
      final n = r.v();
      final s = utf8.decode(Uint8List.sublistView(bytes, r.at, r.at + n));
      r.at += n;
      return s;
    });
    MNode node() {
      final tag = strings[r.v()], cls = strings[r.v()];
      final attrs = <String, String>{};
      for (var n = r.v(); n > 0; n--) {
        final k = strings[r.v()];
        attrs[k] = strings[r.v()];
      }
      final x0 = r.z(), y0 = r.z(), x1 = r.z(), y1 = r.z();
      final box = x1 > x0 || y1 > y0 ? Rect.fromLTRB(x0 / 10000, y0 / 10000, x1 / 10000, y1 / 10000) : null;
      if (tag == 'path') {
        final p = Path()..fillType = attrs['fill-rule'] == 'nonzero' ? PathFillType.nonZero : PathFillType.evenOdd;
        final from = r.at;
        var x = 0, y = 0;
        double nx() => (x += r.z()) / scale;
        double ny() => (y += r.z()) / scale;
        for (var n = r.v(); n > 0; n--) {
          switch (bytes[r.at++]) {
            case 0:
              final a = nx(), b = ny();
              p.moveTo(a, b);
            case 1:
              final a = nx(), b = ny();
              p.lineTo(a, b);
            case 2:
              final a = nx(), b = ny(), c = nx(), d = ny();
              p.quadraticBezierTo(a, b, c, d);
            case 3:
              final a = nx(), b = ny(), c = nx(), d = ny(), e = nx(), f = ny();
              p.cubicTo(a, b, c, d, e, f);
            case 4:
              p.close();
            default:
              throw const FormatException('unknown outline step');
          }
        }
        return MNode(tag, cls, attrs, box, const [], p)
          .._src = bytes
          .._at = from
          .._scale = scale;
      }
      final kids = List<MNode>.generate(r.v(), (_) => node());
      final n = MNode(tag, cls, attrs, box, kids, null);
      for (final k in kids) {
        k.parent = n;
      }
      return n;
    }

    return MushafPage(number, w, h, node());
  }
}

/// A number as short as SVG takes it (at most 3 decimals, no trailing zeros).
String _num(double v) {
  var t = v.toStringAsFixed(3);
  if (t.contains('.')) t = t.replaceFirst(RegExp(r'\.?0+$'), '');
  return t == '-0' ? '0' : t;
}

class _Reader {
  _Reader(this.b);
  final Uint8List b;
  int at = 0;

  /// unsigned LEB128
  int v() {
    var n = 0, shift = 0;
    while (true) {
      final x = b[at++];
      n |= (x & 0x7f) << shift;
      if (x < 0x80) return n;
      shift += 7;
    }
  }

  /// zigzag LEB128
  int z() {
    final n = v();
    return (n >> 1) ^ -(n & 1);
  }
}
