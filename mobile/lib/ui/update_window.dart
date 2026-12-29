// «تحديث جديد»: a newer Mobin is in the store. A short window, once for each version, and a card that stays at the head
// of the settings' «جديد التطبيق» until the app is updated.
import 'package:material_ui/material_ui.dart';

import '../data/update.dart';
import 'colors.dart';
import 'news_window.dart';
import 'on_point.dart';
import 'window.dart';

String updateTitle(AppUpdate u) => 'الإصدار ${ar(u.version)} متاح';
const updateWords = 'نزّله من المتجر لتصلك آخر الإضافات والإصلاحات. تبقى علاماتك وتعليقاتك وإعداداتك كما هي.';

class UpdateWindow extends StatelessWidget {
  const UpdateWindow({super.key, required this.colors, required this.update, required this.onUpdate, required this.onClose});
  final MobinColors colors;
  final AppUpdate update;
  final VoidCallback onUpdate, onClose;

  @override
  Widget build(BuildContext context) {
    final c = colors;
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      label: 'تحديث جديد',
      explicitChildNodes: true,
      child: Container(
        key: const ValueKey('update'),
        decoration: windowFrame(c),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            WindowTop(
              title: 'تحديث جديد لـ«مبين»',
              sub: 'في متجر التطبيقات',
              colors: c,
              buttons: [CornerButton(key: const ValueKey('update-close'), sign: '×', label: 'إغلاق', colors: c, onTap: onClose)],
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
                child: PointOrigin(
                  pixelRatio: MediaQuery.devicePixelRatioOf(context),
                  viewport: double.infinity,
                  child: NewsCard(colors: c, title: updateTitle(update), text: updateWords),
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: c.line)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  PlainButton('لاحقًا', key: const ValueKey('update-later'), colors: c, side: 14, onTap: onClose),
                  PlainButton('حدّث الآن', key: const ValueKey('update-now'), colors: c, side: 14, main: true, onTap: onUpdate),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
