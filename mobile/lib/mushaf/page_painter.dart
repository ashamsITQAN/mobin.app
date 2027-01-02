import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../audio/player.dart' show Following;
import '../data/tajweed.dart';
import '../data/topics.dart';
import '../data/waqf.dart';
import '../recite/tasmee.dart' show ReciteLit;
import '../ui/colors.dart';
import '../ui/ornament.dart';
import '../ui/themes.dart';
import 'page_data.dart';
import 'page_hits.dart';
import 'page_layout.dart';

/// What «تمييز الكلمات» colours on a page: the words of one [kind] (the ghareeb's in red, those of a phrase that
/// recurs in blue, those the readers differ on in purple), or, for tajweed, letters: for each word the category that
/// colours each of its characters, by the character's place in the word (the page's `data-at`).
@immutable
class PageMarks {
  const PageMarks({this.kind = '', this.words = const {}, this.letters = const {}});
  static const none = PageMarks();
  final String kind;
  final Set<String> words;
  final Map<String, Map<int, String>> letters;

  bool get isEmpty => words.isEmpty && letters.isEmpty;

  /// The ink of a coloured word.
  Color? ink(MobinColors c) => words.isEmpty
      ? null
      : switch (kind) {
          'gharib' => c.gharib,
          'mut' => c.mut,
          'qir' => c.qir,
          _ => null,
        };
}

/// The ink of the outlines under a node as the page's marks colour them: [word] colours a whole word, [letter] the
/// outline of one character (the web app's `g.word.gh path` and its like, and `path[data-tj]`).
class MarkInk {
  MarkInk(this.marks, MobinColors colors) : _colors = colors, _word = marks.ink(colors) == null ? null : (Paint()..color = marks.ink(colors)!);
  final PageMarks marks;
  final MobinColors _colors;
  final Paint? _word;
  final _tj = <String, Paint?>{};

  Paint? word(String? key) => _word != null && key != null && marks.words.contains(key) ? _word : null;
  Map<int, String>? letters(String? key) => key == null ? null : marks.letters[key];
  Paint? letter(Map<int, String>? of, int? at) {
    final cat = of == null || at == null ? null : of[at];
    if (cat == null) return null;
    return _tj[cat] ??= switch (tjColor(cat, dark: _colors.dark)) {
      final c? => Paint()..color = c,
      _ => null,
    };
  }
}

/// What a page wears whatever is touched: the subjects of the thematic division, each shaded in one of two colours in
/// turn with a bar before its first word, and the reader's own notes: the ayah or the word a note is on is shaded in
/// the note's colour, a surah's banner and the page's number the same (the web app's markTopics() and paintNoted()).
@immutable
class PageGround {
  const PageGround({this.topics, this.strength = .32, this.noted = const {}, this.waqf});
  static const none = PageGround();

  /// The thematic division while the reader has it on.
  final Topics? topics;

  /// How strong its two colours are («وضوح ألوان التفصيل الموضوعي»): .16, .32 or .52 of the first colour, and four
  /// fifths of that of the second.
  final double strength;

  /// The colour of each note, by the note's own name: "ayah:2:7", "word:2:7:3", "surah:2", "page:3".
  final Map<String, Color> noted;

  /// «مرشد» while the reader has it on: the sentences of the ayat shaded in two tones in turn, and the subjects drawn as
  /// lines under their words instead of shading.
  final Waqf? waqf;

  bool get isEmpty => topics == null && noted.isEmpty && waqf == null;

  /// The shade of a subject.
  Color topic(Topic t, MobinColors c) => t.odd ? c.topicB.withValues(alpha: strength * .8) : c.topicA.withValues(alpha: strength);

  /// The page's number, when the page carries a note: its fill over the paper, and its edge.
  Color? page(int number) => noted['page:$number'];
}

