// A service's text as the web app shows it (its richText()): the publisher's words unchanged. Editorial footnotes
// arrive wrapped in ¬ … ¥: each becomes a numbered reference in the text and a numbered note under it. The printed
// book's page marks (ج1 ص109) stay in the line as a small tag, and the Quran's own words (﴿…﴾, or {…} holding Arabic
// letters) are set in the mushaf's typeface. A long text is cut at 700 letters, with a button that shows it whole.
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ClipOp;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../ui/colors.dart';
import '../ui/on_point.dart';

sealed class Piece {
  const Piece();
}

class Plain extends Piece {
  const Plain(this.text);
  final String text;
}

/// Words of the Quran quoted in the text.
class Quote extends Piece {
  const Quote(this.text);
  final String text;
}

/// A volume and page of the printed book.
class PageMark extends Piece {
  const PageMark(this.text);
  final String text;
}

/// The number of a footnote, where it stands in the text.
class NoteRef extends Piece {
  const NoteRef(this.n);
  final int n;
}

class RichNote {
  RichNote(this.n, this.body);

  /// Its number; none for a note that came beside the text (the «الهامش» of an entry).
  final int? n;
  final List<Piece> body;
}

class RichDoc {
  RichDoc(this.text, this.notes);
  final List<Piece> text;
  final List<RichNote> notes;
}

final _pageMark = RegExp(r'^ج\s*\d+\s*ص\s*\d+$'), _note = RegExp('¬[^¥]*¥?'), _ayat = RegExp('(﴿[^﴾]*﴾|\\{[^{}]*[\u0621-\u064A][^{}]*\\})');

/// [s] with its quotations of the Quran set apart (when [quotes]).
List<Piece> withAyat(String s, bool quotes) {
  if (!quotes) return [Plain(s)];
  final out = <Piece>[];
  var from = 0;
  for (final m in _ayat.allMatches(s)) {
    if (m.start > from) out.add(Plain(s.substring(from, m.start)));
    out.add(Quote(m[0]!));
    from = m.end;
  }
  if (from < s.length) out.add(Plain(s.substring(from)));
  return out;
}

/// The text of an entry read into its pieces. [quotes] sets the Quran's words apart in the text, [noteQuotes] in the
/// notes.
RichDoc parseRich(String str, {List<String> extraNotes = const [], required bool quotes, required bool noteQuotes}) {
  final text = <Piece>[], notes = <RichNote>[];
  var from = 0, n = 0;
  for (final m in _note.allMatches(str)) {
    if (m.start > from) text.addAll(withAyat(str.substring(from, m.start), quotes));
    from = m.end;
    final body = m[0]!.replaceAll(RegExp(r'^¬|¥$'), '').trim();
    if (body.isEmpty) continue;
    if (_pageMark.hasMatch(body)) {
      text.addAll([const Plain(' '), PageMark(ar(body)), const Plain(' ')]);
      continue;
    }
    n += 1;
    text.add(NoteRef(n));
    notes.add(RichNote(n, withAyat(body, noteQuotes)));
  }
  if (from < str.length) text.addAll(withAyat(str.substring(from), quotes));
  for (final t in extraNotes) {
    notes.add(RichNote(null, [Plain(t)]));
  }
  return RichDoc(text, notes);
}

/// A text longer than 700 letters, cut at the last space before that (never inside a footnote); null for a text short
/// enough to be shown whole.
String? shortOf(String v) {
  const limit = 700;
  if (v.length <= limit) return null;
  var cut = v.lastIndexOf(' ', limit);
  // (a text with no space to cut at is cut as the web app's own arithmetic cuts it)
  final open = cut < 0 ? (v.startsWith('¬') ? 0 : -1) : v.lastIndexOf('¬', cut), shut = cut < 0 ? (v.startsWith('¥') ? 0 : -1) : v.lastIndexOf('¥', cut);
  if (open > shut) cut = open;
  return '${v.substring(0, cut < 0 ? v.length - 1 : cut)} …';
}

/// The pieces with their spaces as a browser sets them: runs of spaces are one space, and none stands at the head of
/// a line or at its end. [lines] keeps the text's own line ends (white-space: pre-line); without it they are spaces.
List<Piece> spaced(List<Piece> pieces, {required bool lines}) {
  final out = <Piece>[];
  var open = true; // a space here would be a second one, or stand at the head of a line
  String? lastText() => out.isNotEmpty && (out.last is Plain || out.last is Quote) ? (out.last is Plain ? (out.last as Plain).text : (out.last as Quote).text) : null;
  for (final p in pieces) {
    if (p is NoteRef || p is PageMark) {
      out.add(p);
      open = false;
      continue;
    }
    var t = p is Plain ? p.text : (p as Quote).text;
    t = t.replaceAll(RegExp(r'\r\n?'), '\n');
    t = lines ? t.replaceAll(RegExp(r'[ \t]*\n[ \t]*'), '\n').replaceAll(RegExp(r'[ \t]+'), ' ') : t.replaceAll(RegExp(r'[ \t\n]+'), ' ');
    if (open) t = t.replaceFirst(RegExp(r'^ +'), '');
    if (t.startsWith('\n')) {
      // the line ends here: a space left at the end of the piece before goes
      final before = lastText();
      if (before != null && before.endsWith(' ')) {
        final cut = before.substring(0, before.length - 1);
        out[out.length - 1] = out.last is Plain ? Plain(cut) : Quote(cut);
      }
    }
    if (t.isEmpty) continue;
    out.add(p is Plain ? Plain(t) : Quote(t));
    open = t.endsWith(' ') || t.endsWith('\n');
  }
  // nothing hangs at the very end
  while (out.isNotEmpty && (out.last is Plain || out.last is Quote)) {
    final t = lastText()!, cut = t.replaceFirst(RegExp(r'[ \n]+$'), '');
    if (cut == t) break;
    if (cut.isEmpty) {
      out.removeLast();
    } else {
      out[out.length - 1] = out.last is Plain ? Plain(cut) : Quote(cut);
      break;
    }
  }
  return out;
}

