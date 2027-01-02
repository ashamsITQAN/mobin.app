// The picture of what is shared (the web app's paintDoc): a card 1080 wide, always light, with the title, the service,
// the ayah as printed (or the printed lines of ayat shared alone, under the surah's name in a gold frame), the text set
// word by word in Amiri and justified, the link to what follows on a tinted band, the source, and the app's name. One
// picture of its own height for «صورة»; pages of a fixed height for a PDF, each a picture, put together as the web
// app's pdfOf() does (here each page's pixels go in deflated, where the web app's go as JPEG).
import 'dart:convert';
import 'dart:io' show ZLibCodec;
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter/services.dart' show AssetBundle;

import '../data/tajweed.dart';
import '../mushaf/page_data.dart';
import '../mushaf/page_hits.dart';
import '../mushaf/page_layout.dart';
import '../mushaf/page_painter.dart' show PageMarks;
import '../sheet/ayah_block.dart';
import '../ui/ornament.dart';
import '../ui/themes.dart';
import '../ui/colors.dart' show ar;
import 'share_doc.dart';

part 'print_doc.dart';

/// What the card needs from the app: the pages of the mushaf, the colours of the page the ayah is on (the card wears
/// only what the content is about), and whether the Quran's words are set apart in the text.
class CardArt {
  const CardArt({required this.page, this.marks = PageMarks.none, this.ayat = true, this.tj = const {}});
  final Future<MushafPage?> Function(int n) page;
  final PageMarks marks;
  final bool ayat;

  /// While the page is coloured by tajweed: each word's coloured letters, on every page of what is shared (the web
  /// app's inkAyah: a shared ayah wears the colours shown, as in the light mode — Ahmad, 19 Dec 2026).
  final Map<String, Map<int, String>> tj;
}

/// The tajweed colour of a letter of the ayat shared alone (none: the word's own ink).
Paint? Function(MNode w, MNode path, int? at) _tjInk(CardArt art) => (w, _, at) {
  final c = at == null ? null : art.tj[w['data-word-key']]?[at];
  final k = c == null ? null : tjColor(c, dark: false);
  return k == null ? null : (Paint()..color = k);
};

class CardPaint {
  CardPaint(this.lines, this.pages, [this.boxes = const []]);

  /// How many lines of text (and of the mushaf, for ayat alone) the card holds.
  final int lines;
  final List<ui.Image> pages;

  /// Ayat shared alone: each printed word's band on the card, and each ayah's number (for colouring what is recited).
  final List<CardBox> boxes;
}

/// A printed word on the card ([key] "2:7:3"; "" for an ayah's number, and for the basmala, [ayah] 0), the printed
/// line it sits on ([strip]), its band, and the foot of its line's picture.
class CardBox {
  const CardBox(this.key, this.ayah, this.strip, this.rect, this.foot);
  final String key;
  final int ayah, strip;
  final Rect rect;
  final double foot;
}

/// A picture holds at most a page of the mushaf (RANGE_PNG_LINES); one card, at most this many lines (PNG_MAX).
const rangePngLines = 15, pngMax = 60;

/// A PDF's page, in the card's units (A4 at 1080 wide).
const pdfPageH = 1528;

const _w = 1080.0, _p = 64.0, _inner = _w - 2 * _p, _lh = 68.0, _tw = _inner - 50;
const _ink = Color(0xFF1B2421), _gold = Color(0xFFA67C2E), _green = Color(0xFF0F6E56), _grey = Color(0xFF6B7773);
const _ui = 'IBM Plex Sans Arabic';

/// Content on one word marks that word alone (in the colour of its kind when the page colours it); the recurring
/// phrases of an ayah mark their words (the web app's MARK_INK, SEL_INK).
const _kindInk = {'qir': Color(0xFF7A35B5), 'gharib': Color(0xFFB0362B), 'mut': Color(0xFF0B5CAD)};
const _selInk = Color(0xFF0D6858);

/// Quranic quotations in a text: ﴿…﴾, or {…} with Arabic letters inside (AYAT).
final _ayat = RegExp(r'(﴿[^﴾]*﴾|\{[^{}]*[\u0621-\u064A][^{}]*\})');