/// What is shaded on a page: the ayahs under a finger, open in the window or just gone to (one band with round ends on
/// each of their lines), a word, a surah's banner; and whether the page's own surah name or number is the thing open.
@immutable
class PageLit {
  const PageLit({
    this.ayahs = const {},
    this.found = const {},
    this.marks = PageMarks.none,
    this.ground = PageGround.none,
    this.follow = Following.none,
    this.recite,
    this.word,
    this.pressedWord,
    this.surah,
    this.pressedSurah,
    this.head = false,
    this.foot = false,
    this.bookmarks = const [],
    this.wird = const {},
    this.heard = false,
  });
  static const none = PageLit();

  /// A recitation plays to be listened to (not taking turns): «مرشد» is for reading by eye, so its shades step aside
  /// (the web app's body:has(#player:not([hidden]):not(.qt)) .wq-bands; Ahmad, 22 Dec 2026).
  final bool heard;

  /// The ayahs of this page in today's wird of the reading plan (the web app's g.ayah-fragment.wird): a faint gold
  /// under each of their words, over the other shades of reading.
  final Set<String> wird;

  /// The reader's marks of memorising, reading and revising, each with the ayah it is on (the web app's paintMarks):
  /// the inside of the ayah's end mark filled with the kind's colour, several on one ayah in upright strips.
  final List<(String kind, String ayah)> bookmarks;

  final Set<String> ayahs;

  /// The words a search found ("2:7:1"), on the ayah gone to from its results: a band with square corners under
  /// each, and their ink in the accent colour.
  final Set<String> found;

  /// The words or letters «تمييز الكلمات» colours.
  final PageMarks marks;

  /// The subjects and the reader's notes.
  final PageGround ground;

  /// What a recitation lights: the passage being memorised in the faintest shade (hidden, all but, while the learner
  /// recites it), the ayah being recited, the reciter's breath in it, and the word being said, each a band with
  /// gentle corners, one over the other (the web app's paintNow() and paintWords()).
  final Following follow;

  /// «تسميع» is on: the words read and the word reached, the places to look at again, and what is hidden until it
  /// is read. The colours of reading (the ghareeb, recurring phrases, readings, tajweed, subjects, notes) step aside,
  /// and what has been read is not tinted, so that no colour reads as right or wrong.
  final ReciteLit? recite;

  /// The word open in the window ("2:7:3"): a stronger band, and its ink in the accent colour.
  final String? word;

  /// The word under a finger that stays.
  final String? pressedWord;

  /// The surah whose banner is open, or under a finger that stays.
  final int? surah, pressedSurah;
  final bool head, foot;

  bool get nothingDrawn => wird.isEmpty && recite == null && follow.isEmpty && ayahs.isEmpty && found.isEmpty && word == null && pressedWord == null && surah == null && pressedSurah == null;

  @override
  bool operator ==(Object other) =>
      other is PageLit &&
      setEquals(other.ayahs, ayahs) &&
      setEquals(other.found, found) &&
      identical(other.marks, marks) &&
      identical(other.ground, ground) &&
      other.follow == follow &&
      identical(other.recite, recite) &&
      other.word == word &&
      other.pressedWord == pressedWord &&
      other.surah == surah &&
      other.pressedSurah == pressedSurah &&
      other.head == head &&
      other.foot == foot &&
      listEquals(other.bookmarks, bookmarks) &&
      setEquals(other.wird, wird) &&
      other.heard == heard;

  @override
  int get hashCode =>
      Object.hash(Object.hashAllUnordered(ayahs), Object.hashAllUnordered(found), word, pressedWord, surah, pressedSurah, head, foot, Object.hashAll(bookmarks), Object.hashAllUnordered(wird), heard);
}

/// Draws the printed page inside its frame the way the browser draws the SVG: the shown part of the page is fitted
/// whole into the frame and centred (preserveAspectRatio xMidYMid meet).
class PagePainter extends CustomPainter {
  PagePainter(this.page, this.layout, this.colors, [this.lit = PageLit.none, this.airy = true]);
  final MushafPage page;
  final PageLayout layout;
  final MobinColors colors;
  final PageLit lit;

  /// The lines stand apart (a page filling a phone, or set again bigger): the theme's header of a surah has more room.
  final bool airy;

