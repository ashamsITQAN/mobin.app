// The ayah's own ornament as a frame of any width (Ahmad, 30 Dec 2026): the upper part of the mark that carries an ayah's
// number, laid at both ends as in a mirror, joined by two straight lines. It is one outline, cut once from the mushaf's
// glyph and 100 high (the web app's ORN): what stands right of its middle moves with the width, so the ornament keeps its
// shape and its line's weight at every size, on the page and in what is shared. Always drawn as an outline, never a picture.
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../mushaf/page_data.dart';
import '../mushaf/page_source.dart';
import 'colors.dart';

const _wide = 170.297;
const _outline =
    'M64.15,99.99Q56.19,99.84,47.21,97.91Q36.6,95.63,29.32,90.8Q23.06,86.65,18.2,80.08Q13.33,73.52,12.72,65.76Q11.29,65.49,9.8,64.4Q8.3,63.31,7.55,61.48Q7.14,60.66,6.91,59.4Q6.67,58.14,7.08,56.58'
    'Q3.61,56.78,1.8,54.61Q0,52.43,0,49.98Q0,47.46,1.8,45.29Q3.61,43.11,7.08,43.38Q6.67,41.75,6.91,40.49Q7.14,39.23,7.55,38.55Q8.3,36.65,9.8,35.56Q11.29,34.47,12.72,34.13Q13.33,26.37,18.2,19.81Q2'
    '3.06,13.24,29.32,9.16Q36.6,4.26,47.21,1.98Q56.19,0.06,64.15,0L64.15,0L106.15,0L106.15,0Q114.1,0.06,123.08,1.98Q133.7,4.26,140.97,9.16Q147.23,13.24,152.1,19.81Q156.96,26.37,157.57,34.13Q159,3'
    '4.47,160.5,35.56Q162,36.65,162.75,38.55Q163.15,39.23,163.39,40.49Q163.63,41.75,163.22,43.38Q166.69,43.11,168.49,45.29Q170.3,47.46,170.3,49.98Q170.3,52.43,168.49,54.61Q166.69,56.78,163.22,56.'
    '58Q163.63,58.14,163.39,59.4Q163.15,60.66,162.75,61.48Q162,63.31,160.5,64.4Q159,65.49,157.57,65.76Q156.96,73.52,152.1,80.08Q147.23,86.65,140.97,90.8Q133.7,95.63,123.08,97.91Q114.1,99.84,106.1'
    '5,99.99L106.15,100L64.15,100ZM163.63,45.56Q161.79,45.56,160.09,46.44Q158.39,47.33,158.26,47.33Q162.41,43.11,160.77,39.43Q159.82,37.26,157.57,36.51Q157.37,39.91,156.08,43.21Q154.79,46.51,151.'
    '79,48.35Q149.41,49.91,146.21,49.91Q142.68,49.84,139.75,47.63Q136.83,45.42,136.83,41.27Q136.83,38.69,138.32,36.75Q139.82,34.81,142.68,34.74Q145.87,34.6,147.78,37.39Q149.21,32.56,145.67,26.64Q'
    '145.4,28.96,144.04,30.79Q141.66,34.06,137.17,33.45Q136.69,28.55,134.82,23.58Q132.95,18.62,129.95,14.47Q126.42,9.77,120.77,6.85Q115.12,3.92,108.52,3.31Q106.82,3.17,105.15,3.19L105.15,2.45L65.'
    '15,2.45L65.15,3.19Q63.48,3.17,61.77,3.31Q55.17,3.92,49.53,6.85Q43.88,9.77,40.34,14.47Q37.35,18.62,35.48,23.58Q33.61,28.55,33.13,33.45Q28.64,34.06,26.26,30.79Q24.9,28.96,24.63,26.64Q21.09,32.'
    '56,22.52,37.39Q24.42,34.6,27.62,34.74Q30.48,34.81,31.98,36.75Q33.47,38.69,33.47,41.27Q33.47,45.42,30.55,47.63Q27.62,49.84,24.08,49.91Q20.89,49.91,18.5,48.35Q15.51,46.51,14.22,43.21Q12.93,39.'
    '91,12.72,36.51Q10.48,37.26,9.52,39.43Q7.89,43.11,12.04,47.33Q11.91,47.33,10.2,46.44Q8.5,45.56,6.67,45.56Q4.49,45.56,3.33,46.95Q2.18,48.35,2.18,49.98Q2.18,51.54,3.33,52.94Q4.49,54.33,6.67,54.'
    '33Q8.5,54.33,10.2,53.48Q11.91,52.63,12.04,52.63Q7.89,56.85,9.52,60.52Q10.54,62.7,12.72,63.38Q12.93,59.98,14.22,56.71Q15.51,53.45,18.5,51.61Q20.89,50.05,24.08,50.05Q27.62,50.05,30.55,52.29Q33'
    '.47,54.54,33.47,58.69Q33.47,61.2,31.98,63.14Q30.48,65.08,27.62,65.22Q24.49,65.29,22.52,62.57Q21.09,67.33,24.63,73.38Q24.9,70.93,26.26,69.16Q28.64,65.9,33.13,66.51Q33.61,71.34,35.48,76.34Q37.'
    '35,81.34,40.34,85.49Q43.88,90.19,49.53,93.11Q55.17,96.04,61.77,96.58Q63.48,96.74,65.15,96.73L65.15,97.55L105.15,97.55L105.15,96.73Q106.82,96.74,108.52,96.58Q115.12,96.04,120.77,93.11Q126.42,'
    '90.19,129.95,85.49Q132.95,81.34,134.82,76.34Q136.69,71.34,137.17,66.51Q141.66,65.9,144.04,69.16Q145.4,70.93,145.67,73.38Q149.21,67.33,147.78,62.57Q145.81,65.29,142.68,65.22Q139.82,65.08,138.'
    '32,63.14Q136.83,61.2,136.83,58.69Q136.83,54.54,139.75,52.29Q142.68,50.05,146.21,50.05Q149.41,50.05,151.79,51.61Q154.79,53.45,156.08,56.71Q157.37,59.98,157.57,63.38Q159.75,62.7,160.77,60.52Q1'
    '62.41,56.85,158.26,52.63Q158.39,52.63,160.09,53.48Q161.79,54.33,163.63,54.33Q165.81,54.33,166.96,52.94Q168.12,51.54,168.12,49.98Q168.12,48.35,166.96,46.95Q165.81,45.56,163.63,45.56ZM14.9,64.'
    '74Q15.04,71,18.16,76.31Q21.29,81.61,25.92,85.63Q31.43,90.25,38.91,93.15Q46.4,96.04,53.13,97.06Q49.12,95.56,45,92.77Q40.89,89.98,38.37,86.38Q35.72,82.64,33.81,78.08Q31.91,73.52,31.29,68.76Q28'
    '.51,69.16,27.48,71.41Q26.53,73.59,27.25,76.41Q27.96,79.23,29.46,81Q27.35,80.05,25.82,78.42Q24.29,76.78,23.54,75.63Q21.02,71.82,20.31,67.74Q19.59,63.65,20.95,60.52Q22.18,58.08,24.29,58.08Q24.'
    '08,58.62,24.05,59.88Q24.02,61.14,25.1,62.16Q27.08,63.86,29.05,62.4Q31.02,60.93,31.02,58.62Q31.02,54.95,27.89,53.18Q26.26,52.22,24.02,52.26Q21.77,52.29,19.59,53.86Q14.76,57.33,14.9,64.74ZM155'
    '.4,64.74Q155.53,57.33,150.7,53.86Q148.53,52.29,146.28,52.26Q144.04,52.22,142.4,53.18Q139.27,54.95,139.27,58.62Q139.27,60.93,141.25,62.4Q143.22,63.86,145.19,62.16Q146.28,61.14,146.25,59.88Q14'
    '6.21,58.62,146.01,58.08Q148.12,58.08,149.34,60.52Q150.7,63.65,149.99,67.74Q149.27,71.82,146.76,75.63Q146.01,76.78,144.48,78.42Q142.95,80.05,140.84,81Q142.34,79.23,143.05,76.41Q143.76,73.59,1'
    '42.81,71.41Q141.79,69.16,139,68.76Q138.39,73.52,136.48,78.08Q134.58,82.64,131.93,86.38Q129.41,89.98,125.29,92.77Q121.18,95.56,117.16,97.06Q123.9,96.04,131.38,93.15Q138.87,90.25,144.38,85.63Q'
    '149,81.61,152.13,76.31Q155.26,71,155.4,64.74ZM155.4,35.15Q155.26,28.89,152.13,23.58Q149,18.28,144.38,14.33Q138.87,9.7,131.38,6.78Q123.9,3.85,117.16,2.83Q121.18,4.33,125.29,7.12Q129.41,9.91,1'
    '31.93,13.58Q134.58,17.26,136.48,21.81Q138.39,26.37,139,31.27Q141.79,30.73,142.81,28.48Q143.76,26.37,143.05,23.52Q142.34,20.66,140.84,18.96Q142.95,19.91,144.48,21.51Q146.01,23.11,146.76,24.26'
    'Q149.27,28.07,149.99,32.19Q150.7,36.31,149.34,39.43Q148.12,41.82,146.01,41.88Q146.42,41.2,146.28,39.91Q146.15,38.62,145.19,37.8Q143.22,36.1,141.25,37.53Q139.27,38.96,139.27,41.34Q139.27,45.0'
    '1,142.4,46.71Q144.04,47.73,146.28,47.67Q148.53,47.6,150.7,46.1Q155.53,42.56,155.4,35.15ZM14.9,35.15Q14.76,42.56,19.59,46.1Q21.77,47.6,24.02,47.67Q26.26,47.73,27.89,46.71Q31.02,45.01,31.02,41'
    '.34Q31.02,38.96,29.05,37.53Q27.08,36.1,25.1,37.8Q24.15,38.62,24.02,39.91Q23.88,41.2,24.29,41.88Q22.18,41.82,20.95,39.43Q19.59,36.31,20.31,32.19Q21.02,28.07,23.54,24.26Q24.29,23.11,25.82,21.5'
    '1Q27.35,19.91,29.46,18.96Q27.96,20.66,27.25,23.52Q26.53,26.37,27.48,28.48Q28.51,30.73,31.29,31.27Q31.91,26.37,33.81,21.81Q35.72,17.26,38.37,13.58Q40.89,9.91,45,7.12Q49.12,4.33,53.13,2.83Q46.'
    '4,3.85,38.91,6.78Q31.43,9.7,25.92,14.33Q21.29,18.28,18.16,23.58Q15.04,28.89,14.9,35.15Z';