final _letter = RegExp(r'\p{L}', unicode: true);

/// The way a text runs, by its first letter (the web app's dir="auto").
TextDirection directionOf(String s) {
  final m = _letter.firstMatch(s);
  if (m == null) return TextDirection.ltr;
  final c = m[0]!.runes.first;
  return (c >= 0x590 && c <= 0x8ff) || (c >= 0xfb1d && c <= 0xfdff) || (c >= 0xfe70 && c <= 0xfefc) ? TextDirection.rtl : TextDirection.ltr;
}

String plainOf(List<Piece> pieces) => pieces
    .map(
      (p) => switch (p) {
        Plain(:final text) => text,
        Quote(:final text) => text,
        PageMark(:final text) => text,
        NoteRef() => '',
      },
    )
    .join();

const _ui = 'IBM Plex Sans Arabic', _naskh = 'Amiri', _quran = 'Amiri Quran';

// ---------- lines as a browser sets them ----------
// A line that holds words of the Quran in the mushaf's typeface is taller than the others, and by how much is the
// browser's own arithmetic: it takes each face's rise and fall in whole points, shares the line's spare room above and
// below (the upper share rounded down), and a line is as high as its tallest run above the baseline and its deepest
// below. The same is worked out here and asked of each run, so that every line stands where the web app's stands.
// (A face's rise and fall as parts of its size, from the fonts' own tables.)
const _amiri = (1.124, .634), _amiriQuran = (1.815, .634);

/// The points a browser gives a run of [size] in [face] above and below its baseline, on lines of [height] times the
/// size.
(double, double) _lineBox((double, double) face, double size, double height) {
  final a = (face.$1 * size).roundToDouble(), d = (face.$2 * size).roundToDouble(), line = size * height;
  final up = a + ((line - (a + d)) / 2).floorToDouble();
  return (up, line - up);
}

/// How far below the browser's baseline this engine sets a paragraph's own writing (its spare room is shared evenly,
/// to the fraction). The paragraph is drawn that much higher.
double sinks(double size, double height) => _amiri.$1 * size + (size * height - (_amiri.$1 + _amiri.$2) * size) / 2 - _lineBox(_amiri, size, height).$1;

/// The engine draws a line's letters on a whole point of the paragraph's own measure, so of that distance only a part
/// is seen: none when the paragraph is written at its own size, the nearest fifth of a point when written five times
/// as large (see [Scaled]). The paragraph is drawn higher by the part that is seen...
double drawnSink(double size, double height, [double k = 1]) => (sinks(size, height) * k + .5).floorToDouble() / k;

/// ...and what stands in a line by measure (a footnote's number, a page mark) is set by the line as reckoned, not as
/// drawn: it is lifted by the rest.
double heldSink(double size, double height, [double k = 1]) => sinks(size, height) - drawnSink(size, height, k);

/// The height to ask for a quotation of [size] inside a paragraph of [base] and [height], so that it rises above the
/// baseline exactly as far as the browser's does.
double _quoteHeight(double base, double height, double size) {
  final up = _lineBox(_amiriQuran, size, height).$1 + sinks(base, height);
  return (2 * up - _amiriQuran.$1 * size + _amiriQuran.$2 * size) / size;
}

// The mushaf's typeface lacks a few of the signs a quotation may hold (the open tanween of the Uthmani writing among
// them). A browser writes such a letter, with its signs, in the next face of its list (Amiri) and gives the line no
// more room for it. The same is done here by hand: left to itself, this engine would make the line deeper.
final _lacking = RegExp(
  '[\u0600-\u0604\u0606-\u060B\u060D-\u0614\u0616\u061C\u061D\u0620\u063B-\u063F\u0659-\u065B\u065D-\u065F\u066A-\u066D\u0672-\u0679\u067B-\u06A0\u06A2-\u06B9\u06BB-\u06CB\u06CD-\u06D5\u06EE\u06EF\u06FA-\u06FF\u0750-\u077F\u08A0\u08AC\u08B6-\u08BD\u08D1\u08E4-\u08EF\u08F4-\u08FE]',
);
final _cluster = RegExp(r'[^\p{M}]\p{M}*|\p{M}+', unicode: true);

/// The web app's page shapes every word by itself: nothing a face does reaches over a space (Amiri draws a kaf nearer
/// to the word before it, and the page does not show that). A space written in a language of its own ends the run of
/// letters shaped together here too, and each word is as wide as the page's.
final _gap = RegExp('[ \u00a0]+');
const _alone = TextStyle(locale: Locale('en'));
InlineSpan apart(String text, {TextStyle? style}) {
  if (!_gap.hasMatch(text)) return TextSpan(text: text, style: style);
  final out = <InlineSpan>[];
  var at = 0;
  for (final m in _gap.allMatches(text)) {
    if (m.start > at) out.add(TextSpan(text: text.substring(at, m.start)));
    out.add(TextSpan(text: m[0], style: _alone));
    at = m.end;
  }
  if (at < text.length) out.add(TextSpan(text: text.substring(at)));
  return TextSpan(style: style, children: out);
}

