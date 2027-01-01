// «حول التطبيق» (the web app's #about; Ahmad, 27 Dec 2026): the logo in the top bar opens it, and on an upright phone,
// whose bar has no logo, the card at the head of the settings' «جديد التطبيق». The article «تعرّف على مبين» (Ahmad, 31 Dec
// 2026), the sources, and how the app is built;
// under them what is new, the way to write to us, and the privacy page.
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../mushaf/page_data.dart';
import 'article.dart';
import 'colors.dart';
import 'exact_text.dart';
import 'mobin_mark.dart';
import 'news_window.dart';
import 'on_point.dart';
import 'splash.dart';
import 'window.dart';

/// Where each part of the app comes from, as the site says it (#ab-src).
const aboutSources = <(String, String)>[
  ('نص المصحف وصفحاته', 'مجمع الملك فهد لطباعة المصحف الشريف، والصفحات المرسومة من quran.ws'),
  ('التفاسير والغريب والتلاوات', 'منصة فنار: المختصر، والميسر، والوجيز، والسعدي، وابن كثير، والبغوي، والطبري، وتلاوات القرّاء وتزمينها'),
  ('الإعراب والصرف والقراءات', 'موقع سورة'),
  ('المتشابهات ومواضع الركوع', 'المكتبة القرآنية الشاملة QUL من ترتيل'),
  ('التجويد', 'ألوان الأحكام من quran.ws، و«المفصل في تجويد كلام الله المنزل»، و«أحكام التجويد في كلمات العزيز الحميد»'),
  ('مقدمات السور', 'موسوعة التفسير في موقع الدرر السنية'),
  ('التفصيل الموضوعي', 'مقتبس من رسالة د. منى السويلمي «الموضوعات القرآنية» بتصرف يسير'),
  ('التسميع', 'حزمة TajweedFormer من Quran Lab'),
];

/// How the app is built, as the site says it (#ab-how).
const aboutHow = <String>[
  'صفحات المصحف رسم متجهي مقسّم كلمة كلمة، فيبقى واضحًا عند أي تكبير، وتلمس الكلمة فيفتح محتواها.',
  'التفاسير والتلاوات تُؤخذ من مصادرها كما هي، دون تعديل في التطبيق.',
  'صوتك في التسميع يُعالَج على جهازك.',
  'الموقع يعمل في المتصفح ويُثبَّت على الجهاز، ونسخة الجوال مبنية لأندرويد وآيفون معًا.',
  'لا حساب مطلوب ولا إعلانات.',
];

class AboutWindow extends StatefulWidget {
  const AboutWindow({
    super.key,
    required this.colors,
    this.version,
    required this.page,
    required this.onClose,
    required this.onNews,
    required this.onContact,
    required this.onPrivacy,
    required this.onChannel,
    required this.onShare,
    required this.article,
    required this.openLink,
  });
  final MobinColors colors;
  final String? version;

  /// Page 110 of the app's own mushaf: its seventh line stands under the logo, as on the opening screen.
  final Future<MushafPage> Function() page;
  final VoidCallback onClose, onNews, onContact, onPrivacy, onShare;

  /// Opens one of Mobin's channels (Ahmad, 1 Jan 2027).
  final void Function(Uri) onChannel;

  /// The article, as the site's data/about.json has it, and what opens its links.
  final Future<dynamic> Function() article;
  final void Function(Uri) openLink;

  @override
  State<AboutWindow> createState() => _AboutWindowState();
}

class _AboutWindowState extends State<AboutWindow> {
  String _tab = 'art';
  (List<Path>, Rect)? _line;

