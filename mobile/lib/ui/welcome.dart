// The welcome round (the web app's #welcome, WELCOME and wlPaint, Ahmad's choice: docs/mockups/welcome.html): the
// first time the app is opened, a few pages on what it can do, each with «جرّبه» that opens the service itself, and at
// the end the round of the buttons. And «أكمل الجولة ←», the pill that brings the round back after «جرّبه».
import 'package:material_ui/material_ui.dart';

import 'colors.dart';
import 'exact_text.dart';
import 'icons.dart';
import 'on_point.dart';
import 'window.dart';

/// What «جرّبه» opens on a page of the round.
enum WelcomeTry { tafsir, listen, hifz, recite, notes }

class WelcomePage {
  const WelcomePage(this.icon, this.title, this.lines, {this.list = const [], this.after = const [], this.go});
  final MobinIcon icon;
  final String title;

  /// Its words: lines before the list ([timed]: how many reciters are timed, 0 while not known), the list, and after.
  final List<String Function(int timed)> lines;
  final List<String> list;
  final List<String> after;
  final WelcomeTry? go;
}

/// The pages, word for word as the web app's (with a finger: the native app is always touched).
final welcomePages = <WelcomePage>[
  const WelcomePage(_Icons.book, 'أهلًا بك في «مبين»', [_hello]),
  const WelcomePage(
    _Icons.lens,
    'اقرأ وتدبّر',
    [_press],
    list: ['سبعة تفاسير، من المختصر إلى الطبري', 'معاني الكلمات وإعرابها وصرفها', 'التجويد والقراءات والمتشابهات'],
    after: ['واضغط اسم السورة لمقدمتها: أسماؤها وفضائلها ومقاصدها.'],
    go: WelcomeTry.tafsir,
  ),
  const WelcomePage(_Icons.ear, 'استمع', [_listen], go: WelcomeTry.listen),
  const WelcomePage(_Icons.brain, 'احفظ بالتكرار', [_hifz], list: ['اعتيادي، وتراكمي، وبالوصل', 'عميق، وتراكمي بالربط'], go: WelcomeTry.hifz),
  const WelcomePage(_Icons.mic, 'سمّع بصوتك', [_recite], go: WelcomeTry.recite),
  const WelcomePage(_Icons.pen, 'دوّن تدبراتك', [_notes], go: WelcomeTry.notes),
  const WelcomePage(_Icons.me, 'مساحتك', [_space]),
];

String _hello(int _) => 'مصحف المدينة كما طُبع، ومعه ما يعينك على القراءة والفهم والاستماع والحفظ. في دقيقة نريك ما تستطيع أن تفعله.';
String _press(int _) => 'اضغط مطوّلًا على أي آية فتجد:';
String _listen(int n) =>
    '${n > 0 ? '${ar(n)} قارئًا مزمّنة تلاواتهم' : 'قرّاء كثيرون مزمّنة تلاواتهم'} من فنار: استمع إلى آية، أو من آية إلى آخر السورة، أو السورة كلها، والصفحة تتابع القارئ وتلوّن الآية.';
String _hifz(int _) => 'اختر المقطع والقارئ، فيُلقّنك آية آية أو جملة جملة وأنت تردّد، بأحد خمسة أنواع:';
String _recite(int _) => 'اقرأ من حفظك والآيات مخفية، والتطبيق يتابعك ويُظهر الكلمات كلما قرأتها، ويشير بعد كل آية إلى مواضع تستحق المراجعة. والمرجع في التلاوة شيخك.';
String _notes(int _) => 'اكتب على أي آية أو كلمة أو صفحة أو سورة، أو سجّل تعليقًا بصوتك حتى ٣ دقائق، ونظّمها بالوسوم، وشاركها صورةً أو فيديو.';
String _space(int _) => 'علامات الحفظ والقراءة والمراجعة، وخططك وأهدافك، وختمتك، وجلساتك. يعمل التطبيق دون اتصال بعد تنزيل ما تريد، ويحفظ بياناتك في Google Drive إن ربطته.';

/// The web app's WL_ICONS, in their 24 square.
abstract final class _Icons {
  static const book = MobinIcon('0 0 24 24', '<path d="M4 5.5c2.5-1 5-1 8 1 3-2 5.5-2 8-1v13c-2.5-1-5-1-8 1-3-2-5.5-2-8-1z"/><path d="M12 6.5v13"/>');
  static const lens = MobinIcon('0 0 24 24', '<circle cx="11" cy="11" r="6.5"/><path d="m20 20-4.2-4.2M8.5 11h5M11 8.5v5"/>');
  static const ear = MobinIcon('0 0 24 24', '<path d="M4 13v-1a8 8 0 0 1 16 0v1"/><rect x="3" y="13" width="4" height="7" rx="1.5"/><rect x="17" y="13" width="4" height="7" rx="1.5"/>');
  static const brain = MobinIcon(
    '0 0 24 24',
    '<path d="M12 5.5a3 3 0 0 0-5.6-1.5A3.2 3.2 0 0 0 4 8.5a3.5 3.5 0 0 0 .5 6.2A3.3 3.3 0 0 0 8 19.5a3 3 0 0 0 4-1.2m0-12.8a3 3 0 0 1 5.6-1.5A3.2 3.2 0 0 1 20 8.5a3.5 3.5 0 0 1-.5 6.2A3.3 3.3 0 0 1 16 19.5a3 3 0 0 1-4-1.2m0-12.8v12.8"/>',
  );
  static const mic = MobinIcon('0 0 24 24', '<rect x="9" y="3" width="6" height="11" rx="3"/><path d="M5.5 11a6.5 6.5 0 0 0 13 0M12 17.5V21M8.5 21h7"/>');
  static const pen = MobinIcon('0 0 24 24', '<path d="M4 20l4-1 10-10-3-3L5 16z"/><path d="M13.5 7.5l3 3"/>');
  static const me = MobinIcon('0 0 24 24', '<circle cx="12" cy="8" r="3.6"/><path d="M4.5 20a7.5 7.5 0 0 1 15 0"/>');
}

