// «زخرفة المصحف» (Ahmad, 31 Dec 2026: «كل مجموعة عبارة عن سمة وفي كل سمة خيار إظهار الإطار أو إخفاء الإطار»): the ayah's mark, the
// surah's header, the marks beside the page, the frame of its number and its border, of one printed mushaf, from quran.ws's
// quran-assets (the web app's ORNS, and the files it reads: public/ornaments). They are vectors, drawn as such at every size but
// for the border, which is far too rich to be drawn at each step of a turning page: it is kept as a picture at the screen's own
// measure. By night each colour keeps its hue and changes its lightness.
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../data/store.dart';
import '../mushaf/page_data.dart';
import 'border.dart';
import 'colors.dart';
import 'ornament.dart';

/// One theme. [field]: the inside of the ayah's mark, for the reader's own mark there; [line]: the colour of the page's thin
/// lines, by day and by night; [page]: the page's colour, the light colour of the ornament («مثل مصاحف مجمع الملك فهد»);
/// [thin]: the wide borders of the two premium prints are drawn at this part of their printed width, for the writing's sake.
class OrnTheme {
  const OrnTheme(this.key, this.name, this.field, this.line, this.page, {this.thin, this.bordered = true});
  final String key, name;
  final (double, double) field;
  final (int, int) line, page;
  final double? thin;
  final bool bordered;
}

const ownThemeName = 'زخرفة مبين';
const ornThemes = [
  OrnTheme('m1441', 'مصحف ١٤٤١', (27, 19), (0xFF2F8230, 0xFF6FBF68), (0xFFE6F2DD, 0xFF18211A)),
  OrnTheme('m1405', 'مصحف ١٤٠٥', (21, 16), (0xFF85703A, 0xFFC9B27C), (0xFFEAF5E0, 0xFF19211A)),
  OrnTheme('m1405c', '١٤٠٥ الملوّن', (21, 16), (0xFF94713C, 0xFFCFAE7C), (0xFFE3F2F4, 0xFF162022), bordered: false),
  OrnTheme('m1405g', '١٤٠٥ الأخضر', (25, 25), (0xFF4F8A68, 0xFF85C29C), (0xFFDEEDE0, 0xFF17211B)),
  OrnTheme('m1414', 'الفاخر ١٤١٤', (23, 23), (0xFF98764F, 0xFFC9A684), (0xFFF0FBEA, 0xFF18211A), thin: .62),
  OrnTheme('m1443', 'الفاخر ١٤٤٣', (27, 19), (0xFF4D8A6E, 0xFF7CBA9B), (0xFFE8F3EC, 0xFF18201D), thin: .6),
  OrnTheme('m1440', 'الكبير ١٤٤٠', (27, 19), (0xFF1779A8, 0xFF4FB0E0), (0xFFE8F6FE, 0xFF161F25)),
  OrnTheme('yasin', 'ربع يس ١٤٤٠', (27, 19), (0xFF178263, 0xFF3FC69B), (0xFFE8F5EE, 0xFF16211D)),
];
OrnTheme? ornTheme(String key) => ornThemes.where((t) => t.key == key).firstOrNull;

/// A colour by night: the same hue, light for dark (the web app's ornNight).
String nightTone(String hex) {
  final h = [
    for (final i in hex.length == 4 ? const [1, 2, 3] : const [1, 3, 5]) int.parse(hex.length == 4 ? hex[i] * 2 : hex.substring(i, i + 2), radix: 16) / 255,
  ];
  final a = h.reduce(math.max), b = h.reduce(math.min), l = (a + b) / 2, s = a == b ? 0.0 : (a - b) / (1 - (2 * l - 1).abs());
  final light = .13 + .7 * (1 - l), c = (1 - (2 * light - 1).abs()) * s * (light < .3 ? .5 : .85);
  return '#${[for (final v in h) (255 * (a == b ? light : light - c / 2 + (v - b) / (a - b) * c).clamp(0.0, 1.0)).round().toRadixString(16).padLeft(2, '0')].join()}';
}