  @override
  void initState() {
    super.initState();
    widget.page().then((p) {
      if (mounted) setState(() => _line = splashLine(p));
    }, onError: (Object _) {});
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.colors, screen = MediaQuery.sizeOf(context), short = screen.height <= 520, narrow = screen.width <= 560;
    final ui = TextStyle(fontFamily: windowFace, color: c.ink, fontWeight: FontWeight.w400);
    final logo = Semantics(
      image: true,
      label: 'مبين',
      child: MobinMark(colors: c, height: short ? 36 : (narrow ? 74 : 84)),
    );
    final line = Semantics(
      image: true,
      label: 'قد جاءكم من الله نور وكتاب مبين',
      child: SizedBox(
        width: short ? 230 : 380,
        child: AspectRatio(aspectRatio: 9, child: _line == null ? null : CustomPaint(painter: _LinePainter(_line!.$1, _line!.$2, c.accent))),
      ),
    );
    final version = Text(
      aboutLine(widget.version),
      key: const ValueKey('about-version'),
      textAlign: TextAlign.center,
      style: ui.copyWith(fontSize: 13, color: c.muted),
    );
    Widget tab(String name, String how) => Semantics(
      button: true,
      selected: _tab == how,
      label: name,
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey('about-$how'),
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _tab = how),
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: narrow ? 12 : 18, vertical: 7),
          decoration: BoxDecoration(
            color: _tab == how ? c.accent : c.paper,
            border: Border.all(color: _tab == how ? c.accent : c.line),
            borderRadius: BorderRadius.circular(20),
          ),
          // (the chosen one is underlined too: never by colour alone)
          child: Text(
            name,
            style: ui.copyWith(
              fontSize: 14,
              color: _tab == how ? c.panel : c.ink,
              fontWeight: _tab == how ? FontWeight.w600 : FontWeight.w400,
              decoration: _tab == how ? TextDecoration.underline : null,
              decorationColor: c.panel,
            ),
          ),
        ),
      ),
    );
    Widget name(String t) => ExactText(t, style: ui.copyWith(fontSize: 14.5, fontWeight: FontWeight.w600), lineHeight: 24.65, onPoint: true);
    Widget words(String t) => ExactText(t, style: ui.copyWith(fontSize: 14.5, color: c.muted), lineHeight: 24.65, onPoint: true);
    final body = _tab == 'art'
        ? [Article(read: widget.article, colors: c, openLink: widget.openLink)]
        : _tab == 'how'
        ? [
            for (final t in aboutHow)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsetsDirectional.only(top: 11, end: 10),
                      child: Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(color: c.mark, shape: BoxShape.circle),
                      ),
                    ),
                    Expanded(child: ExactText(t, style: ui.copyWith(fontSize: 15), lineHeight: 27.75, onPoint: true)),
                  ],
                ),
              ),
          ]
        : [
            for (final (i, (a, b)) in aboutSources.indexed)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: i == aboutSources.length - 1
                    ? null
                    : BoxDecoration(
                        border: Border(bottom: BorderSide(color: c.line)),
                      ),
                child: narrow
                    ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [name(a), words(b)])
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(width: 188, child: name(a)),
                          const SizedBox(width: 12),
                          Expanded(child: words(b)),
                        ],
                      ),
              ),
          ];
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      label: 'حول تطبيق مبين',
      explicitChildNodes: true,
      child: Container(
        key: const ValueKey('about'),
        decoration: windowFrame(c),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: c.line)),
              ),
              child: Stack(
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(60, short ? 8 : (narrow ? 16 : 20), 60, short ? 8 : 12),
                    child: short
                        ? Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              logo,
                              const SizedBox(width: 16),
                              Flexible(child: line),
                              const SizedBox(width: 16),
                              Flexible(child: version),
                            ],
                          )
                        : Center(child: Column(children: [logo, const SizedBox(height: 8), line, const SizedBox(height: 8), version])),
                  ),
                  PositionedDirectional(
                    top: 12,
                    end: 12,
                    child: CornerButton(key: const ValueKey('about-close'), sign: '×', label: 'إغلاق', colors: c, onTap: widget.onClose),
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(narrow ? 10 : 16, short ? 8 : 12, narrow ? 10 : 16, 4),
              child: Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 6, children: [tab('تعرّف على مبين', 'art'), tab('المصادر', 'src'), tab('كيف بُني التطبيق', 'how')]),
            ),
            Flexible(
              child: SingleChildScrollView(
                key: ValueKey('about-body-$_tab'),
                padding: EdgeInsets.fromLTRB(narrow ? 18 : 24, 4, narrow ? 18 : 24, 12),
                child: PointOrigin(
                  pixelRatio: MediaQuery.devicePixelRatioOf(context),
                  viewport: double.infinity,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: body),
                ),
              ),
            ),
            Container(
              padding: EdgeInsets.symmetric(horizontal: narrow ? 10 : 16, vertical: short ? 6 : 8),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: c.line)),
              ),
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: [
                  PlainButton('شارك التطبيق', key: const ValueKey('about-share'), colors: c, main: true, onTap: widget.onShare),
                  PlainButton('جديد التطبيق', key: const ValueKey('about-news'), colors: c, onTap: widget.onNews),
                  PlainButton('تواصل معنا', key: const ValueKey('about-contact'), colors: c, onTap: widget.onContact),
                  PlainButton('قناة يوتيوب', key: const ValueKey('about-youtube'), colors: c, onTap: () => widget.onChannel(Uri.parse('https://www.youtube.com/@mobin_app'))),
                  PlainButton('قناة تليجرام', key: const ValueKey('about-telegram'), colors: c, onTap: () => widget.onChannel(Uri.parse('https://t.me/mobindotapp'))),
                  PlainButton('الخصوصية', key: const ValueKey('about-privacy'), colors: c, onTap: widget.onPrivacy),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The line, whole and in one colour, in the middle of its room.
class _LinePainter extends CustomPainter {
  const _LinePainter(this.paths, this.ink, this.color);
  final List<Path> paths;
  final Rect ink;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final view = ink.inflate(.08 * ink.height), k = math.min(size.width / view.width, size.height / view.height);
    canvas.save();
    canvas.translate((size.width - view.width * k) / 2 - view.left * k, (size.height - view.height * k) / 2 - view.top * k);
    canvas.scale(k);
    final p = Paint()..color = color;
    for (final path in paths) {
      canvas.drawPath(path, p);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LinePainter old) => old.color != color || old.paths != paths;
}