/// The round's window: one page at a time, its dots, and «السابق» (or «تخطَّ»), «جرّبه», «التالي» (or «ابدأ», or
/// «تعرّف على الأزرار» on the last).
class WelcomeWindow extends StatelessWidget {
  const WelcomeWindow({super.key, required this.colors, required this.at, this.timed = 0, required this.onBack, required this.onNext, required this.onTry});
  final MobinColors colors;
  final int at, timed;
  final VoidCallback onBack, onNext, onTry;

  @override
  Widget build(BuildContext context) {
    final c = colors, w = welcomePages[at], n = welcomePages.length;
    final ui = TextStyle(fontFamily: windowFace, color: c.ink, fontWeight: FontWeight.w400);
    final p = ui.copyWith(fontSize: 15.5);
    Widget line(String t) => ExactText(t, style: p, lineHeight: 28.675, onPoint: true);
    final parts = <Widget>[
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: Container(
          width: 58,
          height: 58,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: c.tint, borderRadius: BorderRadius.circular(16)),
          child: w.icon.draw(34, c.accent, stroke: 1.6 * 34 / 24),
        ),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 4),
        child: ExactText(
          w.title,
          key: const ValueKey('wl-title'),
          style: ui.copyWith(fontSize: 20, fontWeight: FontWeight.w700, color: c.accent),
          lineHeight: 30,
          onPoint: true,
        ),
      ),
      for (final f in w.lines) line(f(timed)),
      if (w.list.isNotEmpty)
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final t in w.list)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: 20, height: 27.75, child: CustomPaint(painter: _Disc(c.ink))),
                  Expanded(child: ExactText(t, style: ui.copyWith(fontSize: 15), lineHeight: 27.75, onPoint: true)),
                ],
              ),
          ],
        ),
      for (final t in w.after) line(t),
    ];
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      label: 'جولة الترحيب: ${w.title}',
      explicitChildNodes: true,
      child: Container(
        key: const ValueKey('welcome'),
        decoration: windowFrame(c),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
                child: PointOrigin(
                  pixelRatio: MediaQuery.devicePixelRatioOf(context),
                  viewport: double.infinity,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (i, x) in parts.indexed) ...[if (i > 0) const SizedBox(height: 8), x],
                    ],
                  ),
                ),
              ),
            ),
            // the dots: one for each page, the page shown long and in the accent
            ExcludeSemantics(
              child: Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 2),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < n; i++) ...[
                      if (i > 0) const SizedBox(width: 5),
                      Container(
                        width: i == at ? 18 : 7,
                        height: 7,
                        decoration: BoxDecoration(color: i == at ? c.accent : c.line, borderRadius: BorderRadius.circular(i == at ? 4 : 3.5)),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: c.line)),
              ),
              child: Row(
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: ExactText(
                      '${ar(at + 1)} من ${ar(n)}',
                      key: const ValueKey('wl-n'),
                      style: ui.copyWith(fontSize: 12, color: c.muted),
                      lineHeight: 18,
                      hug: true,
                    ),
                  ),
                  const Spacer(),
                  PlainButton(at > 0 ? 'السابق' : 'تخطَّ', key: const ValueKey('wl-back'), colors: c, side: 14, onTap: onBack),
                  if (w.go != null) ...[const SizedBox(width: 6), PlainButton('جرّبه', key: const ValueKey('wl-try'), colors: c, side: 14, accent: true, onTap: onTry)],
                  const SizedBox(width: 6),
                  PlainButton(
                    at == 0
                        ? 'ابدأ'
                        : at == n - 1
                        ? 'تعرّف على الأزرار'
                        : 'التالي',
                    key: const ValueKey('wl-next'),
                    colors: c,
                    side: 14,
                    main: true,
                    onTap: onNext,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// «أكمل الجولة ←»: after «جرّبه», at the foot of the screen on the left, to come back to the round's next page.
class WelcomeResume extends StatelessWidget {
  const WelcomeResume({super.key, required this.colors, required this.onTap});
  final MobinColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = colors, style = TextStyle(fontFamily: windowFace, fontSize: 15, height: 22 / 15, fontWeight: FontWeight.w600, color: c.panel);
    return Semantics(
      button: true,
      label: 'أكمل الجولة',
      excludeSemantics: true,
      child: GestureDetector(
        key: const ValueKey('wl-resume'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          decoration: BoxDecoration(
            color: c.accent,
            borderRadius: BorderRadius.circular(999),
            boxShadow: const [BoxShadow(color: Color.fromRGBO(0, 0, 0, .25), offset: Offset(0, 6), blurRadius: 18)],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('أكمل الجولة ', style: style),
              Text('←', style: style),
            ],
          ),
        ),
      ),
    );
  }
}

class _Disc extends CustomPainter {
  const _Disc(this.ink);
  final Color ink;

  // (the browser's disc: 4.6 across, its middle 14.2 from the writing, and as low in the line as the letters' middle)
  @override
  void paint(Canvas canvas, Size size) => canvas.drawCircle(Offset(size.width - 5.8, 13.7), 2.3, Paint()..color = ink);

  @override
  bool shouldRepaint(_Disc old) => old.ink != ink;
}