final _hexes = RegExp(r'#[0-9a-f]{6}\b|#[0-9a-f]{3}\b(?=")', caseSensitive: false);
ui.Color _colour(String hex) => ui.Color(0xFF000000 | int.parse(hex.length == 4 ? [for (final x in hex.substring(1).split('')) x * 2].join() : hex.substring(1), radix: 16));

/// The three small drawings of a theme as they are by day, or by night, and the number's frame made of the first.
class OrnInk {
  OrnInk(this.mark, this.head, this.tab, this.number);
  final ui.Picture mark, head, tab, number;
}

/// A theme with its drawings read.
class OrnArt {
  OrnArt._(this.theme, Map<String, dynamic> d, this._day, this._night, this.numberSize)
    : markWide = _d(d['mark']['w']),
      markMiddle = ui.Offset(_d(d['mark']['cx']), _d(d['mark']['cy'])),
      markInk = _rect(d['mark']['ink'] as List),
      markSvg = d['mark']['svg'] as String,
      headWide = _d(d['head']['w']),
      headSvg = d['head']['svg'] as String,
      tabHigh = _d(d['tab']['h']),
      tabSlot = _rect(d['tab']['slot'] as List),
      border = d['frame'] == null ? null : BorderArt((d['frame'] as Map)['slices'] as Map<String, dynamic>, (d['frame'] as Map)['pieces'] as Map<String, dynamic>, theme.thin);
  final OrnTheme theme;
  final OrnInk _day, _night;

  /// The mark is drawn 100 high and [markWide] wide; its number stands at [markMiddle], and its ink fills [markInk].
  final double markWide;
  final ui.Offset markMiddle;
  final ui.Rect markInk;

  /// The surah's header: 100 high, [headWide] wide. The mark beside the page: 100 wide, [tabHigh] high, its words in [tabSlot].
  final double headWide, tabHigh;
  final ui.Rect tabSlot;

  /// The drawings as they came, for a printed document.
  final String markSvg, headSvg;
  final BorderArt? border;

  OrnInk ink({required bool dark}) => dark ? _night : _day;
  ui.Color page({required bool dark}) => ui.Color(dark ? theme.page.$2 : theme.page.$1);

  static double _d(Object? v) => (v as num).toDouble();
  static ui.Rect _rect(List v) => ui.Rect.fromLTWH(_d(v[0]), _d(v[1]), _d(v[2]), _d(v[3]));

  // ---- the page's number (Ahmad, 1 Jan 2027): the mark laid on its side and its middle drawn out, its upper part at the left as a
  //      left page's has it; a right page's is its reflection. The opening is in the middle whatever the two parts' lengths ----
  /// All the themes' frames are of one size, that of 1440 (Ahmad, the same day): so many times as wide as high.
  static const numberWide = 2.196;
  final ui.Size numberSize;

  /// The mark is cut a little above its middle. Its parts: what stands above the cut, the middle drawn out, where that begins (so
  /// that the opening, where the number has room, is in the middle of the frame's box), and the box.
  static ({double cut, double middle, double side, ui.Size box}) _numberParts(Map mark) {
    final ink = _rect(mark['ink'] as List), low = _d(mark['low']);
    final [up, down] = [for (final v in mark['open'] as List) _d(v)];
    final cut = _d(mark['cy']) - .8 - ink.top, middle = numberWide * ink.width - cut - low, half = (up + middle + down) / 2;
    final left = cut - up + .8 + half, most = math.max(left, low - down - .8 + half);
    return (cut: cut, middle: middle, side: most - left + cut, box: ui.Size(2 * most, ink.width));
  }