class _Item {
  _Item(this.h, this.draw);
  final double h;
  final void Function(Canvas g, double y) draw;
}

class _Run {
  _Run(this.t, this.w, {this.kind = '', this.q = false});
  final String t, kind;
  final double w;
  final bool q;
}

class _Word {
  final runs = <_Run>[];
  double w = 0;
}

class _Line {
  _Line(this.words, this.used, this.last, this.ltr);
  final List<_Word> words;
  final double used;
  final bool last, ltr;
}

TextStyle _amiri([Color c = _ink]) => TextStyle(fontFamily: 'Amiri', fontSize: 36, color: c);
TextStyle _plex(double size, Color c, [FontWeight w = FontWeight.w400]) => TextStyle(fontFamily: _ui, fontSize: size, color: c, fontWeight: w);

TextPainter _tp(String t, TextStyle s, {bool ltr = false}) => TextPainter(
  text: TextSpan(text: t, style: s),
  textDirection: ltr ? TextDirection.ltr : TextDirection.rtl,
)..layout();

/// As a canvas's fillText: the text's baseline at [base]; its right edge at [x] (or its left, or its middle).
void _fill(Canvas g, String t, TextStyle s, double x, double base, {String align = 'right', bool ltr = false}) {
  final tp = _tp(t, s, ltr: ltr), b = tp.computeDistanceToActualBaseline(TextBaseline.alphabetic);
  final left = switch (align) {
    'left' => x,
    'center' => x - tp.width / 2,
    _ => x - tp.width,
  };
  tp.paint(g, Offset(left, base - b));
}

/// Splits [s] around [re], the matches kept at odd places (as a string's split with a group in JavaScript).
List<String> _splitKeep(String s, RegExp re) {
  final out = <String>[];
  var at = 0;
  for (final m in re.allMatches(s)) {
    out
      ..add(s.substring(at, m.start))
      ..add(m[0]!);
    at = m.end;
  }
  out.add(s.substring(at));
  return out;
}

/// The lines a text takes on the card: word by word, a footnote's number hugging the word before it, a book's page
/// mark standing as a word of its own.
List<_Line> _wrap(String text, bool ayat) {
  final space = _tp(' ', _amiri()).width, out = <_Line>[];
  for (final par in text.split('\n')) {
    final words = <_Word>[];
    _Word? cur;
    for (final piece in _splitKeep(par, RegExp('(\u0001[^\u0002]*\u0002|\u0003[^\u0004]*\u0004)'))) {
      if (piece.isEmpty) continue;
      final kind = piece[0] == '\u0001' ? 'pm' : (piece[0] == '\u0003' ? 'ref' : '');
      if (kind.isNotEmpty) {
        final t = piece.substring(1, piece.length - 1);
        final w = _tp(t, kind == 'pm' ? _plex(20, _grey) : _plex(21, _green, FontWeight.w600)).width + (kind == 'pm' ? 18 : 4);
        if (cur == null || kind == 'pm') words.add(cur = _Word());
        cur.runs.add(_Run(t, w, kind: kind));
        cur.w += w;
        if (kind == 'pm') cur = null;
        continue;
      }
      for (final (i, seg) in _splitKeep(piece, _ayat).indexed) {
        for (final tok in _splitKeep(seg, RegExp(r'\s+'))) {
          if (tok.isEmpty) continue;
          if (tok.trim().isEmpty) {
            cur = null;
            continue;
          }
          if (cur == null) words.add(cur = _Word());
          final w = _tp(tok, _amiri()).width;
          cur.runs.add(_Run(tok, w, q: i.isOdd && ayat));
          cur.w += w;
        }
      }
    }
    final ltr = !RegExp('[\u0600-\u06FF]').hasMatch(par);
    var line = <_Word>[];
    var used = 0.0;
    void flush(bool last) {
      out.add(_Line(line, used, last, ltr));
      line = [];
      used = 0;
    }

    for (final wd in words) {
      final need = (line.isNotEmpty ? space : 0) + wd.w;
      if (used + need > _tw && line.isNotEmpty) flush(false);
      used += (line.isNotEmpty ? space : 0) + wd.w;
      line.add(wd);
    }
    flush(true);
  }
  return out;
}

