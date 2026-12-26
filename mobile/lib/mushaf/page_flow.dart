// «تكبير وتصغير النص» (the web app's reflow()): the page's own words, as printed, set again in bigger lines that run the
// width of the screen, one page at a time, the page scrolled down. Nothing of the ink is redrawn: every word, ayah
// number and quarter sign is moved whole (a word never breaks from the number that closes its ayah, nor a quarter's
// sign from the word after it), the surah's banner and the basmala keep a line of their own, and the lines are
// justified but for the last of a paragraph. All in the page's units.
import 'dart:math' as math;
import 'dart:ui';

import 'page_data.dart';
import 'page_layout.dart';

class _Line {
  _Line(this.el, this.n, this.b, this.words, this.block);
  final MNode el;
  final int n;
  final Rect b;
  final List<MNode> words;
  final bool block;
  double c = 0;
  final toks = <_Tok>[];
}

class _Tok {
  _Tok(this.el, this.b, {this.mark = false, this.lead = false});
  final MNode el;
  final Rect b;
  final bool mark, lead;
  late _Line line;
  double gap = 0;
}

class _Cluster {
  _Cluster(this.toks, this.w, this.gap, {this.open = false});
  final List<_Tok> toks;
  double w, gap;
  bool open;
}

class _FlowRow {
  _FlowRow({this.block});
  final _Line? block;
  final cls = <_Cluster>[];
  double w = 0;
  bool last = false;
}

final _made = Expando<Map<double, PageLayout>>();

/// The page set again at [zoom] (1.2 to 3: how much bigger than printed). Its view box is the new page, as wide as the
/// printed one divided by [zoom] and as tall as its rows; [PageLayout.height] is that height in page units.
PageLayout flowLayout(MushafPage page, double zoom) => (_made[page] ??= {})[zoom] ??= _flow(page, zoom);

