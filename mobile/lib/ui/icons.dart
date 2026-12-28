// The app's line icons, the same drawings as the web app's. Each is drawn to the same optical size by its own viewBox,
// and the line stays as thick whatever the viewBox (the web app's non-scaling stroke).
import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

class MobinIcon {
  const MobinIcon(this.viewBox, this.body);
  final String viewBox, body;

  static const index = MobinIcon('0.69 0.64 22.73 22.73', '<path d="M4 6h11M4 12h11M4 18h11"/><circle cx="19.5" cy="6" r=".6"/><circle cx="19.5" cy="12" r=".6"/><circle cx="19.5" cy="18" r=".6"/>');
  static const fullEnter = MobinIcon('0.71 0.71 22.59 22.59', '<path d="M4 9.5V4h5.5M20 9.5V4h-5.5M4 14.5V20h5.5M20 14.5V20h-5.5"/>');
  static const fullExit = MobinIcon('0.71 0.71 22.59 22.59', '<path d="M9.5 4v5.5H4M14.5 4v5.5H20M9.5 20v-5.5H4M14.5 20v-5.5H20"/>');
  static const search = MobinIcon('0.5 0.5 24 24', '<circle cx="10.5" cy="10.5" r="6.5"/><path d="M15.5 15.5 21 21"/>');
  static const moon = MobinIcon('1.43 0.83 21.74 21.74', '<path d="M20 14.500A8 8 0 0 1 9.500 4a8 8 0 1 0 10.500 10.500z"/>');
  static const sun = MobinIcon(
    '1.43 0.83 21.74 21.74',
    '<circle cx="12" cy="12" r="4"/><path d="M12 2.500v2M12 19.500v2M2.500 12h2M19.500 12h2M5.300 5.300l1.400 1.400M17.300 17.300l1.400 1.400M5.300 18.700l1.400-1.400M17.300 6.700l1.400-1.400"/>',
  );
  static const settings = MobinIcon(
    '-2.4 -2.4 28.8 28.8',
    '<circle cx="12" cy="12" r="3.2"/><path d="M19.4 15a1.7 1.7 0 0 0 .3 1.8l.1.1a2 2 0 1 1-2.900 2.900l-.1-.1a1.7 1.7 0 0 0-1.800-.3 1.700 1.700 0 0 0-1 1.500V21a2 2 0 1 1-4 0v-.1a1.700 1.700 0 0 0-1.100-1.500 1.700 1.700 0 0 0-1.800.3l-.1.1a2 2 0 1 1-2.900-2.900l.1-.1a1.700 1.700 0 0 0 .3-1.800 1.700 1.700 0 0 0-1.500-1H3a2 2 0 1 1 0-4h.1a1.700 1.700 0 0 0 1.500-1.100 1.700 1.700 0 0 0-.3-1.800l-.1-.1a2 2 0 1 1 2.900-2.900l.1.1a1.700 1.700 0 0 0 1.800.3h.1a1.700 1.700 0 0 0 1-1.500V3a2 2 0 1 1 4 0v.1a1.700 1.700 0 0 0 1 1.500 1.700 1.700 0 0 0 1.800-.3l.1-.1a2 2 0 1 1 2.900 2.900l-.1.1a1.700 1.700 0 0 0-.3 1.800v.1a1.700 1.700 0 0 0 1.500 1H21a2 2 0 1 1 0 4h-.1a1.700 1.700 0 0 0-1.500 1z"/>',
  );
  static const mySpace = MobinIcon('0.99 1.19 22.02 22.02', '<circle cx="12" cy="8" r="3.6"/><path d="M4.500 20a7.500 7.500 0 0 1 15 0"/>');
  static const hifz = MobinIcon(
    '-1.55 -2.66 27.11 27.11',
    '<path d="M12 5.500a3 3 0 0 0-5.600-1.500A3.200 3.200 0 0 0 4 8.500a3.500 3.500 0 0 0-.500 5.500A3.400 3.400 0 0 0 7 18.500a3 3 0 0 0 5-1.500z"/><path d="M12 5.500a3 3 0 0 1 5.600-1.500A3.200 3.200 0 0 1 20 8.500a3.500 3.500 0 0 1 .500 5.500 3.400 3.400 0 0 1-3.500 4.500 3 3 0 0 1-5-1.500z"/><path d="M8.500 9.500a2.500 2.500 0 0 0 3.500 2M15.500 9.500a2.500 2.500 0 0 1-3.500 2M7.500 14.500a2.500 2.500 0 0 1 2-1.500M16.500 14.500a2.500 2.500 0 0 0-2-1.500"/>',
  );
  static const recite = MobinIcon('-0.71 -0.71 25.41 25.41', '<rect x="9" y="3" width="6" height="11" rx="3"/><path d="M5.5 11a6.500 6.500 0 0 0 13 0M12 17.500V21M8.500 21h7"/>');
  static const listen = MobinIcon('0 0 24 24', '<path d="M4 14v-2a8 8 0 0 1 16 0v2"/><rect x="3" y="14" width="4" height="6" rx="1.5"/><rect x="17" y="14" width="4" height="6" rx="1.5"/>');

  /// The same as a tool of the bar, drawn a little larger there.
  static const listenTool = MobinIcon(
    '0.6 0.6 22.8 22.8',
    '<path d="M4 14v-2a8 8 0 0 1 16 0v2"/><rect x="3" y="14" width="4" height="6" rx="1.5"/><rect x="17" y="14" width="4" height="6" rx="1.5"/>',
  );
  static const listenSet = MobinIcon('0 0 24 24', '<path d="M4 7h9M17 7h3M4 17h3M11 17h9"/><circle cx="15" cy="7" r="2"/><circle cx="9" cy="17" r="2"/>');
  static const marks = MobinIcon('1 1 22 22', '<path d="M5.5 7.5h9.5v13.5l-4.75-3.6-4.75 3.6z"/><path d="M9 4h9.5v13.5"/>');
  static const bookmark = MobinIcon('0 0 24 24', '<path d="M7 3.5h10v17l-5-3.8-5 3.8z"/>');

  /// [size] is the icon's side on the screen and [stroke] its line's thickness there.
  Widget draw(double size, Color color, {double stroke = 1.6, Color? fill}) {
    final w = double.parse(viewBox.split(' ')[2]);
    String hex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
    return SvgPicture.string(
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="$viewBox" fill="${fill == null ? 'none' : hex(fill)}" stroke="${hex(color)}" '
      'stroke-width="${(stroke * w / size).toStringAsFixed(4)}" stroke-linecap="round" stroke-linejoin="round">$body</svg>',
      width: size,
      height: size,
    );
  }
}
