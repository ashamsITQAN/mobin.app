import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'colors.dart';
import 'icons.dart';

/// The bar at the top of a phone: one square size for every tool, all on one line.
class TopBar extends StatelessWidget {
  const TopBar({
    super.key,
    required this.colors,
    required this.onTheme,
    this.full = false,
    this.onFull,
    this.onIndex,
    this.onMySpace,
    this.onMarks,
    this.onHifz,
    this.onRecite,
    this.onSettings,
    this.reciting = false,
    this.onFind,
    this.frame,
  });
  final MobinColors colors;
  final VoidCallback onTheme;
  final VoidCallback? onIndex, onMySpace, onMarks, onHifz, onRecite, onSettings;

  /// In full screen, when a tap brings the bar, the index's place holds the way out.
  final bool full;
  final VoidCallback? onFull;

  /// «تسميع» is on: its tool is pressed (filled in the accent, its sign in the panel's colour).
  final bool reciting;

  /// Past 700 points the bar holds the search box «بحث وتنقّل» (up to there it floats over the page).
  final VoidCallback? onFind;

  /// The width of the pages shown and 28 more (the web app's --frame): on a screen 521 high or more, the bar's tools
  /// keep within it, as wide as 600 at least (`.bar{padding-inline:max(16px,calc((100% - var(--frame)) / 2))}`).
  final double? frame;

  /// A screen wider than a phone held upright (the web app's bar past 520 points): the app's name at the start, then
  /// the tools in the web app's order, the search box among them, and the full-screen button.
  static bool wideFor(Size screen) => screen.width > 520;

  /// The search box stands in the bar past 700 points; up to there it is the button floating over the page (the web
  /// app's phoneTools, `(max-width:700px)`). A tablet held upright is in between: the name and the tools in the bar,
  /// the search floating.
  static bool findInBar(Size screen) => screen.width > 700;

  /// «علاماتي» stands in the bar wherever seven tools fit it: seven of 40, six gaps of 6 and the sides of 16 need 348
  /// points. On a narrower phone it floats above the search (the web app's tightBar, `(max-width:347px)`).
  static bool marksInBar(Size screen) => screen.width > 347;

  /// A wide screen of little height (a phone held sideways): one slim bar (the web app's
  /// `(orientation:landscape) and (max-height:520px)`).
  static bool shortFor(Size screen) => screen.width > screen.height && screen.height <= 520;