void _drawLine(Canvas g, _Line ln, double y, Color ink) {
  final space = _tp(' ', _amiri()).width, gaps = ln.words.length - 1;
  final extra = !ln.last && gaps > 0 ? math.min((_tw - ln.used) / gaps, 26.0) : 0.0, edge = _w - _p - 28;
  var x = ln.ltr ? edge - _tw : edge;
  final align = ln.ltr ? 'left' : 'right';
  for (final wd in ln.words) {
    for (final r in wd.runs) {
      if (r.kind == 'ref') {
        _fill(g, r.t, _plex(21, _green, FontWeight.w600), x + (ln.ltr ? 2 : -2), y + 28, align: align, ltr: ln.ltr);
      } else if (r.kind == 'pm') {
        final left = ln.ltr ? x : x - r.w;
        g.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(left + 1, y + 20, r.w - 2, 32), const Radius.circular(7)),
          Paint()
            ..color = const Color(0xFFC9CFC8)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
        _fill(g, r.t, _plex(20, _grey), left + r.w / 2, y + 44, align: 'center');
      } else {
        _fill(g, r.t, _amiri(r.q ? _green : ink), x, y + 46, align: align, ltr: ln.ltr);
      }
      x += ln.ltr ? r.w : -r.w;
    }
    x += (ln.ltr ? 1 : -1) * (space + extra);
  }
}

/// A piece of a printed page: the part [view] of it (in page units), the outlines [nodes] under it, drawn [w] wide.
class _Piece {
  _Piece(this.view, this.nodes, this.w, [List<(String, int, Rect)> bands = const []]) : h = w * view.height / view.width {
    // each word's band (the web app's .hit), in the piece's own picture
    final k = w / view.width;
    for (final (key, ayah, r) in bands) {
      final x0 = math.max(0.0, (r.left - view.left) * k), y0 = math.max(0.0, (r.top - view.top) * k);
      final x1 = math.min(w, (r.right - view.left) * k), y1 = math.min(h, (r.bottom - view.top) * k);
      if (x1 > x0 && y1 > y0) boxes.add((key, ayah, Rect.fromLTRB(x0, y0, x1, y1)));
    }
  }
  final Rect view;
  final List<MNode> nodes;
  final double w, h;
  final boxes = <(String, int, Rect)>[];

  /// Each outline under the piece with the paint it is drawn in, in the order of the page.
  /// [mark]: draws the theme's own mark of an ayah, where the page wears one.
  void each(
    Paint Function(MNode word) wordInk,
    Paint? Function(MNode word, MNode path, int? letter) letterInk,
    void Function(MNode path, Paint p) out,
    void Function(OrnArt art, MNode mark) mark,
  ) {
    final art = wearing, gold = Paint()..color = _gold;
    void draw(MNode n, Paint p, MNode? word, int? at) {
      if (n.isWord) {
        word = n;
        p = wordInk(n);
      }
      if (n.cls == 'banner') return;
      at = int.tryParse(n['data-at'] ?? '') ?? at;
      if (art != null && n.cls == 'ayah-mark') mark(art, n);
      if (n.path != null) {
        if (art != null && n['data-kind'] == 'ayah_mark_ornament') return;
        out(n, n['data-kind'] == 'ayah_mark_ornament' ? gold : ((word == null ? null : letterInk(word, n, at)) ?? p));
        return;
      }
      for (final c in n.children) {
        draw(c, p, word, at);
      }
    }

    final ink = Paint()..color = _ink;
    for (final n in nodes) {
      draw(n, ink, null, null);
    }
  }

  void paint(Canvas g, Offset at, Paint Function(MNode word) wordInk, Paint? Function(MNode word, MNode path, int? letter) letterInk) {
    g.save();
    g.translate(at.dx, at.dy);
    g.clipRect(Rect.fromLTWH(0, 0, w, h));
    g.scale(w / view.width, h / view.height);
    g.translate(-view.left, -view.top);
    // (always in its colours by day: Ahmad, 31 Dec 2026, «يكفي الترويسة» and the ayah's mark, with no border)
    each(wordInk, letterInk, (n, p) => OrnArt.drawPath(wearing, g, n, p), (art, m) => art.drawMark(g, m, dark: false));
    g.restore();
  }
}