PageLayout _flow(MushafPage page, double zoom) {
  final w0 = page.width;
  final lines = [
    for (final el in page.lines)
      if (el.box != null && el.box!.width > 0)
        _Line(el, int.tryParse(el['data-line'] ?? '') ?? 0, el.box!, el.byClass('word').toList(), el.all.any((x) => x.cls == 'surah-name' || x.cls == 'basmalah') && !el.all.any((x) => x.isWord)),
  ]..sort((a, b) => a.n.compareTo(b.n));
  final text = lines.where((l) => !l.block && l.words.isNotEmpty).toList();
  if (text.isEmpty) return PageLayout.printed(page, page.height);
  // the even pitch of the printed lines, and each line's fitted centre
  var pitch = 550 / 16.2;
  double at(_Line l) => l.b.center.dy;
  var fit = at;
  if (text.length > 2) {
    final n = text.length, mx = text.fold(0.0, (t, l) => t + l.n) / n, my = text.fold(0.0, (t, l) => t + l.b.center.dy) / n;
    final sxx = text.fold(0.0, (t, l) => t + (l.n - mx) * (l.n - mx)), sxy = text.fold(0.0, (t, l) => t + (l.n - mx) * (l.b.center.dy - my));
    if (sxx != 0 && sxy / sxx > 5) {
      final p = sxy / sxx;
      pitch = p;
      fit = (l) => my + p * (l.n - mx);
    }
  }
  // every piece of ink on a text line, right to left: words, ayah numbers, quarter and prostration signs (a prostration
  // is printed as a sign after the ayah and a rule over its words: the sign is kept, the rule cannot follow the words)
  final hidden = <MNode>{};
  final extra = <_Tok>[];
  for (final el in page.root.all) {
    final sajdah = el.tag == 'path' && el.closest('sajdah-mark') != null;
    if (!(el.cls == 'ayah-mark' || el.cls == 'division-mark' || sajdah) || el.box == null) continue;
    final b = el.box!;
    if (sajdah && b.width > 5 * b.height) {
      hidden.add(el);
      continue;
    }
    if (b.width > 0) extra.add(_Tok(el, b, mark: true, lead: el.cls == 'division-mark'));
  }
  for (final l in text) {
    l.c = fit(l);
    l.toks.addAll([
      for (final w in l.words)
        if (w.box != null && w.box!.width > 0) _Tok(w, w.box!),
    ]);
  }
  for (final t in extra) {
    final l = text.fold(text.first, (best, x) => (x.c - t.b.center.dy).abs() < (best.c - t.b.center.dy).abs() ? x : best);
    if ((l.c - t.b.center.dy).abs() < pitch * 0.6) l.toks.add(t);
  }
  final side = math.max(4.0, 9 / zoom), w = w0 / zoom, avail = w - 2 * side, rows = <_FlowRow>[];
  var run = <_Cluster>[]; // the clusters of the running paragraph; a cluster never breaks (a word with the number that closes its ayah)
  void close() {
    _FlowRow? row;
    // (too wide to keep together)
    run = [
      for (final cl in run)
        if (cl.w > avail)
          for (final t in cl.toks) _Cluster([t], t.b.width, math.max(1.6, t.gap))
        else
          cl,
    ];
    for (final cl in run) {
      if (row != null && row.w + cl.gap + cl.w > avail) {
        rows.add(row);
        row = null;
      }
      row ??= _FlowRow()..w = -cl.gap;
      row.cls.add(cl);
      row.w += cl.gap + cl.w;
    }
    if (row != null) rows.add(row..last = true);
    run = [];
  }

  for (final l in lines) {
    if (l.block) {
      close();
      rows.add(_FlowRow(block: l));
      continue;
    }
    if (!text.contains(l)) continue;
    l.toks.sort((a, b) => (b.b.right).compareTo(a.b.right));
    for (var i = 0; i < l.toks.length; i++) {
      final t = l.toks[i], prev = i > 0 ? l.toks[i - 1] : null;
      t.line = l;
      t.gap = prev != null ? math.max(t.mark || prev.mark ? 0.8 : 1.5, math.min(5, prev.b.left - t.b.right)) : 2.4;
      final lastCl = run.isEmpty ? null : run.last;
      if (lastCl != null && ((t.mark && !t.lead) || lastCl.open)) {
        lastCl.toks.add(t);
        lastCl.w += t.gap + t.b.width;
        lastCl.open = false;
      } else {
        run.add(_Cluster([t], t.b.width, math.max(1.6, t.gap), open: t.lead));
      }
    }
  }
  close();
  // place the rows from the top; text rows are justified, but for the last of a paragraph
  final top = pitch * 0.35, shifts = <MNode, Shift>{}, flowRows = <List<MNode>>[];
  Rect? content;
  void grow(Rect r) => content = content == null ? r : content!.expandToInclude(r);
  for (final (i, row) in rows.indexed) {
    final cy = top + pitch * (i + 0.5);
    if (row.block != null) {
      final b = row.block!.b, k = math.min(1.0, avail / b.width), s = Shift(k, w / 2 - k * b.center.dx, cy - k * b.center.dy);
      shifts[row.block!.el] = s;
      grow(s.of(b));
      continue;
    }
    final toks = [
      for (final cl in row.cls)
        for (final (j, t) in cl.toks.indexed) (t, j > 0 ? t.gap : cl.gap),
    ];
    final gaps = toks.length - 1;
    final spare = row.last || gaps == 0 ? 0.0 : math.min(math.max(0.0, avail - row.w) / gaps, 26.0);
    var x = w - side; // the right edge, where reading starts
    for (final (j, (t, gap)) in toks.indexed) {
      if (j > 0) x -= gap + spare;
      x -= t.b.width;
      final s = Shift(1, x - t.b.left, cy - t.line.c);
      shifts[t.el] = s;
      grow(s.of(t.b));
    }
    flowRows.add([
      for (final (t, _) in toks)
        if (t.el.isWord) t.el,
    ]);
  }
  final h = top * 2 + pitch * rows.length;
  return PageLayout(Rect.fromLTWH(0, 0, w, h), const {}, h, rows.isNotEmpty && rows.first.block != null && rows.first.block!.el.all.any((x) => x.cls == 'surah-name'), shifts: shifts, hidden: hidden, rows: flowRows, content: content);
}
