// The small word window of a quick tap on a word (the web app's wordPop() and placePop()): the word, and under it
// what the reader chose of its content (the meaning, the i'rab, the sarf); a word coloured for the readings shows the
// readings, one coloured as rare shows its meaning and under it the rare-word line of its ayah; «المزيد» opens the word's
// whole window. It stands under the word, or over it when there is more room there, never over the top bar, the
// floating search or the player, and never past the screen.
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../sheet/word_rows.dart';
import '../ui/colors.dart';

const _ui = 'IBM Plex Sans Arabic';

/// One part of the window: its heading and its text (or, for the readings, the raw entry the readings box reads).
class WordPopPart {
  const WordPopPart(this.label, this.text, {this.readings = false});
  final String label;
  final Object text;
  final bool readings;
}

/// Places [child] by the web app's placePop(): [word] is the word's box, [blocks] what it must not cover, [top] the
/// highest it may go; all in the box's own points.
class WordPopPlace extends SingleChildRenderObjectWidget {
  const WordPopPlace({super.key, required this.word, required this.blocks, required this.top, super.child});
  final Rect word;
  final List<Rect> blocks;
  final double top;

  @override
  RenderObject createRenderObject(BuildContext context) => _PopBox(word, blocks, top);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    final box = renderObject as _PopBox;
    box
      ..word = word
      ..blocks = blocks
      ..top = top;
  }
}

class _PopBox extends RenderShiftedBox {
  _PopBox(this._word, this._blocks, this._top) : super(null);
  Rect _word;
  List<Rect> _blocks;
  double _top;
  set word(Rect v) {
    if (v == _word) return;
    _word = v;
    markNeedsLayout();
  }

  set blocks(List<Rect> v) {
    _blocks = v;
    markNeedsLayout();
  }

  set top(double v) {
    if (v == _top) return;
    _top = v;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    size = constraints.biggest;
    final kid = child;
    if (kid == null) return;
    const gap = 6.0;
    final w = size.width, h = size.height, r = _word;
    final pw = math.min(280.0, w - 24), cap = math.min(h * .34, 280.0);
    kid.layout(BoxConstraints(minWidth: pw, maxWidth: pw, maxHeight: cap), parentUsesSize: true);
    final ph = kid.size.height;
    final left = math.max(10.0, math.min(w - pw - 10, r.center.dx - pw / 2));
    final across = _blocks.where((b) => b.left < left + pw && b.right > left);
    final downTo = across.where((b) => b.top >= r.bottom).fold(h - 10, (m, b) => math.min(m, b.top - gap));
    final upTo = across.where((b) => b.bottom <= r.top).fold(_top, (m, b) => math.max(m, b.bottom + gap));
    final roomBelow = downTo - (r.bottom + gap), roomAbove = r.top - gap - upTo;
    final below = ph <= roomBelow || (ph > roomAbove && roomBelow >= roomAbove);
    final room = math.max(60.0, below ? roomBelow : roomAbove);
    if (ph > room) kid.layout(BoxConstraints(minWidth: pw, maxWidth: pw, maxHeight: room), parentUsesSize: true);
    final ch = kid.size.height;
    (kid.parentData! as BoxParentData).offset = Offset(left, below ? r.bottom + gap : r.top - gap - ch);
  }

  @override
  bool hitTestSelf(Offset position) => false; // a touch off the window goes on to what is under it
}

/// The window itself: 280 wide at most, its content scrolling past 34% of the screen (280 at most).
class WordPopCard extends StatelessWidget {
  const WordPopCard({super.key, required this.colors, required this.word, required this.parts, required this.onClose, required this.onMore});
  final MobinColors colors;
  final String word;

  /// null while it is fetched («…»); empty when the word has nothing.
  final List<WordPopPart>? parts;
  final VoidCallback onClose, onMore;

  @override
  Widget build(BuildContext context) {
    final c = colors;
    final para = TextStyle(fontFamily: _ui, fontSize: 14, height: 1.65, color: c.ink, leadingDistribution: TextLeadingDistribution.even);
    Widget text(String t) => Text(t, style: para);
    final body = <Widget>[];
    final got = parts;
    if (got == null) {
      body.add(text('…'));
    } else if (got.isEmpty) {
      body.add(text('لا يوجد محتوى لهذه الكلمة.'));
    } else {
      for (final (i, p) in got.indexed) {
        body.add(
          Container(
            key: ValueKey('wpop-${p.label}'),
            margin: EdgeInsets.only(top: i == 0 ? 0 : 6),
            padding: EdgeInsets.only(top: i == 0 ? 0 : 6),
            decoration: i == 0
                ? null
                : BoxDecoration(
                    border: Border(top: BorderSide(color: c.line)),
                  ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 1),
                  child: Text(
                    p.label,
                    style: TextStyle(fontFamily: _ui, fontSize: 12, height: 1.65, fontWeight: FontWeight.w600, color: c.muted, leadingDistribution: TextLeadingDistribution.even),
                  ),
                ),
                if (p.readings) QirText(p.text, colors: c, inRow: false) else text('${p.text}'),
              ],
            ),
          ),
        );
      }
    }
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Material(
        type: MaterialType.transparency,
        child: Container(
          key: const ValueKey('wpop'),
          decoration: BoxDecoration(
            color: c.panel,
            border: Border.all(color: c.line),
            borderRadius: BorderRadius.circular(10),
            boxShadow: const [BoxShadow(color: Color.fromRGBO(0, 0, 0, .22), offset: Offset(0, 4), blurRadius: 18)],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(9),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(11, 6, 11, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            word,
                            style: TextStyle(fontFamily: 'Amiri', fontSize: 19, height: 1.4, color: c.accent, leadingDistribution: TextLeadingDistribution.even),
                          ),
                        ),
                        Semantics(
                          button: true,
                          label: 'إغلاق',
                          child: GestureDetector(
                            key: const ValueKey('wpop-close'),
                            behavior: HitTestBehavior.opaque,
                            onTap: onClose,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              child: Text('×', style: TextStyle(fontFamily: 'Amiri', fontSize: 20, height: 1, color: c.muted)),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  ...body,
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: GestureDetector(
                        key: const ValueKey('wpop-more'),
                        behavior: HitTestBehavior.opaque,
                        onTap: onMore,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                          decoration: BoxDecoration(
                            border: Border.all(color: c.line),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'المزيد',
                            style: TextStyle(fontFamily: _ui, fontSize: 12.5, height: 1.65, color: c.accent),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