  static ui.Picture _number(ui.Picture mark, Map about) {
    final rec = ui.PictureRecorder(), c = ui.Canvas(rec), ink = _rect(about['ink'] as List), high = ink.width;
    final (:cut, :side, :middle, box: _) = _numberParts(about);
    // the mark laid on its side, its top to the left
    void laid() => c
      ..transform((Matrix4.identity()..setValues(0, -1, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, -ink.top, ink.right, 0, 1)).storage)
      ..drawPicture(mark);
    c
      ..save()
      ..clipRect(ui.Rect.fromLTWH(side - 2, 0, middle + 4, high))
      ..translate(side - 2, 0)
      ..scale((middle + 4) / .2, 1)
      ..translate(-(cut - .1), 0);
    laid();
    c.restore();
    for (final lower in [false, true]) {
      // (the finished drawing is cut, not each of its colours: cut one by one, the dark one under them shows as a line)
      c
        ..save()
        ..translate(lower ? side + middle - cut : side - cut, 0)
        ..saveLayer(ui.Rect.fromLTWH(-1, -1, ink.height + 2, high + 2), ui.Paint())
        ..save();
      laid();
      c
        ..restore()
        ..drawRect(lower ? ui.Rect.fromLTRB(-200, -2, cut - .3, high + 2) : ui.Rect.fromLTRB(cut + .3, -2, 300, high + 2), ui.Paint()..blendMode = ui.BlendMode.dstOut)
        ..restore()
        ..restore();
    }
    return rec.endRecording();
  }

  static final _got = <String, Future<OrnArt>>{};

  /// Reads a theme once, from what the app carries.
  static Future<OrnArt> load(OrnTheme theme, [Future<String> Function(String key)? read]) => _got[theme.key] ??= _load(theme, read ?? bundled).catchError((Object e) {
    _got.remove(theme.key);
    throw e;
  });

  static Future<String> Function(String key) bundled = (key) => rootBundle.loadString('assets/ornaments/$key.json', cache: false);

  static Future<OrnArt> _load(OrnTheme theme, Future<String> Function(String key) read) async {
    final d = jsonDecode(await read(theme.key)) as Map<String, dynamic>, mark = d['mark'] as Map, head = d['head'] as Map, tab = d['tab'] as Map;
    Future<OrnInk> make({required bool dark}) async {
      Future<ui.Picture> draw(String box, String svg) async => (await vg.loadPicture(SvgStringLoader('<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" viewBox="$box">$svg</svg>'), null)).picture;
      String tone(Object? svg) => dark ? (svg as String).replaceAllMapped(_hexes, (m) => nightTone(m[0]!)) : svg as String;
      final page = '#${((dark ? theme.page.$2 : theme.page.$1) & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
      final [m, h, t, n] = await Future.wait([
        draw('0 0 ${mark['w']} 100', tone(mark['svg'])),
        draw('0 0 ${head['w']} 100', tone(head['svg'])),
        // (filled with the page's own colour)
        draw(tab['box'] as String, '<path fill="$page" d="${tab['shape']}"/>${tone(tab['svg'])}'),
        // (the number's own drawing of the mark, where its inner end is round)
        draw('0 0 ${mark['w']} 100', tone(mark['num'] ?? mark['svg'])),
      ]);
      return OrnInk(m, h, t, _number(n, mark));
    }

    final [day, night] = await Future.wait([make(dark: false), make(dark: true)]);
    return OrnArt._(theme, d, day, night, _numberParts(mark).box);
  }

  // ---- the marks on a page ----

  /// Where the theme's mark stands about the number of an ayah's mark [m], and how large: the drawing's scale and its place.
  (double, ui.Offset)? place(MNode m) {
    ui.Rect? ring, number;
    for (final n in m.all) {
      if (n.path == null || n.box == null) continue;
      if (n['data-kind'] == 'ayah_mark_ornament') {
        ring = n.box;
      } else {
        number = number?.expandToInclude(n.box!) ?? n.box;
      }
    }
    if (ring == null || ring.height == 0) return null;
    // On the 1405 pages the mark follows their own ring (Ahmad, 2 Jan 2027: «لا تغير في المقاسات شيء مع مصحف ١٤٠٥»). On the current ones,
    // whose ring is taller than wide, the letters crowded it: .95 of the ring's height, and no wider than 1.07 of its width.
    final tall = ring.height > ring.width, k = math.min(ring.height * (tall ? .95 : 1.08) / markInk.height, ring.width * (tall ? 1.07 : 1.3) / markInk.width);
    return (k, (number ?? ring).center - markMiddle * k);
  }