/// The printed lines of ayat shared alone (the web app's rangeBlock): the surah's name, the basmala when the range
/// starts the surah, then each line of the range, all lines cut to one channel up and down.
Future<({List<(String, _Piece)> strips, int lines})> _rangeStrips(ShareRange r, Future<MushafPage?> Function(int) pageOf, int Function(String key) pageOfAyah) async {
  final want = {for (var a = r.from; a <= r.to; a++) '${r.surah}:$a'}, pages = <int>[];
  for (var a = r.from; a <= r.to; a++) {
    final pg = pageOfAyah('${r.surah}:$a');
    if (pg > 0 && !pages.contains(pg)) pages.add(pg);
  }
  final out = <(String, Rect, List<MNode>, double)>[]; // kind, ink box, nodes, content width
  Rect? inkOf(Iterable<MNode> ns) {
    Rect? all;
    for (final n in ns) {
      for (final x in n.all) {
        if (x.path != null && x.box != null) all = all?.expandToInclude(x.box!) ?? x.box;
      }
      if (n.cls == 'ayah-mark' && all != null) all = all.expandToInclude(wearing?.inkOf(n) ?? all);
    }
    return all;
  }

  final first = pageOfAyah('${r.surah}:1');
  final head = first > 0 ? await pageOf(first) : null;
  if (head != null) {
    final cw = head.content?.box?.width ?? head.width;
    final nm = head.root.byClass('surah-name').where((n) => n['data-sid'] == '${r.surah}').firstOrNull, ln = nm?.closest('line');
    final hb = ln == null ? null : inkOf([ln]);
    if (ln != null && hb != null) out.add(('hdr', Rect.fromLTRB(hb.left, hb.top - 2, hb.right, hb.bottom + 2), [ln], cw));
    if (r.from == 1 && r.surah != 1 && r.surah != 9) {
      final bs = head.root.byClass('basmalah').where((n) => n['data-sid'] == null || n['data-sid'] == '${r.surah}').firstOrNull;
      final bl = bs?.closest('line') ?? bs;
      final bb = bl == null ? null : inkOf([bl]);
      if (bl != null && bb != null) out.add(('basm', Rect.fromLTRB(bb.left, bb.top - 2, bb.right, bb.bottom + 2), [bl], cw));
    }
  }
  // the lines: ink across; up and down, the channel of the line's words (the same for every line)
  final lineGeo = <(Rect ink, double mid, double up, double dn, List<MNode> nodes, double cw, List<(String, int, Rect)> bands)>[];
  for (final pg in pages) {
    final page = await pageOf(pg);
    if (page == null) continue;
    final cw = page.content?.box?.width ?? page.width, lineOf = Map<MNode, MNode?>.identity(), hits = PageHits.of(page, PageLayout.printed(page, page.height));
    // (each ayah's mark with the line it stands level with, which may be the line after its last words)
    for (final m in page.root.byClass('ayah-mark')) {
      if (want.contains(m['data-ayah-key'])) lineOf[m] = markLine(page, m);
    }
    final lines = [...page.root.byClass('line')]..sort((a, b) => (int.tryParse(a['data-line'] ?? '') ?? 0).compareTo(int.tryParse(b['data-line'] ?? '') ?? 0));
    for (final line in lines) {
      final frags = line.byClass('ayah-fragment').where((f) => want.contains(f['data-ayah-key'])).toList();
      final marks = [
        for (final e in lineOf.entries)
          if (identical(e.value, line)) e.key,
      ];
      if (frags.isEmpty && marks.isEmpty) continue;
      final nodes = [...frags, ...marks], ink = inkOf(nodes);
      if (ink == null) continue;
      Rect? band;
      for (final w in line.byClass('word')) {
        if (w.box != null) band = band?.expandToInclude(w.box!) ?? w.box;
      }
      band ??= ink;
      final mid = band.center.dy;
      // (the words of the range on the line and their ayat's numbers, each with its band)
      final bands = <(String, int, Rect)>[
        for (final n in nodes)
          for (final w in [...n.byClass('word'), if (n.cls == 'ayah-mark') n])
            if (w.box != null)
              (
                w['data-word-key'] ?? '',
                int.tryParse((w['data-word-key'] ?? w['data-ayah-key'] ?? '').split(':').elementAtOrNull(1) ?? '') ?? 0,
                (w.cls == 'ayah-mark' ? hits.marks.where((m) => identical(m.node, w)).firstOrNull?.rect : hits.word(w['data-word-key'] ?? '')?.rect) ?? w.box!,
              ),
      ];
      lineGeo.add((ink, mid, mid - math.min(band.top, ink.top), math.max(band.bottom, ink.bottom) - mid, nodes, cw, bands));
    }
  }
  final up = lineGeo.fold(0.0, (n, g) => math.max(n, g.$3)), dn = lineGeo.fold(0.0, (n, g) => math.max(n, g.$4));
  final strips = <(String, _Piece)>[
    for (final (kind, b, nodes, cw) in out) (kind, _Piece(b.inflate(1), nodes, (_inner - 80) * math.min(1, b.width / cw), [if (kind == 'basm') ('', 0, b.inflate(1))])),
    for (final g in lineGeo) ('line', _Piece(Rect.fromLTRB(g.$1.left - 1, g.$2 - up - 1, g.$1.right + 1, g.$2 + dn + 1), g.$5, (_inner - 80) * math.min(1, g.$1.width / g.$6), g.$7)),
  ];
  return (strips: strips, lines: lineGeo.length);
}

