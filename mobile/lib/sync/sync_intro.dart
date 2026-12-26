// «تمّت أول مزامنة»: shown once on a device, after its first sync with Google Drive ends well (the web app's #syncintro,
// Ahmad 8 Dec 2026): what goes into the copy and reaches the reader's other devices, and what stays on each one.
import 'package:material_ui/material_ui.dart';

import '../ui/colors.dart';
import '../ui/exact_text.dart';
import '../ui/on_point.dart';
import '../ui/window.dart';

class SyncIntro extends StatelessWidget {
  const SyncIntro({super.key, required this.colors, required this.onClose, this.recordings = false});
  final MobinColors colors;
  final VoidCallback onClose;

  /// Whether the reader chose to keep their recordings in the copy.
  final bool recordings;

  static const synced = [
    'علاماتك على الآيات والكلمات.',
    'تعليقاتك المكتوبة ووسومها، وتعليقاتك الصوتية.',
    'نشاطك: جلسات القراءة والتسميع والحفظ، والختمات (تلاوة وسماع)، وخططك وأهدافك.',
    'إعدادات الحفظ بالتكرار التي حفظتها بأسمائها.',
  ];
  static const notSynced = ['إعدادات العرض في كل جهاز (المصحف، والخط، والوضع الليلي وغيرها).', 'ما نُزّل للقراءة بلا إنترنت.'];
  static const where =
      'تُحفظ في مجلد خاص بالتطبيق داخل حسابك لا يظهر في ملفاتك، ولا يطّلع التطبيق على بقية ملفاتك. وتتم المزامنة وحدها كلما فتحت التطبيق أو غيّرت شيئًا، ومن الإعدادات ← «بياناتي» تزامن يدويًّا أو تلغي الربط.';

  @override
  Widget build(BuildContext context) {
    final c = colors, ui = TextStyle(fontFamily: windowFace, color: c.ink, fontWeight: FontWeight.w400, fontSize: 15);
    // (the web app's ✓ and ✗ come from a font of the device: drawn here as the same heavy strokes, 8 high in the line)
    Widget head(bool yes, String t) => Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 2),
      child: Row(
        children: [
          SizedBox(width: 13, height: 22, child: CustomPaint(painter: _Sign(yes, c.ink))),
          const SizedBox(width: 4),
          Expanded(
            child: ExactText(t, style: ui.copyWith(fontWeight: FontWeight.w700), lineHeight: 22, onPoint: true),
          ),
        ],
      ),
    );
    // (a list as the web app's: 20 at the start, lines of 1.8, 4 above and 10 under)
    Widget list(List<String> items) => Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final t in items)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // (the browser's disc: 4.6 across, its middle 14.2 from the writing and 13.3 under the line's top)
                SizedBox(width: 20, height: 27, child: CustomPaint(painter: _Disc(c.ink))),
                Expanded(child: ExactText(t, style: ui, lineHeight: 27, onPoint: true)),
              ],
            ),
        ],
      ),
    );
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      label: 'ما الذي يُزامَن',
      explicitChildNodes: true,
      child: Container(
        decoration: windowFrame(c),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            WindowTop(
              title: 'تمّت أول مزامنة',
              sub: 'هذا ما يُحفظ في Google Drive ويصل إلى أجهزتك الأخرى',
              colors: c,
              buttons: [CornerButton(key: const ValueKey('si-close'), sign: '×', label: 'إغلاق', colors: c, onTap: onClose)],
            ),
            Flexible(
              child: SingleChildScrollView(
                // (the body is a column with 10 between its parts, where margins add up and do not fold)
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
                child: PointOrigin(
                  pixelRatio: MediaQuery.devicePixelRatioOf(context),
                  viewport: double.infinity,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      head(true, 'يُزامَن'),
                      const SizedBox(height: 10),
                      list([...synced, recordings ? 'تسجيلات تلاوتك، لأنك فعّلت حفظها.' : 'تسجيلات تلاوتك، إن فعّلت حفظها من الإعدادات ← «بياناتي» (موقوف الآن).']),
                      const SizedBox(height: 10),
                      head(false, 'لا يُزامَن'),
                      const SizedBox(height: 10),
                      list(notSynced),
                      const SizedBox(height: 10),
                      ExactText(where, style: ui.copyWith(fontSize: 12, color: c.muted), lineHeight: 18, onPoint: true),
                    ],
                  ),
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: c.line)),
              ),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: PlainButton('حسنًا', key: const ValueKey('si-ok'), colors: c, main: true, side: 14, onTap: onClose),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Sign extends CustomPainter {
  const _Sign(this.yes, this.ink);
  final bool yes;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.1;
    // (the sign stands at the line's start: the right, 1 in from the edge)
    final r = size.width - 1;
    if (yes) {
      canvas.drawPath(
        Path()
          ..moveTo(r - 10.5, 11)
          ..lineTo(r - 7, 14.5)
          ..lineTo(r, 7.5),
        p,
      );
    } else {
      canvas.drawLine(Offset(r - 8, 7.5), Offset(r, 15), p);
      canvas.drawLine(Offset(r, 7.5), Offset(r - 8, 15), p);
    }
  }

  @override
  bool shouldRepaint(_Sign old) => old.yes != yes || old.ink != ink;
}

class _Disc extends CustomPainter {
  const _Disc(this.ink);
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawCircle(Offset(size.width - 5.8, 13.3), 2.3, Paint()..color = ink);

  @override
  bool shouldRepaint(_Disc old) => old.ink != ink;
}