  /// How much smaller the number [n] of an ayah's mark is drawn, and about which point; null where it is drawn as it is. On the
  /// current pages a number of three digits, wider than .86 of the mark's inside, stands clear of its sides (Ahmad, 2 Jan 2027:
  /// «ضاق إطار الآية على الرقم»).
  (double, ui.Offset)? numberFit(MNode n) {
    if (n.path == null || n['data-kind'] == 'ayah_mark_ornament') return null;
    MNode? m = n.parent;
    for (var i = 0; m != null && m.cls != 'ayah-mark'; i++) {
      if (i == 3 || m.isWord) return null;
      m = m.parent;
    }
    if (m == null) return null;
    ui.Rect? ring, number;
    for (final x in m.all) {
      if (x.path == null || x.box == null) continue;
      if (x['data-kind'] == 'ayah_mark_ornament') {
        ring = x.box;
      } else {
        number = number?.expandToInclude(x.box!) ?? x.box;
      }
    }
    final at = place(m);
    if (at == null || number == null || ring!.height <= ring.width) return null;
    final s = theme.field.$1 * 2 * at.$1 * .86 / number.width;
    return s < 1 ? (s, number.center) : null;
  }

  /// Draws the outline [n], the number of an ayah's mark at its fitting size.
  static void drawPath(OrnArt? art, ui.Canvas canvas, MNode n, ui.Paint p) {
    final fit = art?.numberFit(n);
    if (fit == null) return canvas.drawPath(n.path!, p);
    final (s, c) = fit;
    canvas
      ..save()
      ..translate(c.dx, c.dy)
      ..scale(s)
      ..translate(-c.dx, -c.dy)
      ..drawPath(n.path!, p)
      ..restore();
  }

  /// The ink of the theme's mark on the page.
  ui.Rect? inkOf(MNode m) => switch (place(m)) {
    (final k, final at) => ui.Rect.fromLTWH(at.dx + markInk.left * k, at.dy + markInk.top * k, markInk.width * k, markInk.height * k),
    null => null,
  };

  void drawMark(ui.Canvas canvas, MNode m, {required bool dark}) {
    final at = place(m);
    if (at == null) return;
    canvas
      ..save()
      ..translate(at.$2.dx, at.$2.dy)
      ..scale(at.$1)
      ..drawPicture(ink(dark: dark).mark)
      ..restore();
  }

  /// The surah's header filling [r].
  void drawHead(ui.Canvas canvas, ui.Rect r, {required bool dark}) => canvas
    ..save()
    ..translate(r.left, r.top)
    ..scale(r.width / headWide, r.height / 100)
    ..drawPicture(ink(dark: dark).head)
    ..restore();
}

/// The theme the mushaf wears; none: Mobin's own ornament. Set as the app starts and when the reader chooses.
OrnArt? wearing;

/// Whether the border of the theme worn is shown, as the reader chose for that theme on a screen this [wide].
bool borderOn(Store store, double wide) => wearing != null && store.get('ornframe-${wearing!.theme.key}', wide > 700 ? '1' : '0') == '1';

/// Puts on what the reader's settings say: true once the pages have to be drawn anew. A theme that cannot be read leaves the
/// one there was.
Future<bool> wear(Store store) async {
  numberFramed = store.get('numframe', '1') != '0';
  final key = store.get('ornament', '');
  if (key == (wearing?.theme.key ?? '')) return false;
  final theme = ornTheme(key);
  if (theme == null) {
    wearing = null;
    return true;
  }
  try {
    final art = await OrnArt.load(theme);
    if (store.get('ornament', '') != key) return false; // (another was chosen meanwhile)
    wearing = art;
    return true;
  } catch (e) {
    debugPrint('theme $key: $e'); // (seen in the phone's log; the page keeps what it wore)
    return false;
  }
}

/// The page's number stands in its frame («إطار رقم الصفحة»).
bool numberFramed = true;

