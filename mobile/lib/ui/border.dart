// A page's border at any size, from the pieces a theme's file carries (the web app's ornaments/frame.js, from quran.ws's
// quran-assets: Copyright 2026 Quran.ws, MIT License, https://github.com/quran-ws/quran-assets). The ornament never changes its
// shape: a side is a whole number of repeats, both directions use one scale, and what is left over stays blank around the border.
// Equal layers of all the pieces become one outline, so that no joint shows. What is left out here is what Mobin does not ask
// for: the margin frames, and a border with places for names in it.
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

typedef _M = (double, double, double, double, double, double);
typedef _Row = List<String>;

const _spare = .01, _scale = .06; // a blank strip of 1% of the short side costs as much as a scale 6% off the one wanted
const _barLength = 10.0; // a stretch of straight lines is drawn this long, and stretched
const _mid = {'top': 'mid', 'side': 'mid-side', 'bottom': 'mid-bottom'};

_M _times(_M m, _M n) {
  final (a, b, c, d, e, f) = m;
  final (g, h, i, j, k, l) = n;
  return (a * g + c * h, b * g + d * h, a * i + c * j, b * i + d * j, a * k + c * l + e, b * k + d * l + f);
}

Float64List _matrix(_M m) => Float64List.fromList([m.$1, m.$2, 0, 0, m.$3, m.$4, 0, 0, 0, 0, 1, 0, m.$5, m.$6, 0, 1]);

/// Where a border's pieces go: the links of its four sides, its scale, its corner's place in the box, and the free place inside.
class BorderPlan {
  BorderPlan._(this.top, this.side, this.bottom, this.scale, this.width, this.height, this.x, this.y, this.inside);
  final List<String> top, side, bottom;
  final double scale, width, height, x, y;
  final ui.Rect inside;
}

/// A border as it stands on the screen: planned once for the room the page had first ([size]), and kept while that room opens and
/// closes. Its top, its foot and its corners are the same at every height, and only its two sides are drawn a little longer or
/// shorter. (Ahmad, 1 Jan 2027: «هناك اهتزاز عند الدخول في الانتقال لملء الشاشة والخروج منه مع إطارات الصفحات»: a border planned anew
/// for every height came out thicker or thinner, the writing with it, and the old one was seen until the new one was drawn.)
class BorderStand {
  BorderStand(this.plan, this.size, this.cut);
  final BorderPlan plan;
  final ui.Size size;

  /// Where the sides begin, under the corner; as far from the foot they end.
  final double cut;

  /// How much the sides are drawn out in a box of [width] by [height].
  double stretch(double width, double height) {
    final k = width / size.width;
    return (height - 2 * cut * k) / (k * (size.height - 2 * cut));
  }

  /// What it takes from each side of a page's place [width] wide.
  ui.Offset room(double width) {
    final k = width / size.width, i = plan.inside;
    return k == 1 ? ui.Offset(i.left.ceilToDouble() + 1, i.top.ceilToDouble() + 1) : ui.Offset(i.left * k + 1.5, i.top * k + 1.5);
  }
}

class _Shape {
  _Shape(this.along, this.back, [this.paint]);

  /// The outline as it runs, and run the other way round (a mirrored piece takes this one, so that overlaps stay filled).
  final ui.Path along, back;
  final _Gradient? paint;
}

class _Gradient {
  _Gradient(this.linear, this.matrix, this.stops, this.colours);
  final bool linear;
  final _M matrix;
  final List<double> stops;
  final List<(String, double)> colours;
}

class _Layer {
  _Layer(this.order, this.part, this.colour, this.pen, this.shapes);
  final int order;
  final String part;
  final String? colour;
  final double? pen;
  final List<_Shape> shapes;
}

String? _attr(String text, String name) => RegExp('\\s$name="([^"]*)"').firstMatch(text)?[1];

class BorderArt {
  BorderArt(this._g, Map<String, dynamic> pieces, this.thin) {
    pieces.forEach((name, text) => _pieces[name] = _layers(text as String));
  }
  final Map<String, dynamic> _g;

  /// The part of the printed width the border is drawn at.
  final double? thin;
  final _pieces = <String, List<_Layer>>{};