/// The outline's steps, read once: a letter and its points.
final _steps = [
  for (final m in RegExp(r'([MLQZ])([^MLQZ]*)').allMatches(_outline)) (m[1]!, [for (final n in RegExp(r'-?[\d.]+').allMatches(m[2]!)) double.parse(n[0]!)]),
];

/// The points of a frame [r], step by step; [silhouette]: its outer edge alone, for what is laid under it.
Iterable<(String, List<double>)> _placed(ui.Rect r, bool silhouette) sync* {
  final k = r.height / 100, by = r.width / k - _wide;
  for (final (op, v) in _steps) {
    yield (
      op,
      [
        for (var i = 0; i < v.length; i++)
          if (i.isEven) r.left + (v[i] + (v[i] > _wide / 2 ? by : 0)) * k else r.top + v[i] * k,
      ],
    );
    if (silhouette && op == 'Z') return;
  }
}

/// The ornament's lines round [r], or its [silhouette].
ui.Path ornament(ui.Rect r, {bool silhouette = false}) {
  final p = ui.Path();
  for (final (op, v) in _placed(r, silhouette)) {
    switch (op) {
      case 'M':
        p.moveTo(v[0], v[1]);
      case 'L':
        p.lineTo(v[0], v[1]);
      case 'Q':
        p.quadraticBezierTo(v[0], v[1], v[2], v[3]);
      default:
        p.close();
    }
  }
  return p;
}

