// What is new in «مبين» (the web app's #news, newsShow and paintNewsAll): a short window, once, for a returning reader
// when the app has gained something since the last visit, one thing to a page; and the settings' «جديد التطبيق», every
// item under its date, newest first.
import 'package:material_ui/material_ui.dart';

import '../data/news.dart';
import '../data/news_entry.dart';
import '../data/update.dart';
import 'colors.dart';
import 'exact_text.dart';
import 'on_point.dart';
import 'update_window.dart' show updateTitle, updateWords;
import 'window.dart';

/// One thing new: its title and its words, and the date it came (none in the settings, under the date's own head).
typedef NewsItem = ({String title, String text, String date});

/// How many things there are in all.
final newsCount = news.fold(0, (s, x) => s + x.items.length);

/// The list opens on the last seven things, and «المزيد» brings twenty more at a time (Ahmad, 30 Dec 2026).
const newsFirst = 7, newsMore = 20;

/// The number of the newest entry: what a reader has seen is kept as the number of the last one seen ('news').
int get newsTop => news.first.n;

/// The features that came after entry [seen], one after another (with [all]: everything, what was mended too).
List<NewsItem> newsSince(int seen, {bool all = false, List<NewsEntry> from = news}) => [
  for (final x in from)
    if (all || x.n > seen)
      for (final (i, (t, d)) in x.items.indexed)
        if (all || !x.quiet.contains(i)) (title: t, text: d, date: x.date),
];

/// The newest [most] items grouped by their date, in order (entries of one day stand together).
List<(String, List<(String, String)>)> newsDays({List<NewsEntry> from = news, int? most}) {
  final days = <(String, List<(String, String)>)>[];
  var room = most ?? newsCount;
  for (final x in from) {
    if (room <= 0) break;
    final items = x.items.take(room).toList();
    room -= items.length;
    final g = days.where((d) => d.$1 == x.date).firstOrNull;
    if (g == null) {
      days.add((x.date, items));
    } else {
      g.$2.addAll(items);
    }
  }
  return days;
}

/// The card of one thing new (.news-one): the paper in a line rounded 14, its date (when given), title and words.
class NewsCard extends StatelessWidget {
  const NewsCard({super.key, required this.colors, required this.title, required this.text, this.date, this.more});
  final MobinColors colors;
  final String title, text;
  final String? date;

  /// What a tap on the card opens, said at its foot.
  final String? more;