  double _n(String key) => (_g[key] as num).toDouble();
  double? _maybe(String key) => (_g[key] as num?)?.toDouble();
  Map<String, dynamic>? get _run => _g['run'] as Map<String, dynamic>?;

  // ---- the plan ----

  double _step(String link, bool upright) {
    final run = _run;
    if (run != null) return ((run['steps'] as Map)[link] as num).toDouble();
    final own = (_g['lengths'] as Map?)?[link] as num?;
    if (own != null) return own.toDouble();
    return link == 'edge' ? ((upright ? _maybe('repeat_side') : null) ?? _n('repeat')) : _n('repeat_short');
  }

  double _start(_Row row, bool upright) {
    final run = _run;
    if (run != null) return row.contains(_mid['side']) ? (run['axis_side'] as num).toDouble() : _n('axis');
    return (upright ? _maybe('axis_side') : null) ?? _n('axis');
  }

  double _length(_Row row, [bool upright = false]) => row.fold(2 * _start(row, upright), (sum, link) => sum + _step(link, upright));

  static int _order((double, _Row) a, (double, _Row) b) {
    final d = a.$1.compareTo(b.$1);
    return d != 0 ? d : a.$2.length - b.$2.length;
  }

  /// Every plain side up to a length, the shorter edges in even places.
  List<(double, _Row)> _runs(double longest, bool upright) {
    final out = <(double, _Row)>[], little = _maybe('repeat_short');
    for (var short = 0; short < (little != null ? 4 : 1); short++) {
      for (var count = 0; ; count++) {
        final size = 2 * _start(const [], upright) + count * _step('edge', upright) + short * (little ?? 0);
        if (size > longest && count + short >= 2) break;
        if (count + short == 0 || (count.isOdd && short.isOdd)) continue;
        _Row some(String name, int n) => List.filled(n, name);
        final row = count.isOdd ? [...some('edge-short', short ~/ 2), ...some('edge', count), ...some('edge-short', short ~/ 2)] : [...some('edge', count ~/ 2), ...some('edge-short', short), ...some('edge', count ~/ 2)];
        out.add((_length(row, upright), row));
      }
    }
    return out..sort(_order);
  }

  /// The sides of a drawing with a run of its own: the print's units, some left out, or the spare one repeated.
  List<(double, _Row)> _variants(String which, double longest) {
    final run = _run;
    if (run == null) return _runs(longest, which == 'side');
    if (which == 'bottom' && run['bottom'] == null) which = 'top';
    final units = (run[which] as List).cast<String>(), mid = _mid[which]!, spare = (run['spare'] as Map)[which] as String;
    _Row full(_Row half) => [...half, mid, ...half.reversed];
    final halves = <_Row>[
      [...units],
    ];
    for (final unit in ((run['drop'] as Map)[which] as List).cast<String>()) {
      // one entry drops one unit, the outermost of that name
      final half = [...halves.last];
      half.removeAt(half.lastIndexOf(unit));
      halves.add(half);
    }
    final after = (run['after'] as Map?)?[which] as String?, at = after != null ? units.indexOf(after) + 1 : units.indexOf(spare);
    for (var more = 1; ; more++) {
      final half = [...units.sublist(0, at), ...List.filled(more, spare), ...units.sublist(at)];
      halves.add(half);
      if (_length(full(half)) > longest) break;
    }
    final out = [for (final half in halves) (_length(full(half)), full(half))], even = (run['even'] as Map?)?[which] as String?;
    if (even != null) {
      for (final half in halves) {
        final row = [...half, even, spare, ...half.reversed];
        out.add((_length(row), row));
      }
    }
    return out..sort(_order);
  }

  /// The bottom side that goes with a top side: the same, unless the run has units of its own for it.
  _Row _bottom(_Row top) {
    if (_run?['bottom'] == null) return top;
    final length = _length(top);
    return _variants('bottom', length + 1).firstWhere((v) => (v.$1 - length).abs() < .5).$2;
  }