final _dressed = Expando<Map<String, MobinColors>>();

/// The page's colours in the theme worn: its paper, and its thin lines.
MobinColors dressed(MobinColors c) {
  final art = wearing;
  if (art == null) return c;
  final t = art.theme;
  return (_dressed[c] ??= {})[t.key] ??= c.dress(
    line: Color(c.dark ? t.line.$2 : t.line.$1),
    page: art.page(dark: c.dark),
  );
}

/// The borders drawn, as pictures of the screen's own dots: the last few, for the pages of one screen share one.
class BorderPictures {
  static final _made = <String, ui.Image>{};
  static final _making = <String, Future<ui.Image?>>{};
  static String key(OrnArt a, BorderStand b, double dots, bool dark) => '${a.theme.key} ${identityHashCode(b)} $dots $dark';

  static ui.Image? peek(String key) => _made[key];

  static Future<ui.Image?> draw(OrnArt a, BorderStand b, double dots, bool dark) {
    final key = BorderPictures.key(a, b, dots, dark), s = b.size, plan = b.plan;
    if (_made[key] case final have?) return Future.value(have);
    return _making[key] ??= () async {
      try {
        final tones = <String, ui.Color>{}, w = (s.width * dots).round(), h = (s.height * dots).round(), done = <(ui.Rect, ui.Image)>[];
        Future<ui.Image> draw(int w, int h, void Function(ui.Canvas c) ink) async {
          final rec = ui.PictureRecorder();
          ink(ui.Canvas(rec));
          final picture = rec.endRecording(), image = await picture.toImage(w, h);
          picture.dispose();
          return image;
        }

        for (final r in a.border!.parts(plan, s.width, s.height, dots)) {
          if (r.isEmpty) continue;
          final part = await draw(r.width.toInt(), r.height.toInt(), (c) {
            c
              ..translate(-r.left, -r.top)
              ..scale(dots);
            a.border!.paint(c, plan, (hex) => tones[hex] ??= _colour(dark ? nightTone(hex) : hex), only: ui.Rect.fromLTRB(r.left / dots, r.top / dots, r.right / dots, r.bottom / dots));
          });
          done.add((r, part));
        }
        final image = await draw(w, h, (c) {
          for (final (r, part) in done) {
            c.drawImage(part, r.topLeft, ui.Paint());
          }
        });
        for (final (_, part) in done) {
          part.dispose();
        }
        if (_made.length > 3) _made.remove(_made.keys.first)!.dispose();
        return _made[key] = image;
      } finally {
        unawaited(Future.microtask(() => _making.remove(key)));
      }
    }();
  }
}

/// A page's border in its place ([stand]): one picture of it, its sides drawn out to the place's height, so that nothing of it
/// changes as the page's room opens or closes ([moving]).
class PageBorder extends StatefulWidget {
  const PageBorder({super.key, required this.art, required this.stand, required this.dark, this.moving = false});
  final OrnArt art;
  final BorderStand stand;
  final bool dark, moving;

  /// The page is looked at from near: the border is drawn finer (twice the screen's dots).
  static final near = ValueNotifier(false);

  @override
  State<PageBorder> createState() => _PageBorderState();
}

class _PageBorderState extends State<PageBorder> {
  ui.Image? _image;
  BorderStand? _of; // the border the image is of
  String? _wanted;
  int _failed = 0;

