// A mushaf page as the site serves it (an SVG of public/pages or pages-1405) made into the app's own page file (MBNP 2),
// byte for byte as tool/pages.py makes the pages the app carries. The 1405 print is not carried: its pages are read from
// the site when they are first shown, as the web app reads them, and kept on the phone.
import 'dart:convert';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:xml/xml.dart';

typedef _M = (double, double, double, double, double, double);

const _id = (1.0, 0.0, 0.0, 1.0, 0.0, 0.0);
const _scale = 50, _box = 10000;
final _tok = RegExp(r'([MmLlHhVvCcSsQqTtZzAa])|([-+]?(?:\d*\.\d+|\d+\.?)(?:[eE][-+]?\d+)?)');
final _num = RegExp(r'[-+]?(?:\d*\.\d+|\d+\.?)(?:[eE][-+]?\d+)?');
final _fn = RegExp(r'(\w+)\s*\(([^)]*)\)');
const _nArg = {'M': 2, 'L': 2, 'H': 1, 'V': 1, 'C': 6, 'S': 4, 'Q': 4, 'T': 2, 'Z': 0};
const _ops = {'M': 0, 'L': 1, 'Q': 2, 'C': 3, 'Z': 4};
const _skip = {'d', 'transform', 'class'};
const _usual = {'fill': '#231f20', 'fill-rule': 'evenodd'};

/// Python's round(): a half goes to the even neighbour.
int _round(double v) {
  final r = v.roundToDouble();
  if ((r - v).abs() == .5 && r % 2 != 0) return (r - (r > v ? 1 : -1)).toInt();
  return r.toInt();
}

_M _mul(_M m, _M n) {
  final (a, b, c, d, e, f) = m;
  final (aa, bb, cc, dd, ee, ff) = n;
  return (a * aa + c * bb, b * aa + d * bb, a * cc + c * dd, b * cc + d * dd, a * ee + c * ff + e, b * ee + d * ff + f);
}

_M _transform(String? s) {
  var m = _id;
  for (final g in _fn.allMatches(s ?? '')) {
    final name = g[1]!, v = [for (final x in _num.allMatches(g[2]!)) double.parse(x[0]!)];
    _M t;
    switch (name) {
      case 'matrix':
        t = (v[0], v[1], v[2], v[3], v[4], v[5]);
      case 'translate':
        t = (1, 0, 0, 1, v[0], v.length > 1 ? v[1] : 0);
      case 'scale':
        t = (v[0], 0, 0, v.length > 1 ? v[1] : v[0], 0, 0);
      case 'rotate':
        final r = v[0] * math.pi / 180;
        t = (math.cos(r), math.sin(r), -math.sin(r), math.cos(r), 0, 0);
        if (v.length == 3) t = _mul(_mul((1, 0, 0, 1, v[1], v[2]), t), (1, 0, 0, 1, -v[1], -v[2]));
      default:
        throw FormatException('transform $name');
    }
    m = _mul(m, t);
  }
  return m;
}

List<(String, List<double>)> _parse(String d) {
  final out = <(String, List<double>)>[];
  String? cmd;
  var args = <double>[];
  for (final m in _tok.allMatches(d)) {
    if (m[1] != null) {
      cmd = m[1]!;
      if (cmd == 'A' || cmd == 'a') throw const FormatException('arc');
      if (cmd == 'Z' || cmd == 'z') out.add(('Z', const []));
    } else {
      args.add(double.parse(m[2]!));
      if (args.length == _nArg[cmd!.toUpperCase()]) {
        out.add((cmd, args));
        args = [];
        if (cmd == 'M') {
          cmd = 'L';
        } else if (cmd == 'm') {
          cmd = 'l';
        }
      }
    }
  }
  return out;
}

List<(String, List<double>)> _absolute(List<(String, List<double>)> cmds) {
  double x = 0, y = 0, sx = 0, sy = 0, px = 0, py = 0;
  String? pc;
  final res = <(String, List<double>)>[];
  for (var (c, a) in cmds) {
    var big = c.toUpperCase(), rel = c != big;
    if (big == 'Z') {
      res.add(('Z', const []));
      x = sx;
      y = sy;
      pc = 'Z';
      continue;
    }
    if (big == 'H') {
      a = [a[0] + (rel ? x : 0), y];
      big = 'L';
      rel = false;
    } else if (big == 'V') {
      a = [x, a[0] + (rel ? y : 0)];
      big = 'L';
      rel = false;
    }
    if (rel) a = [for (var i = 0; i < a.length; i++) a[i] + (i.isEven ? x : y)];
    if (big == 'S') {
      a = [
        ...(pc == 'C' || pc == 'S' ? [2 * x - px, 2 * y - py] : [x, y]),
        ...a,
      ];
      big = 'C';
    }
    if (big == 'T') {
      a = [
        ...(pc == 'Q' || pc == 'T' ? [2 * x - px, 2 * y - py] : [x, y]),
        ...a,
      ];
      big = 'Q';
    }
    if (big == 'C' || big == 'Q') {
      px = a[a.length - 4];
      py = a[a.length - 3];
    }
    x = a[a.length - 2];
    y = a[a.length - 1];
    if (big == 'M') {
      sx = x;
      sy = y;
    }
    res.add((big, a));
    pc = big;
  }
  return res;
}