/// The same as the "d" of an SVG path (for the printed document).
String ornamentSvg(ui.Rect r, {bool silhouette = false}) => [
  for (final (op, v) in _placed(r, silhouette)) '$op${[for (final x in v) x.toStringAsFixed(2)].join(' ')}',
].join();

/// A frame of the ornament filling its place, [fill] under its lines.
class OrnamentPainter extends CustomPainter {
  OrnamentPainter(this.line, [this.fill]);
  final Color line;
  final Color? fill;
  (Size, ui.Path, ui.Path)? _made;

  @override
  void paint(Canvas canvas, Size size) {
    if (_made?.$1 != size) _made = (size, ornament(Offset.zero & size), ornament(Offset.zero & size, silhouette: true));
    if (fill != null) canvas.drawPath(_made!.$3, Paint()..color = fill!);
    canvas.drawPath(_made!.$2, Paint()..color = line);
  }

  @override
  bool shouldRepaint(OrnamentPainter old) => old.line != line || old.fill != fill;
}

/// The page's number in the ornament.
class NumberFrame extends StatelessWidget {
  const NumberFrame({super.key, required this.number, required this.size, required this.letters, required this.ink, required this.line, this.fill});
  final int number;
  final Size size;
  final double letters;
  final Color ink, line;
  final Color? fill;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: OrnamentPainter(line, fill),
    child: SizedBox.fromSize(
      size: size,
      child: Center(
        child: Text(
          ar(number),
          style: TextStyle(fontFamily: 'Amiri', fontSize: letters, height: 1, color: ink),
        ),
      ),
    ),
  );
}

