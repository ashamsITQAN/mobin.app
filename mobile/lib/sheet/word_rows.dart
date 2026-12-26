// The words of an ayah row by row, each with what a service says of it (the web app's wordsCard(): the meanings, the
// i'rab, the sarf, the readings), and a word's readings as the Surah site gives them (qirNode()).
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/content.dart';
import '../ui/colors.dart';
import '../ui/exact_text.dart';
import '../ui/on_point.dart';
import 'rich_text.dart';

/// A word of the ayah: its name ("2:7:3"), its writing (as printed when the page is at hand), and the service's
/// text for it, if any.
class WordRow {
  const WordRow(this.key, this.word, this.text);
  final String key, word;
  final String? text;
}

const _ui = 'IBM Plex Sans Arabic';

/// A word's readings: under «عند الوصل» and the like, a line for each group of readers, their names first.
///
/// The web app's page gives this box two looks, and both are kept as they are: in a row of words the lines are of 16
/// in the text's own face with the heading in it too; in a word's own window its style sheet's rule for a card's
/// paragraphs comes later than the box's own and wins, so the lines are of 13 and the heading is in the face of the
/// buttons.
class QirText extends StatelessWidget {
  const QirText(this.raw, {super.key, required this.colors, required this.inRow});
  final Object? raw;
  final MobinColors colors;
  final bool inRow;

  /// Whether the first thing in the box is a heading (it stands 10 below what is above it).
  static bool headed(Object? raw) {
    final parts = ContentSource.readings(raw);
    return parts.isNotEmpty && parts.first.label.isNotEmpty;
  }

  @override
  Widget build(BuildContext context) {
    final c = colors, parts = ContentSource.readings(raw), size = inRow ? 16.0 : 13.0, k = inRow ? 5.0 : 10.0;
    Widget line(List<InlineSpan> spans) => Scaled(
      k: k,
      child: Para(
        spans: spans,
        style: textStyle(c, size: size, height: 1.9, color: c.muted, k: k),
        strut: strutOf(size: size, height: 1.9, k: k),
        direction: TextDirection.rtl,
        sink: drawnSink(size, 1.9, k) * k,
        k: k,
      ),
    );
    final rows = <Widget>[];
    if (parts.isEmpty) rows.add(line([apart('لا خلاف بين القراء في هذه الكلمة.')]));
    for (final (i, part) in parts.indexed) {
      if (part.label.isNotEmpty) {
        // (the heading's own 10 above it joins the 6 under the line before the box when it comes first there)
        rows.add(SizedBox(height: i == 0 && !inRow ? 4 : 10));
        rows.add(
          inRow
              ? Scaled(
                  k: 10,
                  child: Para(
                    spans: [apart(part.label)],
                    style: textStyle(c, size: 13, height: 1.9, color: c.muted, k: 10).copyWith(fontWeight: FontWeight.w700),
                    strut: strutOf(size: 13, height: 1.9, k: 10),
                    direction: TextDirection.rtl,
                    sink: drawnSink(13, 1.9, 10) * 10,
                    k: 10,
                  ),
                )
              : OnPoint(
                  child: ExactText(
                    part.label,
                    style: TextStyle(fontFamily: _ui, fontSize: 13, color: c.muted, fontWeight: FontWeight.w600),
                    lineHeight: 19,
                  ),
                ),
        );
        rows.add(const SizedBox(height: 2));
      }
      for (final it in part.items) {
        final cut = it.indexOf('/');
        rows.add(
          line(
            cut > 0
                ? [
                    apart(
                      '${it.substring(0, cut).trim()}: ',
                      style: TextStyle(color: c.qir, fontWeight: FontWeight.w700),
                    ),
                    apart(it.substring(cut + 1).trim()),
                  ]
                : [apart(it)],
          ),
        );
      }
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
  }
}

class WordRows extends StatefulWidget {
  const WordRows({super.key, required this.rows, required this.qiraat, required this.colors, this.picked, this.reveal = 0, required this.onPick});
  final List<WordRow> rows;

  /// The service is the readings: each row holds what the readers differ on.
  final bool qiraat;
  final MobinColors colors;