  BorderPlan _fit(double width, double height, double? scale) {
    final short = math.min(width, height), outset = _n('outset'), printed = (_g['printed'] as Map)['top'];
    // (a printed side with places for names is counted by its plain length: the names' places are longer links)
    double printedLength() {
      if (printed is num) return _length(List.filled(printed.toInt(), 'edge'));
      var sum = 2 * _start([for (final l in printed as List) l is String ? l : ''], false);
      for (final l in printed) {
        sum += l is String ? _step(l, false) : (l['plaque'] as num).toDouble();
      }
      return sum;
    }

    final wanted = scale ?? short / (printedLength() + 2 * outset), beside = 2 * outset;
    double stands(_Row row) => row.fold(0.0, (n, link) => math.max(n, (((_run?['over'] as Map?)?[link] as num?) ?? 0).toDouble()));
    final flats = _variants('top', 1.4 * width / wanted), sides = _variants('side', 1.4 * height / wanted);
    var best = double.infinity;
    BorderPlan? plan;
    for (final (upright, side) in sides) {
      for (final (across, flat) in flats) {
        final above = _run != null ? stands(flat) : outset, below = above, tall = upright + above + below;
        final size = math.min(height / tall, width / (across + beside));
        final spare = math.max(width - size * (across + beside), height - size * tall) / short;
        final price = math.pow(spare / _spare, 2) + math.pow(math.log(size / wanted) / _scale, 2).toDouble();
        if (price < best) {
          best = price.toDouble();
          final x = (width - size * (across + beside)) / 2 + size * outset, y = (height - size * tall) / 2 + size * above, inset = _n('inset');
          plan = BorderPlan._(flat, side, _bottom(flat), size, across, upright, x, y, ui.Rect.fromLTWH(x + size * inset, y + size * inset, size * (across - 2 * inset), size * (upright - 2 * inset)));
        }
      }
    }
    if (plan == null) throw StateError('no border fits $width x $height');
    return plan;
  }

  final _plans = <(double, double), BorderPlan?>{};

  /// The border that fills a box of [width] by [height] best; nothing where none does.
  BorderPlan? plan(double width, double height) {
    final key = (width, height);
    if (_plans.containsKey(key)) return _plans[key];
    if (_plans.length > 40) _plans.remove(_plans.keys.first);
    BorderPlan? p;
    try {
      if (width > 60 && height > 60) {
        p = _fit(width, height, null);
        if (thin != null) p = _fit(width, height, p.scale * thin!);
      }
    } catch (_) {}
    return _plans[key] = p;
  }

  final _stands = <BorderStand>[]; // the last made first

  /// The border standing in a box of [width] by [height]: one that stood in a box as wide while its sides need not be drawn out or
  /// in by more than a seventh, or, [scaled], in a box of the same shape; else one planned for this box.
  BorderStand? stand(double width, double height, {bool scaled = false}) {
    for (final s in _stands) {
      final k = width / s.size.width, by = s.stretch(width, height) - 1;
      if (k == 1 ? by.abs() < .15 : scaled && (k - 1).abs() < .25 && by.abs() < .02) return s;
    }
    final high = height.roundToDouble(), p = plan(width, high);
    if (p == null) return null;
    final made = BorderStand(p, ui.Size(width, high), math.max(p.inside.top, p.y + p.scale * _start(p.side, true)));
    _stands.insert(0, made);
    if (_stands.length > 8) _stands.removeLast();
    return made;
  }

  // ---- the pieces ----

  Iterable<(String, _M)> _placed(BorderPlan b) sync* {
    final w = b.width, h = b.height, files = _pieces, run = _run != null;
    for (final m in <_M>[(1, 0, 0, 1, 0, 0), (-1, 0, 0, 1, w, 0), (1, 0, 0, -1, 0, h), (-1, 0, 0, -1, w, h)]) {
      yield ('corner', m);
    }
    for (final (row, side) in <(_Row, _M)>[(b.top, (1, 0, 0, 1, 0, 0)), (b.bottom, (1, 0, 0, -1, 0, h)), (b.side, (0, 1, 1, 0, 0, 0)), (b.side, (0, 1, -1, 0, w, 0))]) {
      final upright = side.$1 == 0;
      (String, _M) put(String name, double start, double stretch) => (name, _times(side, (stretch, 0, 0, 1, start, 0)));
      var at = _start(row, upright);
      for (final (i, link) in row.indexed) {
        final size = _step(link, upright), mirrored = 2 * i + 1 > row.length;
        yield put(upright && link == 'edge' && files.containsKey('edge-side') ? 'edge-side' : link, mirrored ? at + size : at, mirrored ? -1 : 1);
        at += size;
        if (!run && i < row.length - 1) {
          // where the print draws the joint beside a link differently, that joint has the link on its right
          final after = row[i + 1];
          if (files.containsKey('joint-$after')) {
            yield put('joint-$after', at, 1);
          } else if (files.containsKey('joint-$link')) {
            yield put('joint-$link', at, -1);
          } else {
            yield put(upright && files.containsKey('joint-side') ? 'joint-side' : 'joint', at, 2 * (i + 1) > row.length ? -1 : 1);
          }
        }
      }
      if (run) yield put('rail', _start(row, false), (at - _start(row, false)) / _barLength);
    }
  }

