import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'bar_order.dart';
import 'colors.dart';
import 'icons.dart';
import 'mobin_mark.dart';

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
    this.onListen,
    this.onSettings,
    this.reciting = false,
    this.onFind,
    this.onAbout,
    this.frame,
    this.order,
    this.foot = false,
  });
  final MobinColors colors;

  /// The reader's own order of the tools (none: the app's).
  /// It stands at the foot of the screen: its line is above it.
  final bool foot;

  final BarOrder? order;
  final VoidCallback onTheme;
  final VoidCallback? onIndex, onMySpace, onMarks, onHifz, onRecite, onListen, onSettings;

  /// In full screen, when a tap brings the bar, the index's place holds the way out.
  final bool full;
  final VoidCallback? onFull;

  /// «تسميع» is on: its tool is pressed (filled in the accent, its sign in the panel's colour).
  final bool reciting;

  /// Past 700 points the bar holds the search box «بحث وتنقّل» (up to there it floats over the page).
  final VoidCallback? onFind;

  /// The logo's own touch: «حول التطبيق», the sources and how the app is built.
  final VoidCallback? onAbout;

  /// The width of the pages shown and 28 more (the web app's --frame): on a screen 521 high or more, the bar's tools
  /// keep within it, as wide as 600 at least (`.bar{padding-inline:max(16px,calc((100% - var(--frame)) / 2))}`).
  final double? frame;

  /// A screen wider than a phone held upright (the web app's bar past 520 points): the app's logo at the start, then
  /// the tools in the web app's order, the search box among them, and the full-screen button.
  static bool wideFor(Size screen) => screen.width > 520;

  /// The search box stands in the bar past 700 points; up to there it is the button floating over the page (the web
  /// app's phoneTools, `(max-width:700px)`). A tablet held upright is in between: the logo and the tools in the bar,
  /// the search floating.
  static bool findInBar(Size screen) => screen.width > 700;

  /// «علاماتي» stands in the bar wherever eight tools fit it. On a narrower phone it floats above the search (the web
  /// app's tightBar, `(max-width:351px)`).
  static bool marksInBar(Size screen) => screen.width > 351;

  /// A tool's drawing (day/night: the one it would turn to).
  static MobinIcon iconOf(String id, {required bool dark}) => switch (id) {
    BarOrder.full => MobinIcon.fullEnter,
    BarOrder.index => MobinIcon.index,
    'me-open' => MobinIcon.mySpace,
    'hifz-open' => MobinIcon.hifz,
    'ts-go' => MobinIcon.recite,
    BarOrder.listen => MobinIcon.listenTool,
    BarOrder.search => MobinIcon.search,
    BarOrder.marks => MobinIcon.marks,
    'theme-go' => dark ? MobinIcon.sun : MobinIcon.moon,
    _ => MobinIcon.settings,
  };

  /// What a tool is called when it is read out.
  static String labelOf(String id, {required bool dark}) => switch (id) {
    'me-open' => 'مساحتي: خططي وأهدافي ونشاطي وعلاماتي وتعليقاتي',
    BarOrder.search => 'البحث والتنقل',
    'theme-go' => dark ? 'الوضع النهاري' : 'الوضع الليلي',
    _ => BarOrder.names[id]!,
  };

  VoidCallback? _press(String id) => switch (id) {
    BarOrder.full => onFull,
    BarOrder.index => onIndex,
    'me-open' => onMySpace,
    'hifz-open' => onHifz,
    'ts-go' => onRecite,
    BarOrder.listen => onListen,
    BarOrder.search => onFind,
    BarOrder.marks => onMarks,
    'theme-go' => onTheme,
    _ => onSettings,
  };

  /// The tools shown in the bar, by the reader's order. In full screen the way out always stands in it: on a phone in the
  /// index's place, or first; on a wide screen in its own, or last.
  List<String> _shown(Size screen) {
    final phone = !findInBar(screen), o = order ?? BarOrder.standard(phone: phone);
    final shown = o.placed(tight: !marksInBar(screen)).$1;
    if (!full) return shown;
    if (!phone) return shown.contains(BarOrder.full) ? shown : [...shown, BarOrder.full];
    final at = shown.indexOf(BarOrder.index);
    return at < 0 ? [BarOrder.full, ...shown] : ([...shown]..[at] = BarOrder.full);
  }

  /// A wide screen of little height (a phone held sideways): one slim bar (the web app's
  /// `(orientation:landscape) and (max-height:520px)`).
  static bool shortFor(Size screen) => screen.width > screen.height && screen.height <= 520;

  /// The bar's height on a screen of this size: its tools (42, or 38 on a narrow phone), 8 above and below (4 on a
  /// phone held sideways), and its line.
  static double heightFor(Size screen) => (screen.width <= 366 ? 38 : 42) + (wideFor(screen) && shortFor(screen) ? 8 : 16) + 1;

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width <= 366;
    Widget tool(String label, MobinIcon icon, VoidCallback? onTap, {bool pressed = false, String? id, double? width}) => Semantics(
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
            width: width ?? (narrow ? 40 : 46),
            height: narrow ? 38 : 42,
            child: Center(child: icon.draw(math.min(narrow ? 26 : 30, (width ?? 46) - 4), pressed ? colors.panel : colors.ink)),
          ),
        ),
      ),
    );
    final screen = MediaQuery.sizeOf(context);
    Widget toolOf(String id, {double? width}) => full && id == BarOrder.full
        ? tool('الخروج من ملء الشاشة', MobinIcon.fullExit, onFull, id: id, width: width)
        : tool(
            labelOf(id, dark: colors.dark),
            iconOf(id, dark: colors.dark),
            _press(id),
            pressed: id == 'ts-go' && reciting,
            id: id,
            width: width,
          );
    if (wideFor(screen)) return _wide(context, screen, toolOf);
    final ids = _shown(screen);
    // (eight tools take more of the bar than seven: the sides and the gaps give a little, then the squares)
    final many = ids.length > 7, side = many ? 8.0 : 16.0, gap = many ? 4.0 : 6.0;
    return Container(
      decoration: BoxDecoration(
        color: colors.panel,
        border: foot ? Border(top: BorderSide(color: colors.line)) : Border(bottom: BorderSide(color: colors.line)),
      ),
      padding: EdgeInsets.symmetric(horizontal: side, vertical: 8),
      // The tools are spread from side to side with equal room between them; that room is seldom a whole number of
      // points, and a browser then sets each tool on the nearest whole point of its place (so every tool is drawn
      // sharp). The same here.
      child: LayoutBuilder(
        builder: (context, box) {
          final usual = narrow ? 40.0 : 46.0;
          final wide = math.min(usual, ((box.maxWidth - gap * (ids.length - 1)) / ids.length).floorToDouble());
          final tools = [for (final id in ids) toolOf(id, width: wide)];
          final step = tools.length < 2 ? 0.0 : (box.maxWidth - wide) / (tools.length - 1), start = tools.length < 2 ? box.maxWidth - wide : 0.0;
          // (counted from the screen's left edge, the bar's side before the first tool's place)
          double place(int i) => (side + start + i * step + .5).floorToDouble();
          // (the first of the list stands at the right; the places are counted from the left)
          return SizedBox(
            height: narrow ? 38 : 42,
            child: Stack(
              clipBehavior: Clip.none,
              children: [for (final (i, t) in tools.indexed) Positioned(left: place(tools.length - 1 - i) - side, top: 0, child: t)],
            ),
          );
        },
      ),
    );
  }

  // The web app's .bar past 520 points: padding 8 16 and gaps of 10; up to 640 gaps of 6, sides of 10;
  // a phone held sideways: padding 4 12, gaps of 6, the logo 32 high for 42, nothing stretched between it and the tools.
  // Past 700 the search box stands among the tools, 128 wide; up to 700 it floats over the page.
  Widget _wide(BuildContext context, Size screen, Widget Function(String id) tool) {
    final short = shortFor(screen), small = screen.width <= 640;
    final inBar = findInBar(screen), ids = _shown(screen);
    // What the logo and the tools need, with gaps of [gap] between them: the bar is never held narrower than that, and
    // where the screen itself has not that room the gaps give a little.
    double need(double gap) => (short ? 32 : 42) * MobinMark.wide + ids.fold(0.0, (w, id) => w + gap + (id == BarOrder.search && inBar ? 128 : 46));
    final gap = short || small || need(10) > screen.width - 32 ? 6.0 : 10.0;
    final ui = TextStyle(fontFamily: 'IBM Plex Sans Arabic', color: colors.ink, fontSize: 14, fontWeight: FontWeight.w400);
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
                    style: ui.copyWith(color: colors.muted),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    // the logo in the name's place (Ahmad, 27 Dec 2026: «الشعار وحده»)
    final title = Semantics(
      button: true,
      label: 'تطبيق مبين: تعرّف عليه، ومصادره، وكيف بُني',
      excludeSemantics: true,
      child: GestureDetector(
        key: const ValueKey('about-open'),
        behavior: HitTestBehavior.opaque,
        onTap: onAbout,
        child: MobinMark(colors: colors, height: short ? 32 : 42),
      ),
    );
    // (up to 700 the tools are a phone's: the index first, full screen by a swipe, the search floating)
    final tools = <Widget>[for (final id in ids) id == BarOrder.search && inBar ? SizedBox(width: 128, child: find) : tool(id)];
    return Container(
      decoration: BoxDecoration(
        color: colors.panel,
        border: foot ? Border(top: BorderSide(color: colors.line)) : Border(bottom: BorderSide(color: colors.line)),
      ),
      padding: EdgeInsets.symmetric(
        horizontal: screen.height >= 521 ? math.max(16, (screen.width - [600.0, need(gap).ceilToDouble(), frame ?? screen.width].reduce(math.max)) / 2) : (short ? 12 : (small ? 10 : 16)),
        vertical: short ? 4 : 8,
      ),
      // (past 700 the tools stand at the far end, the room between them and the logo going to nothing)
      child: Row(
        children: [
          if (screen.width > 700 && !short)
            Expanded(
              child: Align(alignment: AlignmentDirectional.centerStart, child: title),
            )
          else ...[
            title,
            if (!short) const Spacer(),
          ],
          for (final t in tools) ...[SizedBox(width: gap), t],
        ],
      ),
    );
  }
}