  void _hold(ui.Image? made, BorderStand? of) {
    final now = made?.clone();
    _image?.dispose();
    _image = now;
    _of = of;
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  void _want(double dots) {
    final a = widget.art, dark = widget.dark, stand = widget.stand, key = BorderPictures.key(a, stand, dots, dark);
    if (_wanted == key || (widget.moving && identical(_of, stand))) return;
    if (BorderPictures.peek(key) case final have?) {
      _wanted = key;
      return _hold(have, stand);
    }
    if (!identical(_of, stand)) _hold(null, null); // (another border is not left up: the writing would not stand inside it)
    _wanted = key;
    void failed() {
      if (mounted && _wanted == key && _failed++ < 2) setState(() => _wanted = null);
    }

    BorderPictures.draw(a, stand, dots, dark).then((im) {
      if (im == null) return failed();
      if (mounted && _wanted == key) setState(() => _hold(im, stand));
    }, onError: (Object e) {
      debugPrint('page border: $e');
      failed();
    });
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: PageBorder.near,
    builder: (context, near, _) => LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest, stand = widget.stand, k = size.width / stand.size.width, dots = MediaQuery.devicePixelRatioOf(context) * k;
        if (size.isFinite && !size.isEmpty) _want(near ? math.min(dots * 2.2, 4096 / stand.size.longestSide) : dots);
        return RepaintBoundary(
          child: CustomPaint(size: size, painter: _BorderPainter(_image, stand)),
        );
      },
    ),
  );
}

class _BorderPainter extends CustomPainter {
  _BorderPainter(this.image, this.stand);
  final ui.Image? image;
  final BorderStand stand;

  @override
  void paint(Canvas canvas, Size size) {
    final im = image;
    if (im == null) return;
    final w = im.width.toDouble(), h = im.height.toDouble(), k = size.width / w, cut = (stand.cut * w / stand.size.width).ceilToDouble(), middle = (w / 2).floorToDouble();
    canvas
      ..save()
      ..scale(k)
      ..drawImageNine(im, Rect.fromLTRB(middle, cut, middle + 1, h - cut), Rect.fromLTWH(0, 0, w, size.height / k), Paint()..filterQuality = FilterQuality.medium)
      ..restore();
  }

  @override
  bool shouldRepaint(_BorderPainter old) => !identical(old.image, image) || !identical(old.stand, stand);
}

/// A drawing of a theme filling its place.
class OrnPainter extends CustomPainter {
  OrnPainter(this.picture, this.drawing, {this.mirrored = false});
  final ui.Picture picture;
  final Size drawing;
  final bool mirrored;

  @override
  void paint(Canvas canvas, Size size) {
    if (mirrored) {
      canvas
        ..translate(size.width, 0)
        ..scale(-1, 1);
    }
    canvas
      ..scale(size.width / drawing.width, size.height / drawing.height)
      ..drawPicture(picture);
  }

  @override
  bool shouldRepaint(OrnPainter old) => !identical(old.picture, picture) || old.mirrored != mirrored;
}

/// The page's number at its foot, in the frame of the theme worn or of Mobin's own ornament, or bare.
class PageNumberFrame extends StatelessWidget {
  const PageNumberFrame({super.key, required this.number, required this.size, required this.letters, required this.colors, this.open = false, this.noted});
  final int number;

  /// Mobin's own frame; a theme's is as high, and as wide as its ornament asks.
  final Size size;
  final double letters;
  final MobinColors colors;

  /// Open in the window; and the colour of the reader's note on the page.
  final bool open;
  final Color? noted;

  @override
  Widget build(BuildContext context) {
    final art = wearing, fill = open ? colors.tintStrong : noted?.withValues(alpha: .45), ink = open ? colors.accent : colors.ink;
    if (art == null && numberFramed) return NumberFrame(number: number, size: size, letters: letters, ink: ink, line: open ? colors.accent : colors.mark, fill: fill);
    final own = art?.numberSize, box = own == null ? size : Size(own.width * size.height / own.height, size.height), text = art != null && numberFramed ? letters * .9 : letters;
    return CustomPaint(
      painter: art == null || !numberFramed ? null : OrnPainter(art.ink(dark: colors.dark).number, own!, mirrored: rightPage(number)),
      child: SizedBox.fromSize(
        size: box,
        child: Center(
          child: Transform.translate(
            offset: Offset(0, -text * numberLow),
            child: DecoratedBox(
              decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(4)),
              child: Text(
                ar(number),
                style: TextStyle(fontFamily: 'Amiri', fontSize: text, height: 1, leadingDistribution: TextLeadingDistribution.even, color: ink, decoration: open ? TextDecoration.underline : null, decorationColor: ink),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