InlineSpan _quote(String text, double size, double height, double k, Color color) {
  final style = TextStyle(fontFamily: _quran, fontFamilyFallback: const [_naskh], fontSize: size * k, height: height, color: color);
  if (!_lacking.hasMatch(text)) return apart(text, style: style);
  final runs = <(bool, StringBuffer)>[];
  for (final m in _cluster.allMatches(text)) {
    final other = _lacking.hasMatch(m[0]!);
    if (runs.isEmpty || runs.last.$1 != other) runs.add((other, StringBuffer()));
    runs.last.$2.write(m[0]);
  }
  return TextSpan(
    style: style,
    children: [for (final (other, t) in runs) apart('$t', style: other ? const TextStyle(fontFamily: _naskh, height: 1) : null)],
  );
}

/// A word in the mushaf's face by itself (with the letters that face lacks written in the next, as a browser does).
InlineSpan quranWord(String text, double size, Color color) => _quote(text, size, 1, 1, color);

/// A sign of pausing that follows a word of an ayah after a space («سَمْعِهِمْ ۖ»), in a paragraph of [size] on lines
/// of [height] times that. The web app gives the space and the sign together a quarter of the size, with the sign
/// over that room at the height of the writing's own marks. (Its fonts come in parts, and no part holds both the
/// space and the sign: a browser writes the two in a face of the device, so the sign's own look differs from one
/// device to another; and where a line ends at the word, the sign falls alone to the next line and is thrown from
/// there to the head of the line before. Neither is copied here.) Set in a line by this engine, the sign is thrown
/// far above it too; so the line keeps only the room, and the sign is drawn over the middle of it as over a short
/// stroke of the line, of which only what is above the stroke is shown (as in the list of what a search found). The
/// sign never leaves its word: at the end of a line it stands just past the line's end.
List<InlineSpan> pauseSign(String sign, {required double size, required double height, required Color color, double k = 1, FontWeight weight = FontWeight.w400}) {
  final style = TextStyle(fontFamily: _naskh, fontSize: size * k, height: 1, color: color, fontWeight: weight);
  final (space, _) = _label(' ', style);
  final room = size * k / 4;
  return [
    // (the sign takes no room of its own, so it is never too wide for the line its word is on; the room is a space
    // made a quarter of the size wide, which a line that ends there drops as it drops any space)
    held(
      Held(
        size: const Size(0, 1),
        rise: 1,
        lift: heldSink(size, height, k) * k,
        child: CustomPaint(painter: _SignPainter(sign, style, size * k / 18, room)),
      ),
    ),
    TextSpan(
      text: ' ',
      style: TextStyle(locale: const Locale('en'), fontSize: size * k * room / space.width, height: 1),
    ),
  ];
}

class _SignPainter extends CustomPainter {
  _SignPainter(this.sign, this.style, this.unit, this.room);
  final String sign;
  final TextStyle style;

  /// A point of a writing of 18, in this writing's measure; and the room the sign stands over, which begins where
  /// this is drawn and runs on with the writing (to the left).
  final double unit, room;

  @override
  void paint(Canvas canvas, Size size) {
    final p = TextPainter(
      text: TextSpan(text: 'ـ$sign', style: style),
      textDirection: TextDirection.rtl,
    )..layout();
    final base = p.computeDistanceToActualBaseline(TextBaseline.alphabetic), mid = -room / 2, line = size.height;
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(mid - 14 * unit, line - 60 * unit, mid + 14 * unit, line - 4 * unit));
    p.paint(canvas, Offset(mid - p.width / 2, line - base));
    canvas.restore();
    p.dispose();
  }

  @override
  bool shouldRepaint(_SignPainter old) => old.sign != sign || old.style != style || old.unit != unit || old.room != room;
}

/// The web app's line under a word of a recurring phrase (`text-decoration-thickness:1px; text-underline-offset:5px`
/// on 17px Amiri Bold), as a browser draws it: one point thick, from 5 to 6 points under the letters' line, left out
/// from a point before to a point after every shape of the word that crosses its middle. This engine's own underline
/// stands where the face says (3 points lower, thinner) and is never broken, so the line is drawn here. It takes no
/// room and stands straight after [word] (at its left end): it runs under the word, and [before] that under the room
/// of a stop sign that follows. [gaps]: the crossings, from/to in turn, in points at a size of 17 from the word's left
/// end (assets/data/mark-gaps.json, made by tool/mark_gaps.py).
InlineSpan underMark(String word, {required double size, required double height, required Color color, double k = 1, double before = 0, List<double> gaps = const []}) {
  final (box, _) = _label(word, TextStyle(fontFamily: _naskh, fontSize: size * k, height: 1, fontWeight: FontWeight.w700));
  return held(
    Held(
      size: const Size(0, 1),
      rise: 1,
      lift: heldSink(size, height, k) * k,
      child: CustomPaint(painter: _UnderPainter(color, -before * k, box.width, k, [for (final g in gaps) g * size / 17 * k])),
    ),
  );
}

class _UnderPainter extends CustomPainter {
  _UnderPainter(this.color, this.from, this.to, this.unit, this.gaps);
  final Color color;

  /// The line's ends, a point of the writing, and the crossings, all in the measure the paragraph is laid out in.
  final double from, to, unit;
  final List<double> gaps;

  @override
  void paint(Canvas canvas, Size size) {
    final top = size.height + 5 * unit, bottom = size.height + 6 * unit;
    canvas.save();
    // (cleared as a browser clears: a point of the screen is either in the line or out of it)
    for (var i = 0; i + 1 < gaps.length; i += 2) {
      canvas.clipRect(Rect.fromLTRB(gaps[i] - unit, top - unit, gaps[i + 1] + unit, bottom + unit), clipOp: ClipOp.difference, doAntiAlias: false);
    }
    canvas.drawRect(Rect.fromLTRB(from, top, to, bottom), Paint()..color = color);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_UnderPainter old) => old.color != color || old.from != from || old.to != to || old.unit != unit || !listEquals(old.gaps, gaps);
}

