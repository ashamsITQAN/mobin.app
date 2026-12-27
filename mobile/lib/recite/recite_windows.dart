// The recitation's two windows: «مواضع للمراجعة» (the web app's #fb: what the model heard beside what the ayah has, a
// line for each place the engine gave) and «كيف أستعمل التسميع؟» (#tsguide).
import 'package:material_ui/material_ui.dart';

import '../ui/colors.dart';
import '../ui/exact_text.dart';
import '../ui/on_point.dart';
import '../ui/window.dart';
import 'tasmee.dart';

/// «مواضع للمراجعة». The list says what was heard and what the ayah has, and no more: it is a pointer to a place to
/// look at again, never a verdict.
class ReviewWindow extends StatelessWidget {
  const ReviewWindow({super.key, required this.flags, required this.colors, required this.onGo, required this.onClose});

  /// The places, by word ("2:7:5").
  final Map<String, List<Flag>> flags;
  final MobinColors colors;

  /// «اذهب إلى الموضع».
  final ValueChanged<String> onGo;
  final VoidCallback onClose;

  static const note = 'التقييم الآلي قد يخطئ، ولا يغني عن معلّم متقن. يُفحص كل مقطع بعد الوقف على آخر الآية، ولا يُفحص المد ولا الشدة ولا الغنة في هذه النسخة.';

