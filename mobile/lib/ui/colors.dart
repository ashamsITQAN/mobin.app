import 'package:flutter/widgets.dart';

/// The app's colours, the same values as the web app's CSS variables.
class MobinColors {
  const MobinColors({
    required this.dark,
    required this.bg,
    required this.paper,
    required this.ink,
    required this.muted,
    required this.line,
    required this.accent,
    required this.mark,
    required this.panel,
    required this.banner,
  });
  final bool dark;
  final Color bg, paper, ink, muted, line, accent, mark, panel, banner;

  /// The surah and juz at the head of a page: color-mix(in srgb, ink 60%, muted).
  Color get headInk => Color.lerp(muted, ink, 0.6)!;

  static const light = MobinColors(
    dark: false,
    bg: Color(0xFFE4EBE8),
    paper: Color(0xFFFBFCF8),
    ink: Color(0xFF1B2321),
    muted: Color(0xFF5D6B67),
    line: Color(0xFFCFD9D5),
    accent: Color(0xFF0D6858),
    mark: Color(0xFFA17A22),
    panel: Color(0xFFFFFFFF),
    banner: Color.fromRGBO(161, 122, 34, .10),
  );
  static const night = MobinColors(
    dark: true,
    bg: Color(0xFF0E1413),
    paper: Color(0xFF171F1D),
    ink: Color(0xFFE7ECE8),
    muted: Color(0xFF9AA9A4),
    line: Color(0xFF2B3835),
    accent: Color(0xFF62CDB6),
    mark: Color(0xFFD3B067),
    panel: Color(0xFF1C2624),
    banner: Color.fromRGBO(211, 176, 103, .12),
  );
}

/// Western digits written as the Arabic-Indic ones the app shows everywhere.
String ar(Object v) => v.toString().replaceAllMapped(RegExp(r'\d'), (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)]);