/// How a paragraph of an entry is written: the web app's `.proj p.text`. Sizes are given times [k] (see [Scaled]).
TextStyle textStyle(MobinColors c, {double size = 18, double height = 2, Color? color, double k = 1}) =>
    TextStyle(fontFamily: _naskh, fontSize: size * k, height: height, leadingDistribution: TextLeadingDistribution.even, color: color ?? c.ink, fontWeight: FontWeight.w400);

/// Every line is at least as high as the paragraph's own writing makes it, also one that holds none of it.
StrutStyle strutOf({double size = 18, double height = 2, double k = 1}) => StrutStyle(fontFamily: _naskh, fontSize: size * k, height: height, leadingDistribution: TextLeadingDistribution.even);

// ---------- a paragraph spread to both margins as a browser spreads it ----------
// Spreading a line, this engine makes all its spaces equally wide and leaves a no-break space as it is. A browser adds
// the same amount to every space, the no-break one too, so the spaces inside a quotation (written larger) stay wider
// than the others. So the lines are found first, and each is then written by itself with the browser's share added to
// its spaces: every word stands where the web app's stands.

/// What stands in a line among the letters, of a measure known before the line is set (a footnote's number, a page
/// mark).
class Held extends StatelessWidget {
  const Held({super.key, required this.size, required this.rise, required this.child, this.lift = 0, this.reach = 0, this.gaps = 0, this.wider});
  final Size size;

  /// From its top down to the line the letters stand on.
  final double rise;

  /// How far above the place the line gives it it is drawn.
  final double lift;

  /// How far around what is drawn a finger still touches it. (A footnote's number is a few points wide and high: a
  /// browser on a phone gives a touch beside so small a link to the link; here the number takes it by this much.)
  final double reach;
  final Widget child;

  /// The spaces in its own writing, which take their share when the line is spread (a browser widens the space
  /// inside a page mark as any other), and the same thing with so much added to each of them.
  final int gaps;
  final Held Function(double extra)? wider;

  @override
  Widget build(BuildContext context) => _HeldBox(size: size, lift: lift, reach: reach, child: child);
}

/// A box of a set size whose child is drawn [lift] above it, and is touched where it is drawn (and [reach] around).
class _HeldBox extends SingleChildRenderObjectWidget {
  const _HeldBox({required this.size, required this.lift, required this.reach, super.child});
  final Size size;
  final double lift, reach;

  @override
  _RenderHeld createRenderObject(BuildContext context) => _RenderHeld(size, lift, reach);

  @override
  void updateRenderObject(BuildContext context, _RenderHeld renderObject) => renderObject.set(size, lift, reach);
}

class _RenderHeld extends RenderProxyBox {
  _RenderHeld(this._want, this._lift, this._reach);
  Size _want;
  double _lift, _reach;

  void set(Size want, double lift, double reach) {
    if (want != _want) markNeedsLayout();
    if (lift != _lift) markNeedsPaint();
    _want = want;
    _lift = lift;
    _reach = reach;
  }

  @override
  double computeMinIntrinsicWidth(double height) => _want.width;
  @override
  double computeMaxIntrinsicWidth(double height) => _want.width;
  @override
  double computeMinIntrinsicHeight(double width) => _want.height;
  @override
  double computeMaxIntrinsicHeight(double width) => _want.height;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.constrain(_want);

  @override
  void performLayout() {
    size = constraints.constrain(_want);
    child?.layout(BoxConstraints.tight(size));
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child != null) context.paintChild(child!, offset.translate(0, -_lift));
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) => transform.translateByDouble(0, -_lift, 0, 1);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) => result.addWithPaintOffset(
    offset: Offset(0, -_lift),
    position: position,
    hitTest: (result, at) => child?.hitTest(result, position: at) ?? false,
  );
}

/// A line of writing whose held things with a [Held.reach] take the touches that fall that near them. (A line gives a
/// thing in it only the touches inside the place it keeps for it, and a raised number is drawn mostly above its own.)
class _Reach extends SingleChildRenderObjectWidget {
  const _Reach({super.child});

  @override
  _RenderReach createRenderObject(BuildContext context) => _RenderReach();
}

class _RenderReach extends RenderProxyBox {
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!size.contains(position)) return false;
    RenderBox? best;
    var near = double.infinity;
    void look(RenderObject o) {
      final c = o is _RenderHeld && o._reach > 0 ? o.child : null;
      if (c != null && o is _RenderHeld) {
        final at = c.globalToLocal(position, ancestor: this);
        final dx = math.max(0.0, math.max(-at.dx, at.dx - c.size.width)), dy = math.max(0.0, math.max(-at.dy, at.dy - c.size.height));
        final d = math.max(dx, dy);
        if (d <= o._reach && d < near) {
          near = d;
          best = c;
        }
        return;
      }
      o.visitChildren(look);
    }

    look(this);
    final c = best;
    if (c != null) {
      final hit = result.addWithPaintTransform(
        transform: c.getTransformTo(this),
        position: position,
        // (a touch beside it is one on its nearest point)
        hitTest: (result, at) => c.hitTest(result, position: Offset(math.max(0, math.min(at.dx, c.size.width - .01)), math.max(0, math.min(at.dy, c.size.height - .01)))),
      );
      if (hit) {
        result.add(BoxHitTestEntry(this, position));
        return true;
      }
    }
    return super.hitTest(result, position: position);
  }
}

InlineSpan held(Held h) => WidgetSpan(alignment: PlaceholderAlignment.baseline, baseline: TextBaseline.alphabetic, child: h);