  /// The theme of ornaments the page is dressed in.
  final OrnArt? art = wearing;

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
    // (in the recitation the guide stays, and the reader's word is shaded over it)
    final rc = lit.recite, ground = rc != null ? (lit.ground.waqf == null ? PageGround.none : PageGround(waqf: lit.ground.waqf)) : lit.ground, follow = lit.follow;
    MNode? said; // the word being recited: written in the paper's colour on the accent
    final faint = Set<MNode>.identity(); // the words of a passage hidden while the learner recites it
    PageHits? hits;
    if (!lit.nothingDrawn || !ground.isEmpty) {
      // The shading lies under the writing. A whole ayah under a finger, open or gone to is one band with round ends
      // on each of its lines, and its words' own shades give way to it. Elsewhere a word or a number wears one shade,
      // the first of: its ayah's note, a search's find, its own note, its being open, its subject, a finger on it
      // (the order the web app's rules come out in).
      final h = hits = PageHits.of(page, layout), tint = Paint()..color = colors.tint, strong = Paint()..color = colors.tintStrong;
      if (ground.waqf case final wq? when !lit.heard) _waqf(canvas, h, wq);
      if (ground.waqf != null && ground.topics != null && rc == null) _topicLines(canvas, h, ground.topics!);
      for (final key in lit.ayahs) {
        for (final band in h.ayahBands(key)) {
          canvas.drawRRect(band, tint);
        }
      }
      if (!follow.isEmpty) {
        // the recitation's three layers, weakest to strongest, each one band per line
        void bands(Iterable<Hit> of, Color colour) {
          final paint = Paint()..color = colour;
          for (final band in PageHits.softBands(of)) {
            canvas.drawRRect(band, paint);
          }
        }

        if (follow.now != null && !lit.ayahs.contains(follow.now)) bands(h.words.where((w) => w.ayah == follow.now), colors.tint);
        if (follow.breath.isNotEmpty) bands(h.words.where((w) => follow.breath.contains(w.word)), colors.tintStrong);
        if (follow.word != null) bands(h.words.where((w) => w.word == follow.word), colors.accent);
      }
      final soft = Paint()..color = colors.tintSoft;
      final wird = Paint()..color = colors.dark ? const Color.fromRGBO(211, 176, 103, .07) : const Color.fromRGBO(190, 140, 40, .09);
      final shades = <String, Paint?>{};
      Paint? ofAyah(String ayah) => shades['n$ayah'] ??= switch (ground.noted['ayah:$ayah']) {
        final c? => Paint()..color = c.withValues(alpha: .42),
        _ => null,
      };
      Paint? ofTopic(String ayah) => shades['t$ayah'] ??= switch (ground.waqf != null ? null : ground.topics?.ofKey(ayah)) {
        final t? => Paint()..color = ground.topic(t, colors),
        _ => null,
      };
      // The recitation: a place to look at again is highlighted red (the review list names it in words), the word
      // reached yellow (where the reader is, not a verdict), a prompted word for a moment; the other words of the
      // ayah being read wear nothing.
      final review = rc == null ? null : (Paint()..color = colors.gharib.withValues(alpha: .34)), reached = rc == null ? null : (Paint()..color = const Color(0xFFF2C200).withValues(alpha: .48));
      final reading = rc?.nowAyah ?? '';
      for (final w in h.words) {
        final open = w.word == lit.word, found = lit.found.contains(w.word), pressed = w.word == lit.pressedWord;
        if (open || found) chosen.add(w.node);
        if (rc != null) {
          final mine = rc.flagged.contains(w.word) ? review : (w.word == rc.now ? reached : null);
          if (mine != null) {
            canvas.drawRect(w.rect, mine);
            continue;
          }
          if (w.ayah == reading) continue;
          if (rc.hide && rc.hints.contains(w.word)) {
            canvas.drawRect(w.rect, strong);
            continue;
          }
        }
        final passage = follow.seg.contains(w.ayah) || follow.segWords.contains(w.word);
        // (taking turns: a hidden word shows once the learner has read it)
        if (passage && follow.hide && !(follow.turn && follow.breath.contains(w.word))) faint.add(w.node);
        if (w.word == follow.word) said = w.node;
        if (lit.ayahs.contains(w.ayah) && !open) continue;
        // (what is being recited wears the recitation's bands only)
        if (w.ayah == follow.now || w.word == follow.word || follow.breath.contains(w.word)) continue;
        final own = ground.noted['word:${w.word}'];
        final shade =
            (passage ? soft : null) ??
            ofAyah(w.ayah) ??
            (found
                ? strong
                : own != null
                ? (Paint()..color = own.withValues(alpha: .62))
                : open
                ? strong
                : lit.wird.contains(w.ayah)
                ? wird // (the day's portion, the faintest: a note's colour is seen over it — Ahmad, 24 Dec 2026)
                : ofTopic(w.ayah) ?? (pressed ? tint : null));
        if (shade == null) continue;
        // (the word open or under a finger has round corners)
        if (open || pressed) {
          canvas.drawRRect(PageHits.wordBand(w), shade);
        } else {
          canvas.drawRect(w.rect, shade);
        }
      }
      if (!ground.isEmpty) {
        for (final m in h.marks) {
          if (lit.ayahs.contains(m.ayah)) continue;
          final shade = ofAyah(m.ayah) ?? ofTopic(m.ayah);
          if (shade != null) canvas.drawRect(m.rect, shade);
        }
      }
    }
    final content = page.content?.box;
    final marks = rc != null || lit.marks.isEmpty ? null : MarkInk(lit.marks, colors);
    final paper = Paint()..color = colors.paper, faded = Map<Paint, Paint>.identity();
    Shift? set; // the shift of the element being drawn, in the reflowed view
    void draw(MNode n, Paint ink, [Map<int, String>? tj, int? at, bool hidden = false]) {
      if (layout.hidden.isNotEmpty && layout.hidden.contains(n)) return;
      final dy = layout.moves[n], shift = layout.shifts[n], outer = set;
      if (n.isWord && faint.isNotEmpty && faint.contains(n)) hidden = true;
      // (the recitation hides a word altogether until it is read, and an ayah's number with it when the reader chose that)
      if (rc != null && rc.hide) {
        if (n.isWord && !rc.wordShown(n['data-word-key'] ?? '')) return;
        if (n.cls == 'ayah-mark' && !rc.markShown(n['data-ayah-key'] ?? '')) return;
      }
      if (marks != null && n.isWord) {
        final key = n['data-word-key'];
        ink = marks.word(key) ?? ink;
        tj = marks.letters(key);
      }
      if (dy != null) {
        canvas.save();
        canvas.translate(0, dy);
      }
      if (shift != null) {
        canvas.save();
        canvas.translate(shift.dx, shift.dy);
        canvas.scale(shift.k);
        set = shift;
      }
      // (the word open in the window, or found, is written in the accent colour whatever colours it had)
      if (chosen.isNotEmpty && chosen.contains(n)) {
        ink = accent;
        tj = null;
      }
      if (identical(n, said)) {
        ink = paper;
        tj = null;
      }
      if (tj != null) {
        at = int.tryParse(n['data-at'] ?? '') ?? at;
        if (n.path != null) ink = marks!.letter(tj, at) ?? ink;
      }
      final art = this.art;
      if (art != null && n.cls == 'ayah-mark') {
        // the theme's own mark about the number, and the reader's mark inside it
        if (hidden) canvas.saveLayer(null, Paint()..color = const Color(0x0F000000));
        art.drawMark(canvas, n, dark: colors.dark);
        if (hidden) canvas.restore();
        if (lit.bookmarks.isNotEmpty) _markFill(canvas, n);
      }
      if (art != null && n['data-kind'] == 'ayah_mark_ornament') {
        // (the page's own ring is not drawn)
      } else if (n.path != null) {
        if (lit.bookmarks.isNotEmpty && n['data-kind'] == 'ayah_mark_ornament' && n.box != null) _markFill(canvas, n);
        var pen = !identical(ink, accent) && n['data-kind'] == 'ayah_mark_ornament' ? gold : ink;
        // (hidden: six parts in a hundred of its ink, so the learner sees where the passage lies and no more)
        if (hidden) pen = faded[pen] ??= (Paint()..color = pen.color.withValues(alpha: pen.color.a * .06));
        OrnArt.drawPath(art, canvas, n, pen);
      } else {
        // the surah's banner lies under its name, as wide as the page's writing
        if (n.cls == 'surah-name' && n.box != null && content != null) {
          final u = double.tryParse(n['data-scale'] ?? '') ?? 1, sid = int.tryParse(n['data-sid'] ?? '');
          // (set again, as wide as the writing where it now lies)
          final c = layout.content, l = c == null ? content.left : (c.left - (set?.dx ?? 0)) / (set?.k ?? 1), r0 = c == null ? content.right : (c.right - (set?.dx ?? 0)) / (set?.k ?? 1);
          final r = Rect.fromLTRB(l, n.box!.top - ornamentPad * u, r0, n.box!.bottom + ornamentPad * u);
          final open = sid != null && sid == lit.surah, pressed = sid != null && sid == lit.pressedSurah;
          // (a surah the reader wrote a note on: its banner in the note's colour)
          final noted = sid == null ? null : ground.noted['surah:$sid'];
          // (in the ayah's own ornament, as wide as the writing: [ornament])
          if (art != null) {
            final h = math.min(r.width * 100 / art.headWide, n.box!.height * (airy ? 1.6 : 1.36));
            art.drawHead(canvas, Rect.fromCenter(center: Offset(r.center.dx, n.box!.center.dy), width: r.width, height: h), dark: colors.dark);
          }
          canvas.drawPath(ornament(r, silhouette: true), Paint()..color = noted?.withValues(alpha: .42) ?? (open ? colors.tintStrong : (pressed ? colors.tint : colors.banner)));
          if (art == null) canvas.drawPath(ornament(r), Paint()..color = open ? colors.accent : colors.mark);
        }
        for (final c in n.children) {
          draw(c, ink, tj, at, hidden);
        }
      }
      if (shift != null) {
        canvas.restore();
        set = outer;
      }
      if (dy != null) canvas.restore();
    }

