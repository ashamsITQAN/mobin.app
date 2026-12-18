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
    this.onHifz,
    this.onRecite,
    this.onSettings,
    this.reciting = false,
  });
  final MobinColors colors;
  final VoidCallback onTheme;
  final VoidCallback? onIndex, onMySpace, onHifz, onRecite, onSettings;

  /// In full screen, when a tap brings the bar, the index's place holds the way out.
  final bool full;
  final VoidCallback? onFull;

  /// «تسميع» is on: its tool is pressed (filled in the accent, its sign in the panel's colour).
  final bool reciting;

  /// The bar's height on a screen of this width: its tools (42, or 38 on a narrow phone), 8 above and below, and its line.
  static double heightFor(double screenWidth) => (screenWidth <= 366 ? 38 : 42) + 16 + 1;

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width <= 366;
    Widget tool(String label, MobinIcon icon, VoidCallback? onTap, {bool pressed = false}) => Semantics(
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
            full ? tool('الخروج من ملء الشاشة', MobinIcon.fullExit, onFull) : tool('الفهرس', MobinIcon.index, onIndex),
            tool('مساحتي: خططي وأهدافي ونشاطي وعلاماتي وتعليقاتي', MobinIcon.mySpace, onMySpace),
            tool('الحفظ', MobinIcon.hifz, onHifz),
            tool('تسميع', MobinIcon.recite, onRecite, pressed: reciting),
            tool(colors.dark ? 'الوضع النهاري' : 'الوضع الليلي', colors.dark ? MobinIcon.sun : MobinIcon.moon, onTheme),
            tool('الإعدادات', MobinIcon.settings, onSettings),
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
}