/// Lays the doc out as a flow of items and paints it: one picture of its own height ([pageH] 0), or pages of a fixed
/// height. [pageOfAyah] gives the page an ayah is printed on.
Future<CardPaint> paintDoc(ShareDoc d, CardArt art, {int pageH = 0, required int Function(String key) pageOfAyah}) async {
  final items = <_Item>[];
  if (d.range == null) items.add(_Item(64, (g, y) => _fill(g, d.title, _plex(40, _ink, FontWeight.w600), _w - _p, y + 44)));
  var count = 0;
  final boxes = <CardBox>[];
  if (d.range case final r?) {
    final got = await _rangeStrips(r, art.page, pageOfAyah);
    count = got.lines;
    Paint plain(MNode w) => Paint()..color = _ink;
    final cards = art;
    for (final (si, (kind, x)) in got.strips.indexed) {
      if (kind == 'hdr') {
        if (wearing case final art?) {
          // the theme's own header, the name within it
          const w = _inner - 40;
          final h = (w * 100 / art.headWide).roundToDouble(), f = math.min(1.0, h / 1.5 / x.h);
          items.add(
            _Item(h + 16, (g, y) {
              art.drawHead(g, Rect.fromLTWH(_p + 20, y + 6, w, h), dark: false);
              g
                ..save()
                ..translate((_w - x.w * f) / 2, y + 6 + (h - x.h * f) / 2)
                ..scale(f);
              x.paint(g, Offset.zero, plain, _tjInk(cards));
              g.restore();
            }),
          );
          continue;
        }
        items.add(
          _Item(x.h + 40, (g, y) {
            final box = Rect.fromLTWH(_p + 20, y + 6, _inner - 40, x.h + 24);
            g.drawPath(ornament(box, silhouette: true), Paint()..color = const Color(0xFFF7F1E1));
            g.drawPath(ornament(box), Paint()..color = _gold);
            x.paint(g, Offset((_w - x.w) / 2, y + 18), plain, _tjInk(art));
          }),
        );
        items.add(_Item(22, (_, _) {}));
      } else {
        items.add(
          _Item(x.h + (kind == 'basm' ? 14 : 6), (g, y) {
            final at = Offset((_w - x.w) / 2, y);
            x.paint(g, at, plain, _tjInk(art));
            for (final (key, ayah, b) in x.boxes) {
              boxes.add(CardBox(key, ayah, si, b.shift(at), y + x.h));
            }
          }),
        );
      }
    }
  }
  if (d.source.isNotEmpty) items.add(_Item(52, (g, y) => _fill(g, d.source, _plex(28, _green, FontWeight.w500), _w - _p, y + 34)));
  final sections = d.range != null ? const <ShareSection>[] : (d.sections ?? [ShareSection(key: d.ayah, page: d.page ?? 0, body: d.body)]);
  // what a single ayah marks (none for several ayat): the word, or the recurring phrases; and the tajweed colours
  final (:wordInk, :letterInk) = _inksOf(d, art);

  for (final sec in sections) {
    final page = sec.key.isEmpty || sec.page == 0 ? null : await art.page(sec.page), ink = page == null ? null : AyahInk.of(page, sec.key);
    if (ink != null) {
      final cw = page!.content?.box?.width ?? page.width;
      final imgs = [
        for (final s in ink.strips) _Piece(s.view, [...s.fragments, if (s.mark != null) s.mark!], (_inner - 80) * math.min(1, s.view.width / cw)),
      ];
      final row = ink.oneLine, gap = row ? ((_inner - 80) * .016).roundToDouble() : 0.0;
      final qH = row ? imgs.map((x) => x.h).reduce(math.max) + 18 + 42 : imgs.fold(0.0, (n, x) => n + x.h + 18) + 42;
      items.add(
        _Item(qH + 34, (g, y) {
          final box = RRect.fromRectAndRadius(Rect.fromLTWH(_p, y + 6, _inner, qH), const Radius.circular(20));
          g.drawRRect(box, Paint()..color = const Color(0xFFFAF9F3));
          g.drawRRect(
            box,
            Paint()
              ..color = const Color(0xFFD9DDD6)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2,
          );
          g.drawRect(Rect.fromLTWH(_w - _p - 6, y + 20, 6, qH - 28), Paint()..color = _gold);
          if (row) {
            // side by side, the first piece on the right
            final tw = imgs.fold(0.0, (n, x) => n + x.w) + gap * (imgs.length - 1), hh = imgs.map((x) => x.h).reduce(math.max);
            var xx = (_w + tw) / 2;
            for (final x in imgs) {
              xx -= x.w;
              x.paint(g, Offset(xx, y + 32 + (hh - x.h) / 2), wordInk, letterInk);
              xx -= gap;
            }
          } else {
            var yy = y + 32;
            for (final x in imgs) {
              x.paint(g, Offset((_w - x.w) / 2, yy), wordInk, letterInk);
              yy += x.h + 18;
            }
          }
        }),
      );
    }
    final lines = sec.body.isEmpty ? const <_Line>[] : _wrap(sec.body, art.ayat);
    count += lines.length;
    for (final l in lines) {
      final h = l.words.isNotEmpty ? _lh : _lh / 2;
      items.add(
        _Item(h, (g, y) {
          g.drawRect(Rect.fromLTWH(_w - _p - 8, y, 4, h), Paint()..color = _gold);
          _drawLine(g, l, y, _ink);
        }),
      );
    }
    if (sec.rabt.isNotEmpty) {
      final rl = _wrap(sec.rabt, art.ayat);
      count += rl.length + 1;
      items.add(_Item(18, (_, _) {}));
      for (final l in rl) {
        items.add(
          _Item(_lh, (g, y) {
            g.drawRect(Rect.fromLTWH(_p, y, _inner, _lh), Paint()..color = const Color(0xFFF5EEDA));
            g.drawRect(Rect.fromLTWH(_w - _p - 8, y, 8, _lh), Paint()..color = _gold);
            _drawLine(g, l, y, const Color(0xFF4A3A12));
          }),
        );
      }
    }
    if (d.sections != null) items.add(_Item(30, (_, _) {}));
  }
  final lines = count;
  // the source in full, on as many lines as it takes (never cut short); then the app's name in the middle
  if (d.foot.isNotEmpty) {
    final fl = <String>[], style = _plex(24, _grey);
    for (final w in d.foot.split(RegExp(r'\s+'))) {
      final t = fl.isNotEmpty ? '${fl.last} $w' : w;
      if (fl.isNotEmpty && _tp(t, style).width <= _inner) {
        fl.last = t;
      } else {
        fl.add(w);
      }
    }
    for (final (i, t) in fl.indexed) {
      items.add(_Item(i > 0 ? 36 : 62, (g, y) => _fill(g, t, style, d.range != null ? _w / 2 : _w - _p, y + (i > 0 ? 26 : 52), align: d.range != null ? 'center' : 'right')));
    }
  }
  final foot = d.foot.isNotEmpty;
  items.add(_Item(foot ? 60 : 84, (g, y) => _fill(g, 'تطبيق مبين · mobin.app', _plex(25, const Color(0xFF0F6B55), FontWeight.w600), _w / 2, y + (foot ? 44 : 62), align: 'center')));

  final total = items.fold(0.0, (n, x) => n + x.h), room = pageH > 0 ? pageH - 2 * _p : total;
  final pages = <List<_Item>>[[]];
  var used = 0.0;
  for (final it in items) {
    if (used + it.h > room && used > 0) {
      pages.add([]);
      used = 0;
    }
    pages.last.add(it);
    used += it.h;
  }
  final out = <ui.Image>[];
  for (final (n, pg) in pages.indexed) {
    final h = pageH > 0 ? pageH.toDouble() : (total + 2 * _p).ceilToDouble();
    final rec = ui.PictureRecorder(), g = Canvas(rec);
    g.drawRect(Rect.fromLTWH(0, 0, _w, h), Paint()..color = const Color(0xFFEEF1EE));
    g.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(24, 24, _w - 48, h - 48), const Radius.circular(28)), Paint()..color = const Color(0xFFFFFFFF));
    var y = _p;
    for (final it in pg) {
      it.draw(g, y);
      y += it.h;
    }
    if (pages.length > 1) _fill(g, '${ar(n + 1)} / ${ar(pages.length)}', _plex(22, _grey), _p, h - 44, align: 'left');
    out.add(await rec.endRecording().toImage(_w.toInt(), h.toInt()));
  }
  return CardPaint(lines, out, boxes);
}

