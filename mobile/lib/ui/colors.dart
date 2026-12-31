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
    required this.tint,
    required this.tintStrong,
    required this.gharib,
    required this.aq,
    required this.qir,
    required this.mut,
    required this.tintSoft,
    required this.topicA,
    required this.topicB,
    required this.topicBar,
    this.leaf,
  });
  final bool dark;

  /// The leaf's paper where a theme of ornaments gives the page its own colour ([dress]).
  final Color? leaf;
  final Color bg, paper, ink, muted, line, accent, mark, panel, banner, tint, tintStrong;

  /// The words of the ghareeb, on the page and where an entry quotes them.
  final Color gharib;

  /// The Quran quoted inside content text (the web app's --aq): a light red, as Ahmad asked (19 Dec 2026).
  final Color aq;

  /// The readings: the names of the readers in a word's readings (and later the words they differ on, on the page).
  final Color qir;

  /// A phrase that recurs elsewhere in the mushaf: its words where the similar ayat are listed (and later on the
  /// page).
  final Color mut;

  /// The faintest shade of the accent: the row of the ayah being read, in a list.
  final Color tintSoft;

  /// The thematic division: neighbouring subjects alternate between these two (orange and blue, which stay apart
  /// for the common kinds of colour blindness), and the bar before a subject's first word.
  final Color topicA, topicB, topicBar;

  /// «شكل الكتاب», one page held upright: the table the leaf lies on, the leaf's own paper, and past its outer edge the
  /// edges of the leaves under it with the paper between them (the web app's --bk-table, --bk-paper, --bk-edge, --bk-leaf).
  Color get table => dark ? const Color(0xFF3A2F25) : const Color(0xFFA8927B);
  Color get leafPaper => leaf ?? (dark ? const Color(0xFF171F1D) : const Color(0xFFFFFDF6));
  Color get leafEdge => dark ? const Color(0xFF56635E) : const Color(0xFFC4B398);
  Color get leafUnder => leaf ?? (dark ? const Color(0xFF222C2A) : const Color(0xFFF3ECDC));

  /// The colours of a page in «شكل الكتاب»: the book's paper for the app's, and the colour of its leaves' edges for the
  /// app's lines (the web app's `body.spine #stage{--paper:var(--bk-paper);--line:var(--bk-edge)}`), so one upright page
  /// and two side by side are the same book (Ahmad, 26 Dec 2026: «شوف الفرق في الألوان بين الوضع الرأسي والأفقي»).
  MobinColors get book => _books[this] ??= _as(paper: leafPaper, line: leafEdge);
  static final _books = Expando<MobinColors>();

  /// The colours of a page in a theme of ornaments: its thin lines' colour and its own paper; the header of a surah has no
  /// ground of its own, for the theme's is drawn whole.
  MobinColors dress({required Color line, required Color page}) => _as(mark: line, banner: line.withValues(alpha: 0), paper: page, leaf: page);

  MobinColors _as({Color? paper, Color? line, Color? mark, Color? banner, Color? leaf}) => MobinColors(
    dark: dark,
    bg: bg,
    paper: paper ?? this.paper,
    ink: ink,
    muted: muted,
    line: line ?? this.line,
    accent: accent,
    mark: mark ?? this.mark,
    panel: panel,
    banner: banner ?? this.banner,
    tint: tint,
    tintStrong: tintStrong,
    gharib: gharib,
    aq: aq,
    qir: qir,
    mut: mut,
    tintSoft: tintSoft,
    topicA: topicA,
    topicB: topicB,
    topicBar: topicBar,
    leaf: leaf ?? this.leaf,
  );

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
    tint: Color.fromRGBO(13, 104, 88, .13),
    tintStrong: Color.fromRGBO(13, 104, 88, .26),
    gharib: Color(0xFFB0362B),
    aq: Color(0xFFD33A3A),
    qir: Color(0xFF7A35B5),
    mut: Color(0xFF0B5CAD),
    tintSoft: Color.fromRGBO(13, 104, 88, .06),
    topicA: Color(0xFFE69F00),
    topicB: Color(0xFF0072B2),
    topicBar: Color(0xFF1B2321),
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
    tint: Color.fromRGBO(98, 205, 182, .16),
    tintStrong: Color.fromRGBO(98, 205, 182, .32),
    gharib: Color(0xFFFF9D8A),
    aq: Color(0xFFFF8585),
    qir: Color(0xFFCFA3FF),
    mut: Color(0xFF6CB8FF),
    tintSoft: Color.fromRGBO(98, 205, 182, .07),
    topicA: Color(0xFFF0B840),
    topicB: Color(0xFF56B4E9),
    topicBar: Color(0xFFE7ECE8),
  );
}

// A shadow's softness: the web app's CSS gives a blur of N, which a browser draws with a spread (sigma) of N / 2; here
// the same shadow is asked for with blurRadius (N / 2 - .5) / .57735. So 40 is written 33.77, 24 is 19.92, 18 is
// 14.72, 12 is 9.53 and 5 is 3.46 (the panel's shadow, so written, is the web app's to the dot).

/// Western digits written as the Arabic-Indic ones the app shows everywhere.
String ar(Object v) => v.toString().replaceAllMapped(RegExp(r'\d'), (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)]);

/// A count of ayat as Arabic says it: ٧ آيات، ١٠٩ آيات, but ١١ آية (Ahmad, 30 Dec 2026).
String ayatN(int n) => '${ar(n)} ${n % 100 >= 3 && n % 100 <= 10 ? 'آيات' : 'آية'}';

/// Digits as a reader may type them (Arabic-Indic or Persian) made Western, and anything that is not a digit dropped.
String westernDigits(String v) =>
    v.replaceAllMapped(RegExp('[٠-٩]'), (m) => '${m[0]!.codeUnitAt(0) - 0x660}').replaceAllMapped(RegExp('[۰-۹]'), (m) => '${m[0]!.codeUnitAt(0) - 0x6f0}').replaceAll(RegExp('[^0-9]'), '');