  static final _token = RegExp(r'[A-DF-Za-df-z]|-?(?:\d+\.?\d*|\.\d+)');

  /// A piece's outline: each run of it as its first point and its steps (2 or 6 numbers, absolute), and whether it closes.
  static List<(ui.Offset, List<List<double>>, bool)> _read(String data) {
    final out = <(ui.Offset, List<List<double>>, bool)>[];
    var steps = <List<double>>[], from = ui.Offset.zero, x = 0.0, y = 0.0, command = '', numbers = <double>[];
    void flush(bool closed) {
      if (steps.isNotEmpty) out.add((from, steps, closed));
      steps = [];
    }

    for (final m in _token.allMatches(data)) {
      final t = m[0]!, c = t.codeUnitAt(0);
      if (c >= 65) {
        if (t == 'z') {
          flush(true);
          x = from.dx;
          y = from.dy;
        } else if (t != 'M' && t != 'l' && t != 'c') {
          throw FormatException('path command $t');
        }
        command = t;
        continue;
      }
      numbers.add(double.parse(t));
      if (numbers.length < (command == 'c' ? 6 : 2)) continue;
      if (command == 'M') {
        flush(false);
        x = numbers[0];
        y = numbers[1];
        from = ui.Offset(x, y);
      } else {
        steps.add([for (var i = 0; i < numbers.length; i++) numbers[i] + (i.isEven ? x : y)]);
        x = steps.last[steps.last.length - 2];
        y = steps.last.last;
      }
      numbers = [];
    }
    flush(false);
    return out;
  }

  static ui.Path _path(List<(ui.Offset, List<List<double>>, bool)> runs, {required bool back}) {
    final p = ui.Path();
    for (final (from, steps, closed) in runs) {
      void step(List<double> s) => s.length == 2 ? p.lineTo(s[0], s[1]) : p.cubicTo(s[0], s[1], s[2], s[3], s[4], s[5]);
      if (!back) {
        p.moveTo(from.dx, from.dy);
        steps.forEach(step);
      } else {
        final last = steps.last;
        p.moveTo(last[last.length - 2], last.last);
        for (var i = steps.length - 1; i >= 0; i--) {
          final s = steps[i], before = i == 0 ? [from.dx, from.dy] : steps[i - 1], x = before[before.length - 2], y = before.last;
          step(s.length == 2 ? [x, y] : [s[2], s[3], s[0], s[1], x, y]);
        }
      }
      if (closed) p.close();
    }
    return p;
  }

  /// The signed area of an outline, near enough to tell its way round.
  static double _area(List<(ui.Offset, List<List<double>>, bool)> runs) {
    var sum = 0.0;
    for (final (from, steps, _) in runs) {
      final pts = [
        from,
        for (final s in steps)
          for (var i = 0; i < s.length; i += 2) ui.Offset(s[i], s[i + 1]),
      ];
      for (var i = 0; i < pts.length; i++) {
        final a = pts[i], b = pts[(i + 1) % pts.length];
        sum += (a.dx * b.dy - a.dy * b.dx) / 2;
      }
    }
    return sum;
  }

  static final _numbers = RegExp(r'-?[\d.]+');