/// The measure of a short label and how far down its letters stand.
(Size, double) _label(String text, TextStyle style) {
  final tp = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.rtl,
  )..layout();
  final out = (tp.size, tp.computeDistanceToActualBaseline(TextBaseline.alphabetic));
  tp.dispose();
  return out;
}

InlineSpan _pageMarkSpan(String text, MobinColors c, double size, double height, double k) {
  final style = TextStyle(fontFamily: _ui, fontSize: size * .62 * k, height: 17 / 11.16, color: c.muted, fontWeight: FontWeight.w400, letterSpacing: 0);
  final (box, rise) = _label(text, style);
  final gaps = ' '.allMatches(text).length;
  Held make(double extra) => Held(
    size: Size(box.width + extra * gaps + 10 * k, box.height + 2 * k),
    rise: rise + k,
    lift: heldSink(size, height, k) * k,
    gaps: gaps,
    wider: gaps == 0 ? null : make,
    child: Container(
      padding: EdgeInsets.symmetric(horizontal: 4 * k),
      decoration: BoxDecoration(
        border: Border.all(color: c.line, width: k),
        borderRadius: BorderRadius.circular(4 * k),
      ),
      child: Text(
        text,
        textDirection: TextDirection.rtl,
        softWrap: false,
        overflow: TextOverflow.visible,
        style: style.copyWith(wordSpacing: extra),
      ),
    ),
  );
  return held(make(0));
}

class Para extends StatefulWidget {
  const Para({super.key, required this.spans, required this.style, required this.strut, required this.direction, this.sink = 0, this.k = 1, this.spread = true});

  /// Letters, and [held] things among them.
  final List<InlineSpan> spans;
  final TextStyle style;
  final StrutStyle strut;
  final TextDirection direction;

  /// How much higher each line is drawn than it is laid (see [drawnSink]), in the paragraph's own measure.
  final double sink;

  /// How many times as large as shown the paragraph is written (see [Scaled]).
  final double k;

  /// Whether its lines are spread to both margins (all but the last), or each begins at the start and ends where
  /// its words end.
  final bool spread;

  @override
  State<Para> createState() => _ParaState();
}

/// A line of a paragraph: where it begins and ends in the writing, what is added to each of its spaces, and the spaces
/// the engine would pass over, each with its own width.
typedef _Line = ({int from, int to, double extra, Map<int, double> stuck, double height});

class _ParaState extends State<Para> {
  List<Object?> _made = const [];
  List<_Line> _lines = const [];
  Map<int, int> _heldAt = const {}; // where in the writing each held thing stands: the place, and which it is
  static final _space = RegExp('[ \u00a0]');

  static List<Held> _helds(InlineSpan span) {
    final out = <Held>[];
    span.visitChildren((s) {
      if (s is WidgetSpan) out.add(s.child as Held);
      return true;
    });
    return out;
  }

  static List<PlaceholderDimensions> _holders(InlineSpan span) => [
    for (final h in _helds(span)) PlaceholderDimensions(size: h.size, alignment: PlaceholderAlignment.baseline, baseline: TextBaseline.alphabetic, baselineOffset: h.rise),
  ];

  /// What everything the lines depend on comes to.
  static List<Object?> _mark(InlineSpan span) {
    final out = <Object?>[];
    span.visitChildren((s) {
      if (s is TextSpan) {
        out
          ..add(s.text)
          ..add(s.style?.fontSize)
          ..add(s.style?.fontFamily)
          ..add(s.style?.fontWeight)
          ..add(s.style?.height);
      } else if (s is WidgetSpan) {
        out.add((s.child as Held).size);
      }
      return true;
    });
    return out;
  }

  /// The part of [span] between two places of its writing (a held thing counts as one letter).
  static InlineSpan? _cut(InlineSpan span, int from, int to, List<int> at) {
    if (span is! TextSpan) {
      final i = at[0]++;
      return i >= from && i < to ? span : null;
    }
    String? text;
    if (span.text != null) {
      final a = at[0], b = a + span.text!.length;
      at[0] = b;
      final lo = math.max(a, from), hi = math.min(b, to);
      // (within a line a no-break space is a space like any other, and takes its share of the spreading)
      if (lo < hi) text = span.text!.substring(lo - a, hi - a).replaceAll('\u00a0', ' ');
    }
    final kids = <InlineSpan>[];
    for (final c in span.children ?? const <InlineSpan>[]) {
      final k = _cut(c, from, to, at);
      if (k != null) kids.add(k);
    }
    if (text == null && kids.isEmpty) return null;
    return TextSpan(text: text, style: span.style, children: kids.isEmpty ? null : kids);
  }

  /// One line of [whole], written by itself: a held thing with spaces of its own made wider by their share, and each
  /// space the engine would pass over set as a gap of the width it should have.
  InlineSpan _lineOf(TextSpan whole, List<Held> helds, _Line l) {
    if (l.extra == 0) return _cut(whole, l.from, l.to, [0])!;
    final out = <InlineSpan>[];
    var start = l.from;
    void letters(int end) {
      if (end > start) out.add(_cut(whole, start, end, [0])!);
      start = end + 1;
    }

    for (var i = l.from; i < l.to; i++) {
      if (_heldAt[i] case final n?) {
        letters(i);
        out.add(held(helds[n].wider?.call(l.extra) ?? helds[n]));
      } else if (l.stuck[i] case final own?) {
        letters(i);
        out.add(held(Held(size: Size(own + l.extra, 1), rise: 1, child: const SizedBox())));
      }
    }
    letters(l.to);
    return TextSpan(
      style: TextStyle(wordSpacing: l.extra),
      children: out,
    );
  }