/// A drawing that is one outline in a frame (a surah's drawn name: surah-names/NNN.svg of the site, made by
/// scripts/surah_names.py): the frame's width and height, how the outline is filled, and the outline's steps with every
/// place said outright (M, L, Q, C, Z) in the frame's own measure.
({double width, double height, bool evenOdd, List<(String, List<double>)> steps}) oneOutline(String svg) {
  final m = _oneOutline.firstMatch(svg);
  if (m == null) throw const FormatException('not a drawing of one outline');
  final attrs = {for (final a in _attr.allMatches(m[3]!)) a[1]!: a[2]!}, d = attrs['d'];
  if (d == null) throw const FormatException('an outline with no steps');
  final (a, b, c, e, tx, ty) = _transform(attrs['transform']);
  return (
    width: double.parse(m[1]!),
    height: double.parse(m[2]!),
    evenOdd: attrs['fill-rule'] == 'evenodd',
    steps: [
      for (final (op, v) in _absolute(_parse(d)))
        (
          op,
          [
            for (var i = 0; i < v.length; i += 2) ...[a * v[i] + c * v[i + 1] + tx, b * v[i] + e * v[i + 1] + ty],
          ],
        ),
    ],
  );
}

final _oneOutline = RegExp(r'^<svg [^>]*viewBox="0 0 ([\d.]+) ([\d.]+)"[^>]*><path ([^>]*)/></svg>\s*$');
final _attr = RegExp(r'([\w-]+)="([^"]*)"');

/// One coordinate of a Bezier where it turns, with its ends.
List<double> _extrema(double p0, double p1, double p2, [double? p3]) {
  final vals = [p0, p3 ?? p2];
  List<double> ts;
  double Function(double) f;
  if (p3 == null) {
    final d = p0 - 2 * p1 + p2;
    ts = d != 0 ? [(p0 - p1) / d] : [];
    f = (t) => math.pow(1 - t, 2.0) * p0 + 2 * (1 - t) * t * p1 + t * t * p2;
  } else {
    final a = -p0 + 3 * p1 - 3 * p2 + p3, b = 2 * (p0 - 2 * p1 + p2), c = p1 - p0;
    if (a.abs() < 1e-12) {
      ts = b != 0 ? [-c / b] : [];
    } else {
      final q = b * b - 4 * a * c;
      ts = q >= 0
          ? [
              for (final s in const [1, -1]) (-b + s * math.sqrt(q)) / (2 * a),
            ]
          : [];
    }
    f = (t) => math.pow(1 - t, 3.0) * p0 + 3 * math.pow(1 - t, 2.0) * t * p1 + 3 * (1 - t) * t * t * p2 + math.pow(t, 3.0) * p3;
  }
  return [
    ...vals,
    for (final t in ts)
      if (0 < t && t < 1) f(t),
  ];
}

class _Out {
  final b = BytesBuilder(copy: false);
  Map<String, int> strings = {};

  void v(int n) {
    while (true) {
      final x = n & 0x7F;
      n >>= 7;
      if (n != 0) {
        b.addByte(x | 0x80);
      } else {
        b.addByte(x);
        return;
      }
    }
  }

  void z(int n) => v((n << 1) ^ (n >> 63));
  void s(String text) => v(strings.putIfAbsent(text, () => strings.length));
}

int _q(double v) => _round(v * _scale);