  List<_Layer> _layers(String svg) {
    final gradients = <String, _Gradient>{};
    for (final m in RegExp(r'<(linear|radial)Gradient([^>]*)>(.*?)</\1Gradient>', dotAll: true).allMatches(svg)) {
      final head = m[2]!, linear = m[1] == 'linear';
      double v(String name) => double.parse(_attr(head, name) ?? '0');
      var own = linear ? (v('x2') - v('x1'), v('y2') - v('y1'), v('y1') - v('y2'), v('x2') - v('x1'), v('x1'), v('y1')) : (v('r'), 0.0, 0.0, v('r'), v('cx'), v('cy'));
      if (_attr(head, 'gradientTransform') case final t?) {
        final x = [for (final n in _numbers.allMatches(t)) double.parse(n[0]!)];
        own = _times((x[0], x[1], x[2], x[3], x[4], x[5]), own);
      }
      final stops = <double>[], colours = <(String, double)>[];
      for (final s in RegExp(r'<stop[^>]*>').allMatches(m[3]!)) {
        final at = double.parse((_attr(s[0]!, 'offset') ?? '0').replaceFirst('%', '')) / ((_attr(s[0]!, 'offset') ?? '').endsWith('%') ? 100 : 1);
        stops.add(math.max(stops.isEmpty ? 0 : stops.last, at.clamp(0, 1)));
        colours.add((_attr(s[0]!, 'stop-color') ?? '#000000', double.parse(_attr(s[0]!, 'stop-opacity') ?? '1')));
      }
      gradients[_attr(head, 'id')!] = _Gradient(linear, own, stops, colours);
    }
    final one = _g['one_outline'] == true;
    return [
      for (final m in RegExp(r'<g([^>]*data-layer[^>]*)>(.*?)</g>', dotAll: true).allMatches(svg))
        if (_attr(m[1]!, 'display') != 'none') _layer(m[1]!, m[2]!, gradients, one),
    ];
  }

  static _Layer _layer(String head, String body, Map<String, _Gradient> gradients, bool one) {
    final pen = double.tryParse(_attr(head, 'stroke-width') ?? '');
    _Shape shape(List<(ui.Offset, List<List<double>>, bool)> runs, _Gradient? g) {
      final turn = one && pen == null && _area(runs) < 0; // (all pieces run the same way, so that what they share stays filled)
      return _Shape(_path(runs, back: turn), _path(runs, back: !turn), g);
    }

    final flats = <(ui.Offset, List<List<double>>, bool)>[], shapes = <_Shape>[];
    for (final p in RegExp(r'<path([^>]*)/>').allMatches(body)) {
      final fill = _attr(p[1]!, 'fill'), g = fill != null && fill.startsWith('url(#') ? gradients[fill.substring(5, fill.length - 1)] : null, runs = _read(_attr(p[1]!, 'd')!);
      if (g == null) {
        flats.addAll(runs);
      } else {
        shapes.add(shape(runs, g));
      }
    }
    if (flats.isNotEmpty) shapes.insert(0, shape(flats, null));
    return _Layer(int.parse(_attr(head, 'data-layer')!), _attr(head, 'data-part') ?? '', _attr(head, pen == null ? 'fill' : 'stroke'), pen, shapes);
  }

  /// The ink of a piece, its pens' width with it.
  late final Map<String, ui.Rect> _ink = _pieces.map((name, layers) {
    ui.Rect? all;
    for (final l in layers) {
      for (final s in l.shapes) {
        final r = s.along.getBounds().inflate((l.pen ?? 0) * 4 + 1);
        all = all?.expandToInclude(r) ?? r;
      }
    }
    return MapEntry(name, all ?? ui.Rect.zero);
  });

  static ui.Rect _at(ui.Rect r, _M m) {
    final xs = [
      for (final p in [r.topLeft, r.topRight, r.bottomLeft, r.bottomRight]) m.$1 * p.dx + m.$3 * p.dy + m.$5,
    ];
    final ys = [
      for (final p in [r.topLeft, r.topRight, r.bottomLeft, r.bottomRight]) m.$2 * p.dx + m.$4 * p.dy + m.$6,
    ];
    return ui.Rect.fromLTRB(xs.reduce(math.min), ys.reduce(math.min), xs.reduce(math.max), ys.reduce(math.max));
  }

