import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../ui/colors.dart';
import 'page_data.dart';
import 'page_hits.dart';
import 'page_layout.dart';

/// What is shaded on a page: the ayahs under a finger, open in the window or just gone to (one band with round ends on
/// each of their lines), a word, a surah's banner; and whether the page's own surah name or number is the thing open.
@immutable
class PageLit {
  const PageLit({this.ayahs = const {}, this.found = const {}, this.gharib = const {}, this.word, this.pressedWord, this.surah, this.pressedSurah, this.head = false, this.foot = false});
  static const none = PageLit();

  final Set<String> ayahs;

  /// The words a search found ("2:7:1"), on the ayah gone to from its results: a band with square corners under
  /// each, and their ink in the accent colour.
  final Set<String> found;

  /// The words the ghareeb explains ("2:7:1"): their ink is red («تمييز الكلمات: الغريب»).
  final Set<String> gharib;

  /// The word open in the window ("2:7:3"): a stronger band, and its ink in the accent colour.
  final String? word;

  /// The word under a finger that stays.
  final String? pressedWord;

  /// The surah whose banner is open, or under a finger that stays.
  final int? surah, pressedSurah;
  final bool head, foot;

  bool get nothingDrawn => ayahs.isEmpty && found.isEmpty && word == null && pressedWord == null && surah == null && pressedSurah == null;

  @override
  bool operator ==(Object other) =>
      other is PageLit &&
      setEquals(other.ayahs, ayahs) &&
      setEquals(other.found, found) &&
      identical(other.gharib, gharib) &&
      other.word == word &&
      other.pressedWord == pressedWord &&
      other.surah == surah &&
      other.pressedSurah == pressedSurah &&
      other.head == head &&
      other.foot == foot;

  @override
  int get hashCode => Object.hash(Object.hashAllUnordered(ayahs), Object.hashAllUnordered(found), word, pressedWord, surah, pressedSurah, head, foot);
}

/// Draws the printed page inside its frame the way the browser draws the SVG: the shown part of the page is fitted
/// whole into the frame and centred (preserveAspectRatio xMidYMid meet).
class PagePainter extends CustomPainter {
  PagePainter(this.page, this.layout, this.colors, [this.lit = PageLit.none]);
  final MushafPage page;
  final PageLayout layout;
  final MobinColors colors;
  final PageLit lit;

  /// A point of the frame (of [size]) in the drawing's own units.
  static Offset toDrawing(Offset at, Size size, PageLayout layout) {
    final vb = layout.viewBox, k = math.min(size.width / vb.width, size.height / vb.height);
    return Offset((at.dx - (size.width - vb.width * k) / 2) / k + vb.left, (at.dy - (size.height - vb.height * k) / 2) / k + vb.top);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final vb = layout.viewBox, k = math.min(size.width / vb.width, size.height / vb.height);
    canvas.save();
    canvas.translate((size.width - vb.width * k) / 2, (size.height - vb.height * k) / 2);
    canvas.scale(k);
    canvas.translate(-vb.left, -vb.top);
    final ink = Paint()..color = colors.ink, gold = Paint()..color = colors.mark, accent = Paint()..color = colors.accent;
    final chosen = Set<MNode>.identity(); // the words whose ink is drawn in the accent colour
    if (!lit.nothingDrawn) {
      // the shading lies under the writing
      final hits = PageHits.of(page, layout), tint = Paint()..color = colors.tint, strong = Paint()..color = colors.tintStrong;
      for (final key in lit.ayahs) {
        for (final band in hits.ayahBands(key)) {
          canvas.drawRRect(band, tint);
        }
      }
      final pressed = lit.pressedWord == null ? null : hits.word(lit.pressedWord!), open = lit.word == null ? null : hits.word(lit.word!);
      if (pressed != null && pressed != open) canvas.drawRRect(PageHits.wordBand(pressed), tint);
      if (open != null) {
        canvas.drawRRect(PageHits.wordBand(open), strong);
        chosen.add(open.node);
      }
      for (final key in lit.found) {
        final w = hits.word(key);
        if (w == null) continue;
        // (inside a shaded ayah the ayah's own band is the shading: the word keeps only its ink)
        if (w != open && !lit.ayahs.contains(w.ayah)) canvas.drawRect(w.rect, strong);
        chosen.add(w.node);
      }
    }
    final content = page.content?.box;
    final red = lit.gharib.isEmpty ? null : (Paint()..color = colors.gharib);
    void draw(MNode n, Paint ink) {
      final dy = layout.moves[n];
      if (red != null && n.isWord && lit.gharib.contains(n['data-word-key'])) ink = red;
      if (dy != null) {
        canvas.save();
        canvas.translate(0, dy);
      }
      if (chosen.isNotEmpty && chosen.contains(n)) ink = accent;
      if (n.path != null) {
        canvas.drawPath(n.path!, !identical(ink, accent) && n['data-kind'] == 'ayah_mark_ornament' ? gold : ink);
      } else {
        // the surah's banner lies under its name, as wide as the page's writing
        if (n.cls == 'surah-name' && n.box != null && content != null) {
          final u = double.tryParse(n['data-scale'] ?? '') ?? 1, sid = int.tryParse(n['data-sid'] ?? '');
          final r = RRect.fromRectAndRadius(Rect.fromLTRB(content.left, n.box!.top - 3.2 * u, content.right, n.box!.bottom + 3.2 * u), Radius.circular(2.5 * u));
          final open = sid != null && sid == lit.surah, pressed = sid != null && sid == lit.pressedSurah;
          canvas.drawRRect(r, Paint()..color = open ? colors.tintStrong : (pressed ? colors.tint : colors.banner));
          canvas.drawRRect(
            r,
            Paint()
              ..color = open ? colors.accent : colors.mark
              ..style = PaintingStyle.stroke
              ..strokeWidth = 0.5 * u,
          );
        }
        for (final c in n.children) {
          draw(c, ink);
        }
      }
      if (dy != null) canvas.restore();
    }

    draw(page.root, ink);
    canvas.restore();
  }

  @override
  bool shouldRepaint(PagePainter old) => old.page != page || old.layout != layout || old.colors != colors || old.lit != lit;
}
