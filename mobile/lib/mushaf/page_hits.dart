// Where a finger lands on the page, and what is shaded for it: the web app's decorate() and ayahBands(). Every word and
// every ayah number has a band of its own, reaching halfway to its neighbours on its line and filling its line's channel,
// so a touch always finds a word and colour runs along one even channel per line. Nothing of the ink is moved.
// All in the drawing's units (page units, the lines already set apart by the page's layout).
import 'dart:math' as math;
import 'dart:ui';

import 'page_data.dart';
import 'page_layout.dart';

/// The page's outlines are in printer's points and the web app's own measures (the corners of its bands) in the units
/// of its drawing, 96 to the inch: 4/3 of a point each. The same on every page.
const _unit = 4 / 3;

class Hit {
  Hit(this.node, this.rect, this.ayah, this.word);
  final MNode node;

  /// The band that takes the touch and holds the colour.
  final Rect rect;

  /// "2:7", and for a word "2:7:3" as well.
  final String ayah;
  final String? word;
  bool get isMark => word == null;
}

class SurahBanner {
  SurahBanner(this.node, this.rect, this.surah);
  final MNode node;
  final Rect rect;
  final int surah;
}

class PageHits {
  PageHits._(this.words, this.marks, this.banners);
  final List<Hit> words, marks;
  final List<SurahBanner> banners;

  /// One unit of the web app's drawing, in the page's own.
  static const unit = _unit;

  static final _made = Expando<PageHits>();

  /// The bands of [page] as [layout] sets it out (made once for a layout).
  static PageHits of(MushafPage page, PageLayout layout) => _made[layout] ??= _make(page, layout);

  static PageHits _make(MushafPage page, PageLayout layout) {
    // a node's ink where the layout has put it
    Rect placed(MNode n) => layout.placed(n);

    // (the rows of words: the printed lines, or the rows of the reflowed view)
    final rows = <_Row>[];
    final source = layout.rows != null
        ? [for (final (i, r) in layout.rows!.indexed) (i, r)]
        : [for (final line in page.lines) (int.tryParse(line['data-line'] ?? '') ?? 0, line.byClass('word').toList())];
    for (final (n, words) in source) {
      final ws = words.where((w) => w.box != null).toList();
      if (ws.isEmpty) continue;
      final rs = ws.map(placed).toList();
      rows.add(_Row(n, ws, rs, rs.map((r) => r.top).reduce(math.min), rs.map((r) => r.bottom).reduce(math.max)));
    }
    // Printed lines sit at an even pitch: a straight line is fitted through the lines' ink centres and every line gets
    // a channel of one pitch around its fitted centre, reaching (nearly) halfway to its neighbours.
    if (rows.length > 2) {
      final n = rows.length, mx = rows.fold(0.0, (t, l) => t + l.n) / n, my = rows.fold(0.0, (t, l) => t + (l.top + l.bottom) / 2) / n;
      final sxx = rows.fold(0.0, (t, l) => t + (l.n - mx) * (l.n - mx)), sxy = rows.fold(0.0, (t, l) => t + (l.n - mx) * ((l.top + l.bottom) / 2 - my));
      final pitch = sxx != 0 ? sxy / sxx : 0.0, half = pitch.abs() * 0.47;
      if (half > 0) {
        for (final l in rows) {
          final c = my + pitch * (l.n - mx);
          l.top = c - half;
          l.bottom = c + half;
        }
      }
    }
    // Ayah numbers take part in their line's channel like words do, so colour runs through them without a step.
    final markNodes = page.root.byClass('ayah-mark').where((m) => m.box != null).toList(), loose = <MNode>[];
    for (final m in markNodes) {
      final r = placed(m), cy = r.center.dy;
      final l = rows.cast<_Row?>().firstWhere((x) => cy >= x!.top && cy <= x.bottom, orElse: () => null);
      if (l != null && r.width > 0) {
        l.nodes.add(m);
        l.boxes.add(r);
      } else {
        loose.add(m);
      }
    }
    final words = <Hit>[], marks = <Hit>[];
    void add(MNode n, Rect rect) {
      if (n.cls == 'ayah-mark') {
        marks.add(Hit(n, rect, n['data-ayah-key'] ?? '', null));
      } else {
        final k = n['data-word-key'] ?? '';
        words.add(Hit(n, rect, k.split(':').take(2).join(':'), k));
      }
    }

    final cap = layout.rows != null ? 14.0 : 3.0; // (lines set again are spaced more widely)
    for (final l in rows) {
      final order = List.generate(l.boxes.length, (i) => i)..sort((i, j) => l.boxes[i].left.compareTo(l.boxes[j].left));
      for (var k = 0; k < order.length; k++) {
        final r = l.boxes[order[k]];
        // meet the neighbour halfway; where two words' ink overlaps, pull back so the bands do not double up
        final padL = k > 0 ? ((r.left - l.boxes[order[k - 1]].right) / 2).clamp(-cap, cap) : 1.0;
        final padR = k < order.length - 1 ? ((l.boxes[order[k + 1]].left - r.right) / 2).clamp(-cap, cap) : 1.0;
        add(l.nodes[order[k]], Rect.fromLTRB(r.left - padL, l.top, r.right + padR, l.bottom));
      }
    }
    for (final m in loose) {
      add(m, placed(m).inflate(1.2 * _unit));
    }
    // (in the order of the page, as the web app's are)
    final at = <MNode, int>{};
    var i = 0;
    for (final n in page.root.all) {
      at[n] = i++;
    }
    words.sort((a, b) => at[a.node]!.compareTo(at[b.node]!));
    // The surah's banner: as wide as the page's writing, a little higher than the name (the painter draws the same).
    final content = page.content?.box, banners = <SurahBanner>[];
    for (final n in page.root.byClass('surah-name')) {
      if (n.box == null || content == null) continue;
      final u = double.tryParse(n['data-scale'] ?? '') ?? 1, b = n.box!;
      // (the painter's own: in the reflowed view, as wide as the writing where it now lies, the rest scaled with its line)
      Shift? s;
      for (MNode? a = n; a != null && s == null; a = a.parent) {
        s = layout.shifts[a];
      }
      final c = layout.content, l = c == null ? content.left : (c.left - (s?.dx ?? 0)) / (s?.k ?? 1), r = c == null ? content.right : (c.right - (s?.dx ?? 0)) / (s?.k ?? 1);
      banners.add(SurahBanner(n, layout.placed(n, Rect.fromLTRB(l, b.top - 3.2 * u, r, b.bottom + 3.2 * u)), int.tryParse(n['data-sid'] ?? '') ?? 0));
    }
    return PageHits._(words, marks, banners);
  }