  @override
  Widget build(BuildContext context) {
    final c = colors, ui = TextStyle(fontFamily: windowFace, color: c.ink, fontWeight: FontWeight.w400);
    return EdgesOnPoint(
      ground: (canvas, box) {
        final edge = RRect.fromRectAndRadius(box, const Radius.circular(14));
        canvas.drawRRect(edge, Paint()..color = c.paper);
        canvas.drawDRRect(edge, edge.deflate(1), Paint()..color = c.line);
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(17, 15, 17, 15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (date != null) ...[ExactText(date!, style: ui.copyWith(fontSize: 12.5, color: c.muted), lineHeight: 19, onPoint: true), const SizedBox(height: 4)],
            ExactText(
              title,
              style: ui.copyWith(fontSize: 18, fontWeight: FontWeight.w700, color: c.accent),
              lineHeight: 27,
              onPoint: true,
            ),
            const SizedBox(height: 4),
            ExactText(text, style: ui.copyWith(fontSize: 15.5), lineHeight: 28.675, onPoint: true),
            if (more != null) ...[
              const SizedBox(height: 4),
              ExactText(
                more!,
                style: ui.copyWith(fontSize: 14, fontWeight: FontWeight.w600, color: c.accent),
                lineHeight: 21,
                onPoint: true,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// «جديد في «مبين»»: one item to a page, «السابق» and «التالي», «تم» on the last.
class NewsWindow extends StatelessWidget {
  const NewsWindow({super.key, required this.colors, required this.items, required this.at, required this.onAt, required this.onClose});
  final MobinColors colors;
  final List<NewsItem> items;
  final int at;
  final ValueChanged<int> onAt;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final c = colors, it = items[at], many = items.length > 1, last = at >= items.length - 1;
    final ui = TextStyle(fontFamily: windowFace, color: c.ink, fontWeight: FontWeight.w400);
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      label: 'جديد التطبيق',
      explicitChildNodes: true,
      child: Container(
        key: const ValueKey('news'),
        decoration: windowFrame(c),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            WindowTop(
              title: 'جديد في «مبين»',
              sub: many ? 'ما أُضيف إلى التطبيق مؤخرًا' : 'أُضيف إلى التطبيق',
              colors: c,
              buttons: [CornerButton(key: const ValueKey('news-close'), sign: '×', label: 'إغلاق', colors: c, onTap: onClose)],
            ),
            Flexible(
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 190),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
                  child: PointOrigin(
                    pixelRatio: MediaQuery.devicePixelRatioOf(context),
                    viewport: double.infinity,
                    child: NewsCard(key: ValueKey('news-$at'), colors: c, title: it.title, text: it.text, date: it.date),
                  ),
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
                  // («السابق» keeps its room on the first page, unseen, so what is beside it stays where it is)
                  Visibility.maintain(
                    visible: at > 0,
                    child: PlainButton('السابق', key: const ValueKey('news-prev'), colors: c, side: 14, onTap: at > 0 ? () => onAt(at - 1) : null),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: ExactText(
                      many ? '${ar(at + 1)} من ${ar(items.length)}' : '',
                      key: const ValueKey('news-n'),
                      style: ui.copyWith(fontSize: 12, color: c.muted),
                      lineHeight: 18,
                      hug: true,
                    ),
                  ),
                  PlainButton(last ? 'تم' : 'التالي', key: const ValueKey('news-ok'), colors: c, side: 14, main: true, onTap: last ? onClose : () => onAt(at + 1)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// «حول التطبيق»: which app this is and its number, so a reader can say which one is on the phone (Ahmad, 25 Dec 2026:
/// «أريد أن يكون هناك في جديد التطبيق حول التطبيق ويوضع فيه رقم الإصدار»).
String aboutLine(String? version) => version == null || version.isEmpty ? 'نسخة الجوال' : 'نسخة الجوال · رقم الإصدار: $version';

/// «١.٠.٠ (١٠٣)» from the phone's own report of the app, and «نسخة تجريبية» after it in a trial build.
String versionWords(String name, String build, String package) => '${ar(name)}${build.isEmpty ? '' : ' (${ar(build)})'}${package.endsWith('.preview') ? ' · نسخة تجريبية' : ''}';

/// The settings' «جديد التطبيق»: about the app and its number, a word on what follows, then every day with what it added.
List<Widget> newsSection(MobinColors c, {String? version, VoidCallback? onAbout, AppUpdate? update, VoidCallback? onUpdate, int most = newsFirst, VoidCallback? onMore}) {
  final ui = TextStyle(fontFamily: windowFace, color: c.ink, fontWeight: FontWeight.w400);
  return [
    if (update != null)
      Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Semantics(
          button: true,
          child: GestureDetector(
            key: const ValueKey('news-update'),
            behavior: HitTestBehavior.opaque,
            onTap: onUpdate,
            child: NewsCard(colors: c, title: updateTitle(update), text: updateWords, more: 'حدّث الآن ←'),
          ),
        ),
      ),
    Padding(
      key: const ValueKey('news-about'),
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ExactText(
            'حول التطبيق',
            style: ui.copyWith(fontSize: 13, fontWeight: FontWeight.w600, color: c.muted),
            lineHeight: 19,
            onPoint: true,
          ),
          const SizedBox(height: 6),
          Semantics(
            button: onAbout != null,
            child: GestureDetector(
              key: const ValueKey('about-more'),
              behavior: HitTestBehavior.opaque,
              onTap: onAbout,
              child: NewsCard(colors: c, title: 'مبين – القرآن الكريم', text: aboutLine(version), more: onAbout == null ? null : 'تعرّف على مبين، والمصادر، وكيف بُني التطبيق ←'),
            ),
          ),
        ],
      ),
    ),
    Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: ExactText('ما أُضيف إلى التطبيق، الأحدث أولًا.', style: ui.copyWith(fontSize: 12, color: c.muted), lineHeight: 18),
    ),
    // (the days 16 apart, and 16 under the last: its margin passes through the list to the foot of what scrolls)
    Column(
      key: const ValueKey('news-all'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, (day, items)) in newsDays(most: most).indexed)
          Padding(
            key: ValueKey('nw-day-$i'),
            padding: const EdgeInsets.only(bottom: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ExactText(
                  day,
                  style: ui.copyWith(fontSize: 13, fontWeight: FontWeight.w600, color: c.muted),
                  lineHeight: 19,
                  onPoint: true,
                ),
                const SizedBox(height: 6),
                for (final (k, (t, d)) in items.indexed) ...[if (k > 0) const SizedBox(height: 8), NewsCard(colors: c, title: t, text: d)],
              ],
            ),
          ),
        if (newsCount > most) PlainButton('المزيد (بقي ${ar(newsCount - most)})', key: const ValueKey('news-more'), colors: c, side: 14, onTap: onMore),
      ],
    ),
  ];
}
