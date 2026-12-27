// The phrases of an ayah that recur elsewhere in the mushaf (the web app's mutCard()): each phrase in the mushaf's
// face, how often it comes, and every ayah that holds it, with the phrase's words marked there; a touch on an ayah goes
// to it. Measures are the web app's (.mut-ph, .mut-list).
//
// Stop signs («ۖ» after a word, in the ayat as commonly written) are the one thing not taken from the web app as it
// is. The face a browser is sent comes in parts, and no part holds both a space and a stop sign, so there the sign and
// the space before it are drawn in whatever face the device has for them (a different shape on every device), a
// quarter of the size wide; and where the word ends a line the sign goes down alone, is thrown back over the end of
// the line above, and leaves its space at the head of the new line. Here the sign is drawn in the text's own face,
// over room of the same quarter, and never leaves its word (see pauseSign).
import 'package:flutter/widgets.dart';

import '../ui/colors.dart';
import '../ui/exact_text.dart';
import '../ui/on_point.dart';
import 'rich_text.dart';

const _ui = 'IBM Plex Sans Arabic', _quran = 'Amiri Quran';

/// An ayah that holds a phrase: where it is («سورة البقرة · الآية ٧ · الصفحة ٣»), its words as commonly written, and
/// which of them are the phrase's (counted from 0). [here]: the ayah the window is on.
class MutRow {
  const MutRow({required this.ayah, required this.page, required this.where, required this.words, required this.marked, required this.here});
  final String ayah, where;
  final int page;
  final List<String> words;
  final Set<int> marked;
  final bool here;
}

/// A phrase as it stands in the ayah of the window, how many times it (or its like) comes and in how many ayat, and
/// those ayat in the order of the mushaf.
class MutGroup {
  const MutGroup({required this.phrase, required this.times, required this.ayat, required this.rows});
  final String phrase;
  final int times, ayat;
  final List<MutRow> rows;
}

class MutList extends StatelessWidget {
  const MutList({super.key, required this.groups, required this.colors, required this.onJump, this.gaps = const {}});
  final List<MutGroup> groups;
  final MobinColors colors;

  /// Where the line under a marked word is broken, by the word (see [underMark]).
  final Map<String, List<double>> gaps;

  /// A touch on an ayah other than the window's own: its page, and the ayah to shade there.
  final void Function(int page, String ayah) onJump;

  @override
  Widget build(BuildContext context) {
    final c = colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final g in groups) ...[
          // the phrase, in the mushaf's face at 22 on lines of 44
          Para(
            spans: [quranWord('﴿${g.phrase}﴾', 22, c.mut)],
            style: TextStyle(fontFamily: _quran, fontSize: 22, height: 2, leadingDistribution: TextLeadingDistribution.even, color: c.mut, fontWeight: FontWeight.w400),
            strut: const StrutStyle(fontFamily: _quran, fontSize: 22, height: 2, leadingDistribution: TextLeadingDistribution.even),
            direction: TextDirection.rtl,
            spread: false,
          ),
          OnPoint(
            child: ExactText(
              'وردت هذه العبارة أو ما يشبهها ${ar(g.times)} مرة في ${ar(g.ayat)} آية.',
              style: TextStyle(fontFamily: _ui, fontSize: 13, color: c.muted, fontWeight: FontWeight.w400),
              lineHeight: 19,
            ),
          ),
          const SizedBox(height: 6),
          for (final r in g.rows) _Row(row: r, colors: c, gaps: gaps, onTap: r.here ? null : () => onJump(r.page, r.ayah)),
          const SizedBox(height: 14),
        ],
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.row, required this.colors, required this.gaps, required this.onTap});
  final MutRow row;
  final MobinColors colors;
  final Map<String, List<double>> gaps;
  final VoidCallback? onTap;

  static final _pause = RegExp(r'( [\u06D6-\u06DC])+$'), _sign = RegExp(r'[\u06D6-\u06DC]');

  @override
  Widget build(BuildContext context) {
    final c = colors;
    const k = 10.0, size = 17.0, height = 1.9;
    // The phrase's words: bold, in the phrases' colour, over the web app's line (see [underMark]); the line runs on
    // under a stop sign that follows the word.
    final mark = TextStyle(color: c.mut, fontWeight: FontWeight.w700);
    final spans = <InlineSpan>[];
    for (final (i, word) in row.words.indexed) {
      if (i > 0) spans.add(apart(' '));
      final on = row.marked.contains(i), m = _pause.firstMatch(word), bare = m == null ? word : word.substring(0, m.start);
      final signs = [if (m != null) ..._sign.allMatches(word, m.start).map((s) => s[0]!)];
      spans.add(TextSpan(text: bare, style: on ? mark : null));
      if (on) spans.add(underMark(bare, size: size, height: height, color: c.mut, k: k, before: signs.length * size / 4, gaps: gaps[bare] ?? const []));
      for (final s in signs) {
        spans.addAll(pauseSign(s, size: size, height: height, color: on ? c.mut : c.ink, k: k, weight: on ? FontWeight.w700 : FontWeight.w400));
      }
    }
    return Semantics(
      button: onTap != null,
      label: '${row.where}: ${row.words.join(' ')}',
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey('mut-${row.ayah}'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: EdgesOnPoint(
          // a line over every ayah; the window's own ayah on a faint ground
          ground: (canvas, box) {
            if (row.here) canvas.drawRect(Rect.fromLTRB(box.left, box.top + 1, box.right, box.bottom), Paint()..color = c.tintSoft);
            canvas.drawRect(Rect.fromLTWH(box.left, box.top, box.width, 1), Paint()..color = c.line);
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(2, 9, 2, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                OnPoint(
                  child: ExactText(
                    row.where,
                    style: TextStyle(fontFamily: _ui, fontSize: 12, color: c.muted, fontWeight: FontWeight.w400),
                    lineHeight: 18,
                  ),
                ),
                Scaled(
                  k: k,
                  child: Para(
                    spans: spans,
                    style: textStyle(c, size: size, height: height, k: k),
                    strut: strutOf(size: size, height: height, k: k),
                    direction: TextDirection.rtl,
                    sink: drawnSink(size, height, k) * k,
                    k: k,
                    spread: false,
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