  /// The word chosen, and a count that changes when its row is to be brought into view (it was chosen on the ayah's
  /// printed copy, not on its row).
  final String? picked;
  final int reveal;
  final ValueChanged<String> onPick;

  @override
  State<WordRows> createState() => _WordRowsState();
}

class _WordRowsState extends State<WordRows> {
  final _keys = <String, GlobalKey>{};

  @override
  void didUpdateWidget(WordRows old) {
    super.didUpdateWidget(old);
    if (widget.reveal != old.reveal && widget.picked != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final at = _keys[widget.picked]?.currentContext;
        if (at == null || !mounted) return;
        Scrollable.ensureVisible(at, alignment: .5, duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 300), curve: Curves.easeInOut);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [for (final r in widget.rows) _Row(key: _keys[r.key] ??= GlobalKey(), row: r, qiraat: widget.qiraat, colors: c, on: r.key == widget.picked, onTap: () => widget.onPick(r.key))],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({super.key, required this.row, required this.qiraat, required this.colors, required this.on, required this.onTap});
  final WordRow row;
  final bool qiraat, on;
  final MobinColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = colors, text = (row.text ?? '').replaceAll(RegExp(r'\s+'), ' ').trim();
    // The word, in the mushaf's face at 21 on a line of 39.9: a browser sets its letters 32 below the top of that
    // line (38 above them and 13 under make 51, and the 11 too many are taken half from each side, rounded down).
    final word = TextSpan(style: DefaultTextStyle.of(context).style, children: [quranWord(row.word, 21, c.accent)]);
    final tp = TextPainter(text: word, textDirection: TextDirection.rtl, textScaler: MediaQuery.textScalerOf(context))..layout();
    final wide = tp.width, down = (tp.computeDistanceToActualBaseline(TextBaseline.alphabetic) + .5).floorToDouble();
    tp.dispose();
    // The word and its text stand on one line of writing: the text's first letters are 19 below its top (25 when a
    // heading with 10 above it comes first).
    final headed = qiraat && QirText.headed(row.text), shift = headed ? 7.0 : 13.0;
    const k = 5.0;
    return Semantics(
      button: true,
      selected: on,
      label: '${row.word}: ${qiraat ? ContentSource.readings(row.text).expand((p) => [p.label, ...p.items]).where((x) => x.isNotEmpty).join('، ') : (text.isEmpty ? 'لا شيء' : text)}',
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey('word-row-${row.key}'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: EdgesOnPoint(
          ground: (canvas, box) => _ground(canvas, box, c.line, on ? c.tint : null),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 8, 6, 9),
            child: Row(
              textDirection: TextDirection.rtl,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: math.max(67.5, wide),
                  height: 39.890625,
                  child: OnPoint(
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        PositionedDirectional(
                          start: 0,
                          top: 32 - down,
                          child: Text.rich(word, textDirection: TextDirection.rtl, softWrap: false, maxLines: 1),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(top: shift),
                    child: qiraat
                        ? QirText(row.text, colors: c, inRow: true)
                        : Scaled(
                            k: k,
                            child: Para(
                              spans: [apart(text.isEmpty ? '—' : text)],
                              style: textStyle(c, size: 16, height: 1.9, k: k),
                              strut: strutOf(size: 16, height: 1.9, k: k),
                              direction: TextDirection.rtl,
                              sink: drawnSink(16, 1.9, k) * k,
                              k: k,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A row's ground: the line under it, which turns up at both ends with the row's round corners as a browser draws a
/// border of one side on a rounded box, and the tint of the row chosen.
void _ground(Canvas canvas, Rect box, Color line, Color? fill) {
  final outer = RRect.fromRectAndRadius(box, const Radius.circular(6));
  if (fill != null) canvas.drawRRect(outer, Paint()..color = fill);
  const turn = Radius.elliptical(6, 5);
  final inner = RRect.fromLTRBAndCorners(box.left, box.top, box.right, box.bottom - 1, topLeft: const Radius.circular(6), topRight: const Radius.circular(6), bottomLeft: turn, bottomRight: turn);
  canvas.drawPath(Path.combine(PathOperation.difference, Path()..addRRect(outer), Path()..addRRect(inner)), Paint()..color = line);
}