/// The picture as a PNG file.
Future<Uint8List> pngOf(ui.Image im) async => (await im.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();

/// A PDF of the painted pages, one A4 page each (the web app's pdfOf; the pixels deflated).
Future<Uint8List> pdfOf(List<ui.Image> pages) async {
  final chunks = BytesBuilder(copy: false), offs = <int>[0];
  var pos = 0;
  void put(List<int> b) {
    chunks.add(b);
    pos += b.length;
  }

  void text(String s) => put(s.codeUnits);
  void obj(int n, String body, [List<int>? stream]) {
    while (offs.length <= n) {
      offs.add(0);
    }
    offs[n] = pos;
    text('$n 0 obj\n$body\n');
    if (stream != null) {
      text('stream\n');
      put(stream);
      text('\nendstream\n');
    }
    text('endobj\n');
  }

  final n = pages.length, kids = [for (var i = 0; i < n; i++) '${3 + i * 3} 0 R'].join(' ');
  text('%PDF-1.4\n');
  put([0x25, 0xE2, 0xE3, 0xCF, 0xD3, 0x0A]);
  obj(1, '<< /Type /Catalog /Pages 2 0 R >>');
  obj(2, '<< /Type /Pages /Count $n /Kids [$kids] >>');
  for (final (i, im) in pages.indexed) {
    final rgba = (await im.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List(), rgb = Uint8List(im.width * im.height * 3);
    for (var p = 0, q = 0; p < rgba.length; p += 4, q += 3) {
      rgb[q] = rgba[p];
      rgb[q + 1] = rgba[p + 1];
      rgb[q + 2] = rgba[p + 2];
    }
    final data = ZLibCodec(level: 6).encode(rgb), o = 3 + i * 3;
    const draw = 'q 595.28 0 0 841.89 0 0 cm /Im0 Do Q';
    obj(o, '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595.28 841.89] /Resources << /XObject << /Im0 ${o + 2} 0 R >> >> /Contents ${o + 1} 0 R >>');
    obj(o + 1, '<< /Length ${draw.length} >>', draw.codeUnits);
    obj(o + 2, '<< /Type /XObject /Subtype /Image /Width ${im.width} /Height ${im.height} /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /FlateDecode /Length ${data.length} >>', data);
  }
  final xref = pos, count = 3 + n * 3;
  text(
    'xref\n0 $count\n0000000000 65535 f \n${[for (var k = 1; k < count; k++) '${offs[k].toString().padLeft(10, '0')} 00000 n \n'].join()}trailer\n<< /Size $count /Root 1 0 R >>\nstartxref\n$xref\n%%EOF\n',
  );
  return chunks.takeBytes();
}