  /// The box cut into places to be drawn one after the other, in whole dots ([dots] to a point): a border holds up to 80 000
  /// curves, and a phone's graphics are not to be handed them all at once (an emulator's fell over at 25 000). The free room inside
  /// is in none of them.
  List<ui.Rect> parts(BorderPlan plan, double width, double height, double dots) {
    final w = (width * dots).round(), h = (height * dots).round(), i = plan.inside;
    final l = math.min(w, (i.left * dots).ceil() + 1), t = math.min(h, (i.top * dots).ceil() + 1), r = math.max(l, (i.right * dots).floor() - 1), b = math.max(t, (i.bottom * dots).floor() - 1);
    List<(int, int)> cut(int from, int to, int n) => [for (var k = 0; k < n; k++) (from + (to - from) * k ~/ n, from + (to - from) * (k + 1) ~/ n)];
    ui.Rect rect(int l, int t, int r, int b) => ui.Rect.fromLTRB(l.toDouble(), t.toDouble(), r.toDouble(), b.toDouble());
    return [
      for (final (x, y) in cut(0, w, 5)) ...[rect(x, 0, y, t), rect(x, b, y, h)],
      for (final (x, y) in cut(t, b, 7)) ...[rect(0, x, l, y), rect(r, x, w, y)],
    ];
  }

  /// Draws the border, its colours as [tone] gives them; of a border drawn part by part, what touches [only].
  void paint(ui.Canvas canvas, BorderPlan plan, ui.Color Function(String hex) tone, {ui.Rect? only}) {
    final seen = only == null ? null : ui.Rect.fromLTRB((only.left - plan.x) / plan.scale, (only.top - plan.y) / plan.scale, (only.right - plan.x) / plan.scale, (only.bottom - plan.y) / plan.scale);
    final stack = <String, _Joined>{},
        places = [
          for (final (name, m) in _placed(plan))
            if (seen == null || seen.overlaps(_at(_ink[name]!, m))) (name, m),
        ];
    for (final (name, m) in places) {
      final mirrored = m.$1 * m.$4 - m.$2 * m.$3 < 0, matrix = _matrix(m);
      for (final layer in _pieces[name]!) {
        final place = '${'${layer.order + 1}'.padLeft(4, '0')} ${layer.part}', j = stack['$place\n${layer.pen ?? ''}'] ??= _Joined(place, layer, stack.length);
        for (final s in layer.shapes) {
          final p = mirrored && layer.pen == null ? s.back : s.along;
          if (s.paint == null) {
            j.flat.addPath(p, ui.Offset.zero, matrix4: matrix);
          } else {
            j.shades.add((p.transform(matrix), s.paint!, _times(m, s.paint!.matrix)));
          }
        }
      }
    }
    final up = stack.values.toList()
      ..sort((a, b) {
        final d = a.place.compareTo(b.place);
        return d != 0 ? d : a.came - b.came;
      });
    canvas
      ..save()
      ..translate(plan.x, plan.y)
      ..scale(plan.scale);
    for (final j in up) {
      final l = j.layer, paint = ui.Paint();
      if (l.colour != null) paint.color = tone(l.colour!);
      if (l.pen != null) {
        paint
          ..style = ui.PaintingStyle.stroke
          ..strokeWidth = l.pen!
          ..strokeCap = ui.StrokeCap.round
          ..strokeJoin = ui.StrokeJoin.miter
          ..strokeMiterLimit = 8;
      }
      canvas.drawPath(j.flat, paint);
      for (final (path, g, m) in j.shades) {
        final colours = [for (final (c, a) in g.colours) tone(c).withValues(alpha: a)];
        if (colours.length < 2) continue;
        canvas.drawPath(
          path,
          ui.Paint()..shader = g.linear ? ui.Gradient.linear(ui.Offset(m.$5, m.$6), ui.Offset(m.$5 + m.$1, m.$6 + m.$2), colours, g.stops) : ui.Gradient.radial(ui.Offset.zero, 1, colours, g.stops, ui.TileMode.clamp, _matrix(m)),
        );
      }
    }
    canvas.restore();
  }
}

class _Joined {
  _Joined(this.place, this.layer, this.came);
  final String place;
  final _Layer layer;
  final int came;
  final flat = ui.Path();
  final shades = <(ui.Path, _Gradient, _M)>[];
}