    draw(page.root, ink);
    // A bar before the first word of each subject (on its right, where the reading starts), so the division never
    // depends on colour alone: 1.2 units of the web app's drawing wide, as high as the word's band.
    if (ground.topics != null && hits != null) {
      final bar = Paint()..color = colors.topicBar, wide = 1.2 * PageHits.unit;
      for (final w in hits.words) {
        if (ground.topics!.starts.contains(w.word)) canvas.drawRect(Rect.fromLTRB(w.rect.right - wide, w.rect.top, w.rect.right, w.rect.bottom), bar);
      }
    }
    canvas.restore();
  }

  /// The colours of the three marks (.bm-hifz, .bm-read, .bm-rev).
  static const markColours = {'hifz': Color(0xFF0F6E56), 'read': Color(0xFF185FA5), 'rev': Color(0xFF993C1D)};

  /// The same inside an ayah's end mark (.bmf-*): the colour at 42 parts in a hundred, lighter ones on the dark page.
  static const _fillLight = {'hifz': Color(0x6B0F6E56), 'read': Color(0x6B185FA5), 'rev': Color(0x6B993C1D)};
  static const _fillDark = {'hifz': Color(0x733CBE96), 'read': Color(0x735AA0EB), 'rev': Color(0x73E17850)};

  /// The marks' flags, in points of the screen whatever the page's size: 17 high, as wide as their letter and 3 on
  /// each side (17 at least), rounded but for the corner that points down at the number, with a ring of the paper's
  /// colour 1.5 wide; standing on the number's top, 3 into it, the second of one ayah 19 to the right.
  /// One box for each line a run of bands lies on, from its first to its last there (the web app's bandRows).
  static List<Rect> _rows(Iterable<Rect> of) {
    final rows = <Rect>[];
    for (final r in of) {
      final mid = r.center.dy, u = rows.indexWhere((x) => (x.center.dy - mid).abs() < r.height / 2);
      if (u >= 0) {
        rows[u] = rows[u].expandToInclude(r);
      } else {
        rows.add(r);
      }
    }
    return rows;
  }

  // «مرشد»: each sentence of an ayah on its lines, in its tone, a little inside the line's channel
  void _waqf(Canvas canvas, PageHits h, Waqf wq) {
    final dark = colors.dark;
    final a = Paint()..color = dark ? const Color.fromRGBO(134, 168, 242, .16) : const Color.fromRGBO(59, 111, 216, .13);
    final b = Paint()..color = dark ? const Color.fromRGBO(104, 201, 150, .15) : const Color.fromRGBO(46, 157, 106, .15);
    final ayat = <String, Map<int, Rect>>{};
    for (final w in h.words) {
      if (!wq.guide.containsKey(w.ayah)) continue;
      ayat.putIfAbsent(w.ayah, () => {})[int.parse(w.word!.substring(w.ayah.length + 1))] = w.rect;
    }
    ayat.forEach((ayah, words) {
      for (final (f, t, tone) in wq.sentences(ayah, words: words.keys.reduce((x, y) => x > y ? x : y))) {
        for (final u in _rows([for (var n = f; n <= t; n++) ?words[n]])) {
          final r = Rect.fromLTWH(u.left, u.top + u.height * .06, u.width, u.height * .88), rad = math.min(3.5 * PageHits.unit, u.height / 6);
          canvas.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(rad)), tone.isOdd ? b : a);
        }
      }
    });
  }

  // with the guide on, each subject is a line under its words in its colour (the web app's topicLines)
  void _topicLines(Canvas canvas, PageHits h, Topics topics) {
    final by = <String, (int, List<Rect>)>{};
    for (final x in [...h.words, ...h.marks]) {
      final t = topics.ofKey(x.ayah);
      if (t == null) continue;
      by.putIfAbsent('${t.surah}:${t.index}', () => (t.index, [])).$2.add(x.rect);
    }
    for (final (i, rs) in by.values) {
      final p = Paint()..color = i.isOdd ? colors.topicB : colors.topicA;
      for (final u in _rows(rs)) {
        final hh = math.max(1.2 * PageHits.unit, u.height * .09);
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(u.left, u.bottom - hh, u.width, hh), Radius.circular(hh / 2)), p);
      }
    }
  }

  /// A mark fills the inside of the ayah's end mark (the web app's markFill): an ellipse in the ornament's inner field,
  /// behind the ornament and the number; two or three kinds on one ayah share it in upright strips, the first on the
  /// right. The field is a share of the ornament's box, one for each print: the current print's ornament is taller than
  /// wide (0.41 of its width and 0.29 of its height each side of its middle), the 1405 print's wider than tall (0.31, 0.33).
  void _markFill(Canvas canvas, MNode n) {
    MNode? g = n;
    while (g != null && g.cls != 'ayah-mark') {
      g = g.parent;
    }
    final key = g?['data-ayah-key'];
    if (key == null) return;
    final kinds = [
      for (final (kind, at) in lit.bookmarks)
        if (at == key) kind,
    ];
    if (kinds.isEmpty) return;
    final Rect field;
    if (art?.place(n) case (final k, final at)) {
      final a = art!;
      field = Rect.fromCenter(center: at + a.markMiddle * k, width: a.theme.field.$1 * 2 * k, height: a.theme.field.$2 * 2 * k);
    } else {
      final b = n.box!, tall = b.width < b.height;
      field = Rect.fromCenter(center: b.center, width: b.width * (tall ? .817 : .62), height: b.height * (tall ? .581 : .66));
    }
    final fills = colors.dark ? _fillDark : _fillLight, w = field.width / kinds.length;
    for (final (i, kind) in kinds.indexed) {
      canvas.save();
      if (kinds.length > 1) canvas.clipRect(Rect.fromLTWH(field.right - (i + 1) * w, field.top, w, field.height));
      canvas.drawOval(field, Paint()..color = fills[kind] ?? colors.tint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(PagePainter old) => old.page != page || old.layout != layout || old.colors != colors || old.lit != lit || old.airy != airy || !identical(old.art, art);
}