final _notLetters = RegExp('[^\u0621-\u063A\u0641-\u064A\u0671]');

/// The first word of [page] as the mushaf draws it, without the sign of a quarter that may stand before it: its box in the
/// page's units and its outlines. A word of three letters or fewer (قل، إلا، كان) says too little alone: the word after it in
/// the ayah comes with it (Ahmad, 30 Dec 2026).
(ui.Rect, List<ui.Path>)? firstWordOf(MushafPage page) {
  MNode? word, then;
  for (final l in page.lines.toList()..sort((a, b) => (int.tryParse(a['data-line'] ?? '') ?? 0).compareTo(int.tryParse(b['data-line'] ?? '') ?? 0))) {
    word = l.byClass('word').firstOrNull;
    if (word == null) continue;
    final key = (word['data-word-key'] ?? '').split(':');
    if (key.length == 3 && (word['data-rasm-uthmani'] ?? '').replaceAll(_notLetters, '').length <= 3) {
      final next = '${key[0]}:${key[1]}:${(int.tryParse(key[2]) ?? 0) + 1}';
      then = l.byClass('word').where((w) => w['data-word-key'] == next).firstOrNull;
    }
    break;
  }
  if (word == null) return null;
  ui.Rect? box;
  final paths = <ui.Path>[];
  void walk(MNode n) {
    if (n.cls == 'division-mark' || n.cls == 'sajdah-mark') return;
    if (n.path != null) {
      paths.add(n.path!);
      if (n.box != null) box = box?.expandToInclude(n.box!) ?? n.box;
    }
    n.children.forEach(walk);
  }

  walk(word);
  if (then != null) walk(then);
  return box == null ? null : (box!.inflate(.5), paths);
}

/// «مفتاح الصفحة التالية» (Ahmad, 30 Dec 2026): the first word of the page after [number], at most [scale] of the page's
/// units and no larger than [room]; nothing after the last page, nor till the page has been read.
class NextWord extends StatelessWidget {
  const NextWord({super.key, required this.source, required this.number, required this.last, required this.colors, required this.scale, required this.room});
  final PageSource source;
  final int number, last;
  final MobinColors colors;
  final double scale;
  final Size room;

  @override
  Widget build(BuildContext context) => number >= last
      ? const SizedBox.shrink()
      : FutureBuilder<MushafPage>(
          key: ValueKey(number),
          future: source.page(number + 1),
          initialData: source.peek(number + 1),
          builder: (context, snap) {
            final w = snap.data == null ? null : firstWordOf(snap.data!);
            if (w == null) return const SizedBox.shrink();
            final k = [scale, room.width / w.$1.width, room.height / w.$1.height].reduce((a, b) => a < b ? a : b);
            return Semantics(
              label: 'أول كلمة من الصفحة التالية',
              image: true,
              child: CustomPaint(key: const ValueKey('next-word'), size: w.$1.size * k, painter: _WordPainter(w.$1, w.$2, k, Color.lerp(colors.muted, colors.ink, .82)!)),
            );
          },
        );
}

class _WordPainter extends CustomPainter {
  _WordPainter(this.box, this.paths, this.k, this.color);
  final ui.Rect box;
  final List<ui.Path> paths;
  final double k;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..scale(k)
      ..translate(-box.left, -box.top);
    final pen = Paint()..color = color;
    for (final p in paths) {
      canvas.drawPath(p, pen);
    }
  }

  @override
  bool shouldRepaint(_WordPainter old) => old.paths != paths || old.k != k || old.color != color;
}