  /// The lines of the paragraph in [width].
  List<_Line> _find(TextSpan root, double width, Locale? locale, TextScaler scaler) {
    TextPainter set(InlineSpan span, {double? within}) =>
        TextPainter(text: span, textDirection: widget.direction, strutStyle: widget.strut, locale: locale, textScaler: scaler, maxLines: within == null ? 1 : null)
          ..setPlaceholderDimensions(_holders(span))
          ..layout(maxWidth: within ?? double.infinity);
    double wide(TextPainter p, int i) => p.getBoxesForSelection(TextSelection(baseOffset: i, extentOffset: i + 1)).fold(0, (w, b) => w + (b.right - b.left));

    final text = root.toPlainText(includeSemanticsLabels: false), helds = _helds(root);
    _heldAt = {};
    for (var i = 0; i < text.length; i++) {
      if (text.codeUnitAt(i) == 0xFFFC) _heldAt[i] = _heldAt.length;
    }
    final all = set(root, within: width);
    final out = <_Line>[];
    var at = 0;
    while (at < text.length) {
      final bounds = all.getLineBoundary(TextPosition(offset: at));
      final next = bounds.end > at ? bounds.end : text.length;
      var end = next;
      while (end > at && text.codeUnitAt(end - 1) == 0x20) {
        end--;
      }
      if (end > at) {
        var line = (from: at, to: end, extra: 0.0, stuck: <int, double>{}, height: 0.0);
        final plain = set(_lineOf(root, helds, line)), height = plain.height;
        line = (from: at, to: end, extra: 0.0, stuck: line.stuck, height: height);
        // (the last line of a paragraph is not spread)
        var gaps = widget.spread && next < text.length ? _space.allMatches(text.substring(at, end)).length : 0;
        if (gaps > 0) {
          for (var i = at; i < end; i++) {
            if (_heldAt[i] case final n?) gaps += helds[n].gaps;
          }
          final extra = (width - plain.width) / gaps;
          if (extra > 0) {
            line = (from: at, to: end, extra: extra, stuck: <int, double>{}, height: height);
            // The engine widens most spaces by what is asked, and passes over some (one that opens the line, one
            // after a held thing, one before a row of dots). The line is set and measured, and each space found no
            // wider than it was is set as a gap; then once more, until the line fills its row.
            for (var round = 0; round < 4; round++) {
              final spread = set(_lineOf(root, helds, line));
              var found = false;
              if ((spread.width - width).abs() > .02) {
                for (var i = at; i < end; i++) {
                  if (text.codeUnitAt(i) != 0x20 && text.codeUnitAt(i) != 0xa0 || line.stuck.containsKey(i)) continue;
                  final own = wide(plain, i - at);
                  if (wide(spread, i - at) - own < extra - .01) {
                    line.stuck[i] = own;
                    found = true;
                  }
                }
              }
              spread.dispose();
              if (!found) break;
            }
          }
        }
        plain.dispose();
        out.add(line);
      }
      at = next;
    }
    all.dispose();
    return out;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final locale = Localizations.maybeLocaleOf(context), scaler = MediaQuery.textScalerOf(context);
      final root = TextSpan(style: DefaultTextStyle.of(context).style.merge(widget.style), children: widget.spans);
      final made = [box.maxWidth, locale, scaler, widget.direction, widget.spread, widget.style.fontSize, widget.style.height, ..._mark(root)];
      if (!listEquals(made, _made)) {
        _lines = _find(root, box.maxWidth, locale, scaler);
        _made = made;
      }
      final plain = TextSpan(children: widget.spans), helds = _helds(plain);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // A browser keeps heights in sixty-fourths of a point, cut off: a line of 26.6 points is one of 26 and 38
          // sixty-fourths, and a hundred such lines end over half a point higher than a hundred of 26.6. Each line is
          // given that height here. And it draws every line of writing from a whole point (see OnPoint).
          for (final l in _lines)
            SizedBox(
              height: (l.height / widget.k * 64 + 1e-6).floorToDouble() / 64 * widget.k,
              child: OverflowBox(
                alignment: Alignment.topCenter,
                minHeight: l.height,
                maxHeight: l.height,
                child: OnPoint(
                  child: Transform.translate(
                    offset: Offset(0, -widget.sink),
                    child: _Reach(
                      child: Text.rich(
                        _lineOf(plain, helds, l),
                        style: widget.style,
                        strutStyle: widget.strut,
                        textAlign: TextAlign.start,
                        textDirection: widget.direction,
                        softWrap: false,
                        overflow: TextOverflow.visible,
                        maxLines: 1,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}

/// The spans of [pieces] inside a paragraph of size [size] on lines of [height] times that. [gharib] writes the
/// quotations as the ghareeb's words (red, a little larger) and not as quotations of an ayah. [ref] draws the number of
/// a footnote.
List<InlineSpan> spansOf(List<Piece> pieces, MobinColors c, {double size = 18, double height = 2, bool gharib = false, double k = 1, InlineSpan Function(NoteRef ref)? ref}) => [
  for (final p in pieces)
    switch (p) {
      Plain(:final text) => apart(text),
      Quote(:final text) => _quote(text, size * (gharib ? 1.12 : 1.08), _quoteHeight(size, height, size * (gharib ? 1.12 : 1.08)), k, gharib ? c.gharib : c.accent),
      PageMark(:final text) => _pageMarkSpan(text, c, size, height, k),
      NoteRef() => ref?.call(p) ?? const TextSpan(),
    },
];

/// The pieces of a text, a list for each of its own lines (white-space: pre-line). Each is set as a paragraph of its
/// own: a line that ends where the text ends it is not spread to the margin, and nothing follows it on its line.
List<List<Piece>> linesOf(List<Piece> pieces) {
  final out = <List<Piece>>[[]];
  for (final p in spaced(pieces, lines: true)) {
    if (p is! Plain && p is! Quote) {
      out.last.add(p);
      continue;
    }
    final parts = (p is Plain ? p.text : (p as Quote).text).split('\n');
    for (final (i, t) in parts.indexed) {
      if (i > 0) out.add([]);
      if (t.isNotEmpty) out.last.add(p is Plain ? Plain(t) : Quote(t));
    }
  }
  return out;
}

/// The lines of an entry's text, one paragraph under another, each line standing where the web app's stands.
class RichLines extends StatelessWidget {
  const RichLines(this.pieces, {super.key, required this.colors, required this.direction, this.gharib = false, this.ref});
  final List<Piece> pieces;
  final MobinColors colors;
  final TextDirection direction;
  final bool gharib;
  final InlineSpan Function(NoteRef ref)? ref;

  /// One line of the source: a paragraph of the text.
  static Widget line(List<Piece> l, MobinColors colors, TextDirection direction, {bool gharib = false, InlineSpan Function(NoteRef ref)? ref}) => l.isEmpty
      ? const SizedBox(height: 36) // a line left empty in the text
      : Para(
          spans: spansOf(l, colors, gharib: gharib, ref: ref),
          style: textStyle(colors),
          strut: strutOf(),
          direction: direction,
          sink: drawnSink(18, 2),
        );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [for (final l in linesOf(pieces)) line(l, colors, direction, gharib: gharib, ref: ref)],
  );
}

/// Lays its child out [k] times as large and shows it [k] times smaller. A line of writing here stands on a whole
/// number of points (see ExactText); written five times as large, a line of 26.6 is one of 133, and stays exact.
class Scaled extends StatelessWidget {
  const Scaled({super.key, required this.k, required this.child});
  final double k;
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => FittedBox(
      fit: BoxFit.fitWidth,
      alignment: Alignment.topCenter,
      child: SizedBox(width: box.maxWidth * k, child: child),
    ),
  );
}

/// One paragraph of an entry with no footnotes of its own (the «الربط» of an ayah).
class RichPara extends StatelessWidget {
  const RichPara(this.text, {super.key, required this.colors, required this.ayat});
  final String text;
  final MobinColors colors;
  final bool ayat;

  @override
  Widget build(BuildContext context) => RichLines(withAyat(text, ayat), colors: colors, direction: directionOf(text));
}

class RichTextView extends StatefulWidget {
  const RichTextView({super.key, required this.text, this.extraNotes = const [], this.gharib = false, required this.ayat, required this.colors});
  final String text;

  /// Notes that came beside the text.
  final List<String> extraNotes;

  /// The entry of the ghareeb: what it quotes are the words it explains.
  final bool gharib;

  /// Whether the Quran's words are set apart (the reader's choice in the settings).
  final bool ayat;
  final MobinColors colors;

  @override
  State<RichTextView> createState() => RichTextViewState();
}

class RichTextViewState extends State<RichTextView> {
  late final String? _short = shortOf(widget.text);
  bool _whole = false;
  late RichDoc _doc;
  late List<List<Piece>> _lines;
  final _refs = <int, GlobalKey>{}, _notes = <int, GlobalKey>{};
  int? _hotRef, _hotNote;
  Timer? _cool;

  /// A whole text can be very long (at-Tabari's on one ayah reaches 65,000 letters, over a thousand lines), and
  /// setting it all in one go would hold the screen still for a second or more. So after «عرض النص كاملًا» the first
  /// screens of it are set at once and the rest a few paragraphs with every frame, below what is being read: how many
  /// of its parts (the paragraphs, then the notes) are set so far; none when all are.
  int? _set;
  bool _growing = false;

  /// What is already built of the text, kept while nothing it shows changes (so a frame that adds paragraphs builds
  /// only those).
  final _built = <int, Widget>{};
  Object? _builtFor;

  static const firstLetters = 2400, moreLetters = 1200;

  /// Whether the text is shown cut.
  bool get cut => _short != null && !_whole;
  RichDoc get doc => _doc;

  /// Whether all of the text is set on the screen (see [_set]).
  bool get complete => _set == null;

  @override
  void initState() {
    super.initState();
    _read();
  }

  void _read() {
    _doc = parseRich(cut ? _short! : widget.text, extraNotes: widget.extraNotes, quotes: widget.gharib || widget.ayat, noteQuotes: widget.ayat);
    _lines = linesOf(_doc.text);
    _built.clear();
  }

  int get _parts => _lines.length + _doc.notes.length;

  /// The part after those that hold the next [letters] letters from part [from] on.
  int? _upTo(int from, int letters) {
    var i = from;
    for (var sum = 0; i < _parts && sum < letters; i++) {
      sum += plainOf(i < _lines.length ? _lines[i] : _doc.notes[i - _lines.length].body).length;
    }
    return i >= _parts ? null : i;
  }

  @override
  void didUpdateWidget(RichTextView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.ayat != widget.ayat || oldWidget.gharib != widget.gharib) _read();
  }

  @override
  void dispose() {
    _cool?.cancel();
    super.dispose();
  }

  /// To a footnote from its number in the text, or back: the place comes to the middle and is lit for 3 seconds.
  void _flash({int? ref, int? note}) {
    void go() {
      final at = (ref != null ? _refs[ref] : _notes[note])?.currentContext;
      if (at != null) Scrollable.ensureVisible(at, alignment: .5, duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 300), curve: Curves.easeInOut);
    }

    // (a note not set yet: all of the text is set now, and the way to it taken once it stands)
    if (_set == null) {
      go();
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) go();
      });
    }
    _cool?.cancel();
    setState(() {
      _set = null;
      _hotRef = ref;
      _hotNote = note;
    });
    _cool = Timer(const Duration(seconds: 3), () {
      if (mounted) {
        setState(() {
          _hotRef = null;
          _hotNote = null;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.colors, still = MediaQuery.disableAnimationsOf(context);
    // the number in the text: small, raised, in the accent colour
    InlineSpan ref(NoteRef r) {
      final hot = _hotRef == r.n, label = '(${ar(r.n)})';
      final style = TextStyle(fontFamily: _ui, fontSize: 11.16, height: 1, color: c.accent, fontWeight: FontWeight.w400, letterSpacing: 0);
      final (box, rise) = _label(label, style);
      return held(
        Held(
          size: Size(box.width + 2, box.height),
          rise: rise,
          lift: 7 + heldSink(18, 2),
          reach: 8,
          child: Semantics(
            button: true,
            label: 'الذهاب إلى الهامش ${r.n}',
            excludeSemantics: true,
            child: GestureDetector(
              key: ValueKey('ref-${r.n}'),
              behavior: HitTestBehavior.opaque,
              onTap: () => _flash(note: r.n),
              child: AnimatedContainer(
                key: _refs[r.n] ??= GlobalKey(),
                duration: still ? Duration.zero : const Duration(milliseconds: 300),
                padding: const EdgeInsets.symmetric(horizontal: 1),
                decoration: BoxDecoration(
                  color: hot ? c.tintStrong : c.tintStrong.withValues(alpha: 0),
                  borderRadius: BorderRadius.circular(4),
                  boxShadow: [BoxShadow(color: hot ? c.accent : c.accent.withValues(alpha: 0), spreadRadius: 2)],
                ),
                child: Text(label, textDirection: TextDirection.rtl, softWrap: false, style: style),
              ),
            ),
          ),
        ),
      );
    }

    const k = 5.0; // the notes are written on lines of 26.6
    Widget note(RichNote r) {
      final hot = r.n != null && _hotNote == r.n;
      InlineSpan back() {
        final label = '(${ar(r.n!)})';
        final style = TextStyle(fontFamily: _ui, fontSize: 13.3 * k, height: 1, color: c.accent, fontWeight: FontWeight.w600, letterSpacing: 0);
        final (box, rise) = _label(label, style);
        return held(
          Held(
            size: Size(box.width + 6 * k, box.height),
            rise: rise,
            lift: heldSink(14, 1.9, k) * k,
            reach: 6 * k,
            child: Semantics(
              button: true,
              label: 'العودة إلى موضع الهامش ${r.n} في النص',
              excludeSemantics: true,
              child: GestureDetector(
                key: ValueKey('back-${r.n}'),
                behavior: HitTestBehavior.opaque,
                onTap: () => _flash(ref: r.n),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3 * k),
                  child: Text(label, textDirection: TextDirection.rtl, softWrap: false, style: style),
                ),
              ),
            ),
          ),
        );
      }

      // (a space stands between the number and the note)
      final body = [if (r.n != null) const Plain(' '), ...spaced(r.body, lines: false)];
      return AnimatedContainer(
        key: r.n == null ? null : (_notes[r.n!] ??= GlobalKey()),
        duration: still ? Duration.zero : const Duration(milliseconds: 300),
        padding: const EdgeInsetsDirectional.only(start: 4),
        decoration: BoxDecoration(color: hot ? c.tintStrong : c.tintStrong.withValues(alpha: 0), borderRadius: BorderRadius.circular(4)),
        child: Scaled(
          k: k,
          child: Para(
            spans: [
              if (r.n != null) back(),
              ...spansOf(body, c, size: 14, height: 1.9, k: k),
            ],
            style: textStyle(c, size: 14, height: 1.9, color: hot ? c.ink : c.muted, k: k),
            strut: strutOf(size: 14, height: 1.9, k: k),
            direction: TextDirection.rtl,
            sink: drawnSink(14, 1.9, k) * k,
            k: k,
          ),
        ),
      );
    }

    final direction = directionOf(widget.text), upTo = _set ?? _parts;
    final now = (c, _hotRef, _hotNote, still, direction, widget.gharib);
    if (now != _builtFor) _built.clear();
    _builtFor = now;
    if (upTo < _parts && !_growing) {
      _growing = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _growing = false;
        if (mounted && _set != null) setState(() => _set = _upTo(_set!, moreLetters));
      });
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < _lines.length && i < upTo; i++) _built[i] ??= RichLines.line(_lines[i], c, direction, gharib: widget.gharib, ref: ref),
        if (cut)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Semantics(
                button: true,
                label: 'عرض النص كاملًا',
                excludeSemantics: true,
                child: GestureDetector(
                  key: const ValueKey('more'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() {
                    _whole = true;
                    _read();
                    _set = _upTo(0, firstLetters);
                  }),
                  child: Container(
                    height: 24,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      border: Border.all(color: c.line),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Center(
                      widthFactor: 1,
                      child: Text(
                        'عرض النص كاملًا',
                        style: TextStyle(fontFamily: _ui, fontSize: 12, height: 18 / 12, color: c.accent, fontWeight: FontWeight.w400),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        if (_doc.notes.isNotEmpty && upTo >= _lines.length)
          Container(
            margin: const EdgeInsets.only(top: 10, bottom: 4),
            padding: const EdgeInsets.only(top: 8),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: c.line)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (var i = _lines.length; i < upTo; i++) _built[i] ??= note(_doc.notes[i - _lines.length])]),
          ),
      ],
    );
  }
}