(int, int, int, int)? _node(XmlElement e, _M m, _Out o) {
  final tag = e.name.local;
  m = _mul(m, _transform(e.getAttribute('transform')));
  final attrs = <(String, String)>[
    for (final a in e.attributes)
      if (a.name.prefix != 'xmlns' && a.name.qualified != 'xmlns' && a.name.prefix != 'xml' && !_skip.contains(a.name.local) && _usual[a.name.local] != a.value) (a.name.local, a.value),
  ];
  if (tag == 'path' && e.getAttribute('fill-rule') == null) attrs.add(('fill-rule', 'nonzero'));
  if (e.getAttribute('class') == 'surah-name') attrs.add(('data-scale', math.sqrt((m.$1 * m.$4 - m.$2 * m.$3).abs()).toStringAsFixed(5)));
  (int, int, int, int)? box;
  void Function() head;
  if (tag == 'path') {
    final body = _Out(), xs = <double>[], ys = <double>[];
    var lx = 0, ly = 0, n = 0;
    double cx = 0, cy = 0;
    for (final (c, a) in _absolute(_parse(e.getAttribute('d') ?? ''))) {
      n++;
      body.b.addByte(_ops[c]!);
      final pts = [for (var i = 0; i < a.length; i += 2) (m.$1 * a[i] + m.$3 * a[i + 1] + m.$5, m.$2 * a[i] + m.$4 * a[i + 1] + m.$6)];
      if (c == 'M' || c == 'L') {
        xs.add(pts[0].$1);
        ys.add(pts[0].$2);
      } else if (c == 'Q') {
        xs.addAll(_extrema(cx, pts[0].$1, pts[1].$1));
        ys.addAll(_extrema(cy, pts[0].$2, pts[1].$2));
      } else if (c == 'C') {
        xs.addAll(_extrema(cx, pts[0].$1, pts[1].$1, pts[2].$1));
        ys.addAll(_extrema(cy, pts[0].$2, pts[1].$2, pts[2].$2));
      }
      for (final (x, y) in pts) {
        final bx = _q(x), by = _q(y);
        body.z(bx - lx);
        body.z(by - ly);
        lx = bx;
        ly = by;
      }
      if (pts.isNotEmpty) (cx, cy) = pts.last;
    }
    if (xs.isNotEmpty) box = (_round(xs.reduce(math.min) * _box), _round(ys.reduce(math.min) * _box), _round(xs.reduce(math.max) * _box), _round(ys.reduce(math.max) * _box));
    head = () {
      o.v(n);
      o.b.add(body.b.takeBytes());
    };
  } else {
    final sub = _Out()..strings = o.strings, kids = e.childElements.toList();
    final boxes = [for (final c in kids) ?_node(c, m, sub)];
    if (boxes.isNotEmpty) {
      box = (boxes.map((b) => b.$1).reduce(math.min), boxes.map((b) => b.$2).reduce(math.min), boxes.map((b) => b.$3).reduce(math.max), boxes.map((b) => b.$4).reduce(math.max));
    }
    head = () {
      o.v(kids.length);
      o.b.add(sub.b.takeBytes());
    };
  }
  // strings are numbered in the order of first use; the children were written first, so this node's own come after theirs
  o.s(tag);
  o.s(e.getAttribute('class') ?? '');
  o.v(attrs.length);
  for (final (k, v) in attrs) {
    o.s(k);
    o.s(v);
  }
  final (x0, y0, x1, y1) = box ?? (0, 0, 0, 0);
  for (final v in [x0, y0, x1, y1]) {
    o.z(v);
  }
  head();
  return box;
}

/// The page file (MBNP 2) of the page an SVG draws.
Uint8List mbnOf(String svg) {
  final root = XmlDocument.parse(svg).rootElement;
  final vb = [for (final x in root.getAttribute('viewBox')!.trim().split(RegExp(r'\s+'))) double.parse(x)];
  if (vb[0] != 0 || vb[1] != 0) throw const FormatException('viewBox origin');
  final o = _Out();
  _node(root, _id, o);
  final f = _Out();
  f.b.add(ascii.encode('MBNP'));
  f.b.addByte(2);
  f.v(int.parse(root.getAttribute('data-page')!));
  f.v(_scale);
  f.v(_round(vb[2] * 100));
  f.v(_round(vb[3] * 100));
  f.v(o.strings.length);
  for (final text in o.strings.keys) {
    final t = utf8.encode(text);
    f.v(t.length);
    f.b.add(t);
  }
  f.b.add(o.b.takeBytes());
  return f.b.takeBytes();
}

/// [mbnOf] done apart from the screen's work. The work is handed over from here, where nothing but the page's text is
/// in reach: handed over from inside the reader of a print's pages (PageSource.site), it took with it the reader of the
/// site, whose open connections cannot be sent to another isolate, and every page failed («تعذّر تحميل الصفحة», Ahmad,
/// 24 Dec 2026: since the app began asking the site for news at every start, a connection was always open).
Future<Uint8List> mbnApart(String svg) => Isolate.run(() => mbnOf(svg));