  @override
  Widget build(BuildContext context) {
    final c = colors, small = TextStyle(fontFamily: windowFace, fontSize: 12.5, color: c.muted, fontWeight: FontWeight.w400);
    final items = [
      for (final e in flags.entries)
        for (final f in e.value) (e.key, f),
    ];
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      label: 'مواضع للمراجعة',
      explicitChildNodes: true,
      child: Container(
        decoration: windowFrame(c),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            WindowTop(
              title: 'مواضع للمراجعة',
              sub: 'ما سمعه النموذج مقابل ما في الآية',
              colors: c,
              buttons: [CornerButton(key: const ValueKey('fb-close'), sign: '×', label: 'إغلاق', colors: c, onTap: onClose)],
            ),
            Flexible(
              child: SingleChildScrollView(
                key: const ValueKey('fb-body'),
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
                child: PointOrigin(
                  pixelRatio: MediaQuery.devicePixelRatioOf(context),
                  viewport: double.infinity,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (i, (key, f)) in items.indexed)
                        Padding(
                          padding: EdgeInsets.only(top: i == 0 ? 0 : 6),
                          child: GroundOnPoint(
                            key: ValueKey('fb-$key-$i'),
                            color: c.paper,
                            line: c.line,
                            radius: 10,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // the word as written, and its ayah by name
                                SizedBox(
                                  height: 30,
                                  child: Row(
                                    // (the web sets the two on one line of writing: the name stands 5 under the top)
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        f.text,
                                        style: TextStyle(fontFamily: 'Amiri', fontSize: 17, height: 30 / 17, fontWeight: FontWeight.w700, color: c.ink),
                                        strutStyle: const StrutStyle(fontFamily: 'Amiri', fontSize: 17, height: 30 / 17, forceStrutHeight: true),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Padding(
                                          padding: const EdgeInsets.only(top: 5),
                                          child: ExactText(f.where, style: small, lineHeight: 19, align: TextAlign.end, onPoint: true, oneLine: true),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 2),
                                ExactText(flagWhy(f), style: small, lineHeight: 19, onPoint: true),
                                const SizedBox(height: 6),
                                Align(
                                  alignment: AlignmentDirectional.centerStart,
                                  child: Semantics(
                                    button: true,
                                    label: 'اذهب إلى الموضع',
                                    excludeSemantics: true,
                                    child: GestureDetector(
                                      key: ValueKey('fb-go-$key-$i'),
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () => onGo(key),
                                      child: GroundOnPoint(
                                        color: c.paper,
                                        line: c.line,
                                        radius: 8,
                                        height: 27,
                                        padding: const EdgeInsets.symmetric(horizontal: 10),
                                        child: Center(
                                          widthFactor: 1,
                                          child: ExactText('اذهب إلى الموضع', style: small.copyWith(color: c.ink), lineHeight: 19, hug: true, onPoint: true, oneLine: true),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      const SizedBox(height: 20),
                      ExactText(note, style: small.copyWith(fontSize: 12), lineHeight: 18, onPoint: true),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// «كيف أستعمل التسميع؟»: the web app's seven steps, in a phone's words where the web's speak of a browser.
class ReciteGuide extends StatelessWidget {
  const ReciteGuide({super.key, required this.colors, required this.onClose});
  final MobinColors colors;
  final VoidCallback onClose;

  /// Each step as runs of writing: (bold, words).
  static const steps = [
    [(true, 'انتظر تنزيل النموذج في أول مرة.'), (false, ' حجمه نحو ٥٦ ميغابايت ويُنزَّل مرة واحدة فقط. يظهر شريط ونسبة التنزيل، وزر «ابدأ التلاوة» يبقى معطّلًا حتى يكتمل. لا تغلق التطبيق أثناءه.')],
    [(true, 'اضغط الزر الأحمر «ابدأ التلاوة»'), (false, ' ووافق على استعمال الميكروفون حين يسألك الجهاز.')],
    [(true, 'اقرأ بصوت واضح من أي موضع في المصحف.'), (false, ' يتعرّف التطبيق على الموضع ويفتح صفحته ويُظهر الكلمات كلما قرأتها.')],
    [(true, 'قف وقفة قصيرة على رأس كل آية.'), (false, ' بعدها قد تظهر «مواضع للمراجعة» إن وُجدت.')],
    [(true, '«أخفِ الآيات»'), (false, ' لاختبار الحفظ، و'), (true, '«أظهر الآيات»'), (false, ' للقراءة مع المتابعة.')],
    [(true, 'اضغط «إيقاف»'), (false, ' عند الانتهاء، وتجد جلساتك في «نشاطي».')],
    [
      (true, 'التصدّق بتلاوتك (اختياري):'),
      (
        false,
        ' بعد أن تنهي قراءة قد تسألك مكتبة Quran Lab، ثلاث مرات على الأكثر، هل تهب تسجيل تلاوتك لتحسين نماذج التسميع المفتوحة، وهي وقفٌ لا يُباع. القرار لك، ولك أن تقول «ليس الآن»، وتغيّره متى شئت من الإعدادات ← التسميع والتلاوة.',
      ),
    ],
  ];
  static const quiet = 'يعمل أفضل في مكان هادئ. التقييم الآلي قد يخطئ، ولا يغني عن معلّم متقن.';
  static const privacy = 'التعرّف على التلاوة يجري على جهازك، ولا يخرج صوتك منه إلا إن وافقت على التصدّق بتلاوتك. التفاصيل في صفحة الخصوصية: mobin.app/privacy.html';

  @override
  Widget build(BuildContext context) {
    final c = colors, ui = TextStyle(fontFamily: windowFace, color: c.ink, fontWeight: FontWeight.w400, fontSize: 15);
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      label: 'كيف أستعمل التسميع',
      explicitChildNodes: true,
      child: Container(
        decoration: windowFrame(c),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            WindowTop(
              title: 'كيف أستعمل التسميع؟',
              sub: 'اقرأ والتطبيق يتابعك ويُظهر ما قرأت',
              colors: c,
              buttons: [CornerButton(key: const ValueKey('tsg-close'), sign: '×', label: 'إغلاق', colors: c, onTap: onClose)],
            ),
            Expanded(
              child: SingleChildScrollView(
                key: const ValueKey('tsg-body'),
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
                child: PointOrigin(
                  pixelRatio: MediaQuery.devicePixelRatioOf(context),
                  viewport: double.infinity,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (i, step) in steps.indexed)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // (the number stands outside the writing, a space between them, as a browser sets a list's)
                              SizedBox(
                                width: 22,
                                child: Directionality(
                                  textDirection: TextDirection.ltr,
                                  child: ExactText(' .${i + 1}', style: ui, lineHeight: 28.5, onPoint: true, oneLine: true),
                                ),
                              ),
                              Expanded(child: ExactText.pieces(step, style: ui, lineHeight: 28.5)),
                            ],
                          ),
                        ),
                      const SizedBox(height: 4),
                      ExactText(quiet, style: ui.copyWith(fontSize: 12, color: c.muted), lineHeight: 18, onPoint: true),
                      const SizedBox(height: 8),
                      ExactText(privacy, style: ui.copyWith(fontSize: 12, color: c.muted), lineHeight: 18, onPoint: true),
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
                child: PlainButton('فهمت', key: const ValueKey('tsg-ok'), colors: c, main: true, side: 14, onTap: onClose),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