  /// The bar's height on a screen of this size: its tools (42, or 38 on a narrow phone), 8 above and below (4 on a
  /// phone held sideways), and its line.
  static double heightFor(Size screen) => (screen.width <= 366 ? 38 : 42) + (wideFor(screen) && shortFor(screen) ? 8 : 16) + 1;

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width <= 366;
    Widget tool(String label, MobinIcon icon, VoidCallback? onTap, {bool pressed = false, String? id}) => Semantics(
      key: id == null ? null : ValueKey(id),
      button: true,
      toggled: pressed ? true : null,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: pressed ? colors.accent : colors.paper,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: pressed ? colors.accent : colors.line),
          borderRadius: BorderRadius.circular(8),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: narrow ? 40 : 46,
            height: narrow ? 38 : 42,
            child: Center(child: icon.draw(narrow ? 26 : 30, pressed ? colors.panel : colors.ink)),
          ),
        ),
      ),
    );
    final screen = MediaQuery.sizeOf(context);
    if (wideFor(screen)) return _wide(context, screen, tool);
    return Container(
      decoration: BoxDecoration(
        color: colors.panel,
        border: Border(bottom: BorderSide(color: colors.line)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      // The tools are spread from side to side with equal room between them; that room is seldom a whole number of
      // points, and a browser then sets each tool on the nearest whole point of its place (so every tool is drawn
      // sharp). The same here.
      child: LayoutBuilder(
        builder: (context, box) {
          final tools = [
            full ? tool('الخروج من ملء الشاشة', MobinIcon.fullExit, onFull, id: 'full-open') : tool('الفهرس', MobinIcon.index, onIndex, id: 'bar-idx'),
            tool('مساحتي: خططي وأهدافي ونشاطي وعلاماتي وتعليقاتي', MobinIcon.mySpace, onMySpace, id: 'me-open'),
            tool('الحفظ', MobinIcon.hifz, onHifz, id: 'hifz-open'),
            tool('تسميع', MobinIcon.recite, onRecite, pressed: reciting, id: 'ts-go'),
            if (marksInBar(screen)) tool('علاماتي', MobinIcon.marks, onMarks, id: 'marks-go'),
            tool(colors.dark ? 'الوضع النهاري' : 'الوضع الليلي', colors.dark ? MobinIcon.sun : MobinIcon.moon, onTheme, id: 'theme-go'),
            tool('الإعدادات', MobinIcon.settings, onSettings, id: 'set-open'),
          ];
          final wide = narrow ? 40.0 : 46.0, step = (box.maxWidth - wide) / (tools.length - 1);
          // (counted from the screen's left edge, 16 points before the first tool's place)
          double place(int i) => (16 + i * step + .5).floorToDouble();
          // (the first of the list stands at the right; the places are counted from the left)
          return SizedBox(
            height: narrow ? 38 : 42,
            child: Stack(
              clipBehavior: Clip.none,
              children: [for (final (i, t) in tools.indexed) Positioned(left: place(tools.length - 1 - i) - 16, top: 0, child: t)],
            ),
          );
        },
      ),
    );
  }

  // The web app's .bar past 520 points: padding 8 16 and gaps of 10; up to 640 gaps of 6, sides of 10, the name at 15;
  // a phone held sideways: padding 4 12, gaps of 6, the name at 14, nothing stretched between the name and the tools.
  // Past 700 the search box stands among the tools, 128 wide; up to 700 it floats over the page.
  Widget _wide(BuildContext context, Size screen, Widget Function(String, MobinIcon, VoidCallback?, {bool pressed, String? id}) tool) {
    final short = shortFor(screen), small = screen.width <= 640;
    final gap = short || small ? 6.0 : 10.0;
    final ui = TextStyle(fontFamily: 'IBM Plex Sans Arabic', color: colors.ink, fontSize: short ? 14 : (small ? 15 : 17), fontWeight: FontWeight.w600);
    final find = Semantics(
      button: true,
      label: 'البحث والتنقل',
      excludeSemantics: true,
      child: Material(
        color: colors.paper,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: colors.line),
          borderRadius: BorderRadius.circular(8),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const ValueKey('bar-find'),
          onTap: onFind,
          child: Container(
            height: 42,
            padding: const EdgeInsets.symmetric(horizontal: 9),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                MobinIcon.search.draw(30, colors.ink),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'بحث وتنقّل',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ui.copyWith(fontSize: 14, fontWeight: FontWeight.w400, color: colors.muted),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final title = Text('تطبيق مبين', key: const ValueKey('bar-title'), maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis, style: ui);
    // (up to 700 the tools are a phone's: the index first, full screen by a swipe, the search floating)
    final inBar = findInBar(screen);
    final tools = <Widget>[
      if (full)
        tool('الخروج من ملء الشاشة', MobinIcon.fullExit, onFull, id: 'full-open')
      else if (inBar)
        tool('ملء الشاشة', MobinIcon.fullEnter, onFull, id: 'full-open')
      else
        tool('الفهرس', MobinIcon.index, onIndex, id: 'bar-idx'),
      tool('مساحتي: خططي وأهدافي ونشاطي وعلاماتي وتعليقاتي', MobinIcon.mySpace, onMySpace, id: 'me-open'),
      tool('الحفظ', MobinIcon.hifz, onHifz, id: 'hifz-open'),
      tool('تسميع', MobinIcon.recite, onRecite, pressed: reciting, id: 'ts-go'),
      if (inBar) tool('الفهرس', MobinIcon.index, onIndex, id: 'bar-idx'),
      if (inBar) SizedBox(width: 128, child: find),
      tool('علاماتي', MobinIcon.marks, onMarks, id: 'marks-go'),
      tool(colors.dark ? 'الوضع النهاري' : 'الوضع الليلي', colors.dark ? MobinIcon.sun : MobinIcon.moon, onTheme, id: 'theme-go'),
      tool('الإعدادات', MobinIcon.settings, onSettings, id: 'set-open'),
    ];
    return Container(
      decoration: BoxDecoration(
        color: colors.panel,
        border: Border(bottom: BorderSide(color: colors.line)),
      ),
      padding: EdgeInsets.symmetric(
        horizontal: screen.height >= 521 ? math.max(16, (screen.width - math.max(600, frame ?? screen.width)) / 2) : (short ? 12 : (small ? 10 : 16)),
        vertical: short ? 4 : 8,
      ),
      // (the name gives way only when the tools need its room, as the browser's h1 shrinks and its .grow does not;
      // past 700 the tools stand at the far end, the room between them going to nothing)
      child: Row(
        children: [
          if (screen.width > 700 && !short)
            Expanded(
              child: Align(alignment: AlignmentDirectional.centerStart, child: title),
            )
          else ...[
            if (short) Flexible(child: title) else title,
            if (!short) const Spacer(),
          ],
          for (final t in tools) ...[SizedBox(width: gap), t],
        ],
      ),
    );
  }
}