  /// What lies under a point of the drawing: an ayah's number first (it wins where a word's band touches it), then a
  /// word, then a surah's banner.
  Object? at(Offset p) {
    for (final m in marks) {
      if (m.rect.contains(p)) return m;
    }
    for (final w in words.reversed) {
      if (w.rect.contains(p)) return w;
    }
    for (final b in banners) {
      if (b.rect.contains(p)) return b;
    }
    return null;
  }

  Hit? word(String key) {
    for (final w in words) {
      if (w.word == key) return w;
    }
    return null;
  }

  bool hasAyah(String key) => words.any((w) => w.ayah == key) || marks.any((m) => m.ayah == key);

  /// A shaded ayah: on each of its lines one band from its first word to its last (and its number), with round ends.
  List<RRect> ayahBands(String key) {
    final rows = <Rect>[];
    for (final h in [...words, ...marks]) {
      if (h.ayah != key) continue;
      final r = h.rect, i = rows.indexWhere((u) => (u.center.dy - r.center.dy).abs() < r.height / 2);
      if (i < 0) {
        rows.add(r);
      } else {
        rows[i] = rows[i].expandToInclude(r);
      }
    }
    return [for (final u in rows) RRect.fromRectAndRadius(u, Radius.circular(math.min(6 * _unit, u.height / 3)))];
  }

  /// What a recitation shades (the ayah being recited, the reciter's breath in it, the word being said): one band
  /// on each line from the first of [of] there to the last, its corners gentler than a touched ayah's.
  static List<RRect> softBands(Iterable<Hit> of) {
    final rows = <Rect>[];
    for (final h in of) {
      final r = h.rect, i = rows.indexWhere((u) => (u.center.dy - r.center.dy).abs() < r.height / 2);
      if (i < 0) {
        rows.add(r);
      } else {
        rows[i] = rows[i].expandToInclude(r);
      }
    }
    return [for (final u in rows) RRect.fromRectAndRadius(u, Radius.circular(math.min(3.5 * _unit, u.height / 6)))];
  }

  /// A word's own band, when the word itself is shaded: round corners.
  static RRect wordBand(Hit h) => RRect.fromRectAndRadius(h.rect, const Radius.circular(5 * _unit));
}

class _Row {
  _Row(this.n, this.nodes, this.boxes, this.top, this.bottom);
  final int n;
  final List<MNode> nodes;
  final List<Rect> boxes;
  double top, bottom;
}
