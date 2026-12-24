// The colours of tajweed on the printed page (the web app's TJ_TOPICS, TJ_DEF, TJ_COL, tjMeta, tjSelected, tjApply).
// The page's letters each have their own ink, and every outline carries, itself or through its letter, `data-at`: the
// place in its word's text of the character it draws. The site's content/tajweed/{page}.json names the hukums on each
// such character, and data/tajweed-rules.json names the hukums, their categories and their topics. Nothing is moved or
// redrawn: a letter only takes the colour of its category. The reader chooses the hukums coloured in the settings; a
// character under several takes the colour of the topic that comes first in [tjTopics]. The colours are the app's own,
// and each is named beside its sample in the «ألوان التجويد» tab, so that a colour is never the only sign.
//
// The reader may choose, instead of the app's own colours, the way a printed tajweed mushaf colours (the web app's
// tjScheme, tjSchemes, tjOnDark; Ahmad, 24 Dec 2026). quran.ws publishes each mushaf's legend as data (a scheme); the
// site's data/tajweed-schemes.json holds their names, classes and legends, and content/tajweed-schemes/{page}.json
// what each colours on the page: [first, last, class] by word, the characters first..last in that class. A letter so
// coloured is named by its class's paper colour ("#rrggbb") where a category's name stands otherwise, and [tjColor]
// reads both: by night the paper colour is lightened until it can be read.
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' show Color;

/// The topics, in the order that decides which hukum colours a character that is under several.
const tjTopics = ['madd', 'qalqalah', 'noon-tanween', 'meem-sakinah', 'mushaddadatan', 'letter-relations', 'tafkheem-tarqeeq', 'silent-letters'];

/// The topics whose hukums are coloured until the reader chooses («المقترح»).
const tjSuggested = ['noon-tanween', 'meem-sakinah', 'mushaddadatan', 'madd', 'qalqalah'];

/// A category's colour, by day and by night. A category that is not here is not coloured (nor listed).
const tjColors = <String, (Color, Color)>{
  'madd-lazim': (Color(0xFFC0102E), Color(0xFFFF6B7D)),
  'madd-far-hamz': (Color(0xFFD1366F), Color(0xFFFF8DB5)),
  'madd-arid': (Color(0xFFD26A00), Color(0xFFFFAE4D)),
  'madd-tabee': (Color(0xFF9A6B00), Color(0xFFE6BE4F)),
  'leen-letters': (Color(0xFFB45A1F), Color(0xFFF0A06A)),
  'qalqalah-ranks': (Color(0xFF1D4ED8), Color(0xFF7EA6FF)),
  'ikhfa-haqiqi': (Color(0xFF15803D), Color(0xFF5FD38A)),
  'idgham-bi-ghunnah': (Color(0xFF0F766E), Color(0xFF4FD1C5)),
  'idgham-bila-ghunnah': (Color(0xFF6B7280), Color(0xFFAAB3BF)),
  'idgham-kamil': (Color(0xFF4B5563), Color(0xFFC0C7D1)),
  'idgham-naqis': (Color(0xFF0E7490), Color(0xFF59C9E3)),
  'iqlab': (Color(0xFF7C3AED), Color(0xFFB79CFF)),
  'izhar-halqi': (Color(0xFF0369A1), Color(0xFF6CC0F0)),
  'izhar-mutlaq': (Color(0xFF155E75), Color(0xFF7FD3E8)),
  'idgham-shafawi': (Color(0xFF16A34A), Color(0xFF6BE091)),
  'ikhfa-shafawi': (Color(0xFF4D7C0F), Color(0xFFA3D65C)),
  'izhar-shafawi': (Color(0xFF0891B2), Color(0xFF67D4EE)),
  'mushaddadatan': (Color(0xFF059669), Color(0xFF4EE0B0)),
  'mutamathilain-sagheer': (Color(0xFF475569), Color(0xFFB2BDCC)),
  'mutajanisain-sagheer': (Color(0xFF57534E), Color(0xFFC9C2BB)),
  'tafkheem-ranks': (Color(0xFF9D174D), Color(0xFFF58BB8)),
  'always-tarqeeq-letters': (Color(0xFF64748B), Color(0xFFA9B6C8)),
  'ikhfa-ghunnah-quality': (Color(0xFFA21CAF), Color(0xFFE38CF0)),
  'lam-jalalah': (Color(0xFF86198F), Color(0xFFE59CF0)),
  'raa-rules': (Color(0xFFB91C1C), Color(0xFFFF8A8A)),
  'alef-quality': (Color(0xFF9333EA), Color(0xFFC9A0FF)),
  'mutaqaribain-sagheer': (Color(0xFF3F3F46), Color(0xFFC4C4CC)),
  'hamzat-al-wasl': (Color(0xFF8A8178), Color(0xFFB3AAA0)),
  'laam-al-tarif': (Color(0xFF7C7C86), Color(0xFFADADB8)),
  'letters-written-not-pronounced': (Color(0xFF909090), Color(0xFFA3A3A3)),
};

/// The colour of a category in the look shown; or of a printed mushaf's class, named by its paper colour ("#rrggbb").
Color? tjColor(String category, {required bool dark}) {
  if (category.startsWith('#')) {
    final c = tjHex(category);
    return c == null ? null : (dark ? tjOnDark(c) : c);
  }
  final c = tjColors[category];
  return c == null ? null : (dark ? c.$2 : c.$1);
}

/// "#rrggbb" as a colour.
Color? tjHex(String hex) {
  final v = hex.length == 7 ? int.tryParse(hex.substring(1), radix: 16) : null;
  return v == null ? null : Color(0xFF000000 | v);
}

double _lum(int r, int g, int b) {
  double lin(int x) {
    final v = x / 255;
    return v <= .03928 ? v / 12.92 : math.pow((v + .055) / 1.055, 2.4).toDouble();
  }

  return .2126 * lin(r) + .7152 * lin(g) + .0722 * lin(b);
}

/// A paper colour on the dark page: mixed with white, a tenth at a time, until it is light enough to read (the web
/// app's tjOnDark).
Color tjOnDark(Color c) {
  final r0 = (c.r * 255).round(), g0 = (c.g * 255).round(), b0 = (c.b * 255).round();
  for (var n = 0; n <= 10; n++) {
    final t = n / 10;
    int mix(int v) => (v + (255 - v) * t).round();
    final r = mix(r0), g = mix(g0), b = mix(b0);
    if (_lum(r, g, b) >= .3) return Color.fromARGB(255, r, g, b);
  }
  return const Color(0xFFFFFFFF);
}

/// A line of a printed mushaf's legend: its words, its colour, and the classes it stands for.
class TjLegend {
  const TjLegend(this.label, this.hex, this.classes);
  final String label, hex;
  final List<int> classes;
}

/// The way a printed tajweed mushaf colours: its short name (the choice), its full name, the languages its legend is
/// printed in, the paper colour of each of its classes, and its legend.
class TjScheme {
  const TjScheme({required this.id, required this.short, required this.name, required this.printed, required this.classes, required this.legend});

  factory TjScheme.parse(dynamic j) => TjScheme(
    id: j['id'] as String,
    short: j['short'] as String,
    name: j['name'] as String,
    printed: [for (final x in (j['printed'] as List? ?? const [])) '$x'],
    classes: [for (final c in j['classes'] as List) (c as List)[0] as String],
    legend: [
      for (final l in j['legend'] as List) TjLegend((l as List)[0] as String, l[1] as String, [for (final x in l[2] as List) (x as num).toInt()]),
    ],
  );

  /// The site's data/tajweed-schemes.json.
  static List<TjScheme> list(dynamic j) => [for (final s in (j as Map)['schemes'] as List) TjScheme.parse(s)];

  final String id, short, name;
  final List<String> printed;
  final List<String> classes;
  final List<TjLegend> legend;

  /// What the settings say under the legend (the web app's tjPaintScheme).
  String get note =>
      '${printed.contains('ar')
          ? 'هذا دليل ألوانه كما هو مطبوع فيه.'
          : printed.isNotEmpty
          ? 'دليله المطبوع بغير العربية، وهذه ترجمة أسمائه من quran.ws.'
          : 'لا دليل مطبوع له، وهذه أسماء ألوانه من quran.ws.'} والألوان ألوان الورق المطبوع، وتُفتَّح في الوضع الليلي لتُقرأ. وما لا يلوّنه هذا المصحف من الأحكام يبقى بلون الحبر.';

  /// The lines of this scheme's legend the reader switched off, by their names, to follow the others alone ([kept]:
  /// what is kept under `tjsoff`, {scheme: [names]}; a name the source changes later shows its colour again).
  Set<String> off(String kept) {
    try {
      final j = jsonDecode(kept), mine = j is Map ? j[id] : null;
      return mine is List ? {for (final x in mine) '$x'} : {};
    } catch (_) {
      return {};
    }
  }

  /// [kept] with this scheme's lines switched off made [off] (in the legend's order; no entry when none is off).
  String withOff(String kept, Set<String> off) {
    Map<String, dynamic> all;
    try {
      final j = jsonDecode(kept);
      all = j is Map<String, dynamic> ? {...j} : {};
    } catch (_) {
      all = {};
    }
    final mine = [
      for (final l in legend)
        if (off.contains(l.label)) l.label,
    ];
    mine.isEmpty ? all.remove(id) : all[id] = mine;
    return jsonEncode(all);
  }

  /// The classes that are not coloured now: those of the legend's lines switched [off].
  Set<int> hidden(Set<String> off) => {
    for (final l in legend)
      if (off.contains(l.label)) ...l.classes,
  };

  /// The paper colour that colours each character of a word: [draws] as a page's file gives them ([[first, last,
  /// class], ...]); a class in [hidden] colours nothing (the letter keeps the ink's colour).
  Map<int, String> letters(List<dynamic> draws, {Set<int> hidden = const {}}) {
    final out = <int, String>{};
    for (final d in draws) {
      if (d is! List || d.length < 3) continue;
      final a = (d[0] as num).toInt(), b = (d[1] as num).toInt(), c = (d[2] as num).toInt();
      if (c < 0 || c >= classes.length || hidden.contains(c)) continue;
      for (var i = a; i <= b; i++) {
        out[i] = classes[c];
      }
    }
    return out;
  }

  /// The lines of the legend that colour something on the word [key] ("2:7:3") or, when not [word], on any word of
  /// the ayah [key]. [rows] is this scheme's part of the page's file.
  List<TjLegend> here(Map<String, dynamic> rows, String key, {required bool word}) {
    final used = <int>{};
    rows.forEach((k, draws) {
      if (word ? k != key : !k.startsWith('$key:')) return;
      if (draws is! List) return;
      for (final d in draws) {
        if (d is List && d.length >= 3) used.add((d[2] as num).toInt());
      }
    });
    return [
      for (final l in legend)
        if (l.classes.any(used.contains)) l,
    ];
  }
}

/// A category of hukums («الإخفاء الحقيقي»): what has one colour. [rank]: its topic's place in [tjTopics].
class TjCat {
  const TjCat(this.id, this.name, this.topic, this.rank);
  final String id, name, topic;
  final int rank;

  /// What decides the colour of a character under several hukums: the topic first; and among the madds the natural
  /// madd gives way to any other (a madd lengthened for a hamz or a sukoon stands on a natural one, and the source
  /// names both on the letter: the web app's `w`).
  int get weight => rank * 2 + (id == 'madd-tabee' ? 1 : 0);
}

/// A hukum, and its category when that is one of the coloured.
class TjHukum {
  const TjHukum(this.id, this.name, this.cat, this.of);
  final String id, name, cat;
  final TjCat? of;
}

class TajweedRules {
  TajweedRules(this.cats, this.all, this.topics)
    : byCat = {for (final c in cats) c.id: c},
      hukums = [
        for (final h in all)
          if (h.of != null) h,
      ];

  factory TajweedRules.parse(dynamic j) {
    final cats = [
      for (final c in j['cats'] as List)
        if (tjColors.containsKey(c[0])) TjCat(c[0] as String, c[1] as String, c[2] as String, tjTopics.indexOf(c[2] as String)),
    ];
    final by = {for (final c in cats) c.id: c};
    final names = {for (final t in j['topics'] as List) t[0] as String: t[1] as String};
    return TajweedRules(
      cats,
      [for (final h in j['hukums'] as List) TjHukum(h[0] as String, h[1] as String, h[2] as String, by[h[2]])],
      [
        for (final t in tjTopics)
          if (names[t] case final name?) (id: t, name: name),
      ],
    );
  }

  /// The coloured categories, in the order of the site's list.
  final List<TjCat> cats;
  final Map<String, TjCat> byCat;

  /// Every hukum, by its number in the pages' files; and those of a coloured category.
  final List<TjHukum> all, hukums;

  /// The topics that have a name, in the order of [tjTopics].
  final List<({String id, String name})> topics;

  List<TjHukum> of(TjCat c) => [
    for (final h in hukums)
      if (h.cat == c.id) h,
  ];
  List<TjHukum> ofTopic(String topic) => [
    for (final h in hukums)
      if (h.of!.topic == topic) h,
  ];

  /// The hukums coloured until the reader chooses.
  Set<String> get suggested => {
    for (final h in hukums)
      if (tjSuggested.contains(h.of!.topic)) h.id,
  };

  /// The hukums the reader chose to colour, as the web app keeps them under `tjrules` (`{"<hukum>": 1, ...}`); the
  /// suggested ones when nothing is kept.
  Set<String> chosen(String kept) {
    try {
      final j = jsonDecode(kept);
      if (j is Map) {
        return {
          for (final e in j.entries)
            if (e.value != null && e.value != 0 && e.value != false && e.value != '') e.key as String,
        };
      }
    } catch (_) {
      // (not read: the suggested ones)
    }
    return suggested;
  }

  static String keep(Set<String> chosen) => jsonEncode({for (final id in chosen) id: 1});

  /// The category that colours each character of a word: [chars] as a page's file gives them ([[place, hukum,
  /// hukum...], ...]), of the hukums [chosen] the one whose topic comes first (and, of two madds, not the natural).
  Map<int, String> letters(List<dynamic> chars, Set<String> chosen) {
    final out = <int, String>{};
    for (final c in chars) {
      if (c is! List || c.isEmpty) continue;
      TjCat? best;
      for (final x in c.skip(1)) {
        final h = x is int && x >= 0 && x < all.length ? all[x] : null, cat = h?.of;
        if (cat != null && chosen.contains(h!.id) && (best == null || cat.weight < best.weight)) best = cat;
      }
      if (best != null) out[(c[0] as num).toInt()] = best.id;
    }
    return out;
  }

  /// The coloured categories that have a hukum on the word [key] ("2:7:3") or, when not [word], on any word of the
  /// ayah [key] ("2:7"): in the order of their topics, each with the names of its hukums found there (but the
  /// category's own name) and whether any of them is among the [chosen]. [rows] is the page's file.
  List<TjLine> here(Map<String, dynamic> rows, String key, {required bool word, required Set<String> chosen}) {
    final found = <String, List<TjHukum>>{};
    rows.forEach((k, chars) {
      if (word ? k != key : !k.startsWith('$key:')) return;
      if (chars is! List) return;
      for (final c in chars) {
        if (c is! List) continue;
        for (final x in c.skip(1)) {
          final h = x is int && x >= 0 && x < all.length ? all[x] : null;
          if (h?.of == null) continue;
          final list = found[h!.cat] ??= [];
          if (!list.contains(h)) list.add(h);
        }
      }
    });
    final order = [
      for (final (i, c) in cats.indexed)
        if (found.containsKey(c.id)) (i, c),
    ]..sort((a, b) => a.$2.rank != b.$2.rank ? a.$2.rank - b.$2.rank : a.$1 - b.$1);
    return [
      for (final (_, c) in order)
        TjLine(
          cat: c.id,
          name: c.name,
          on: found[c.id]!.any((h) => chosen.contains(h.id)),
          kinds: [
            for (final h in found[c.id]!)
              if (h.name != c.name) h.name,
          ].join('، '),
        ),
    ];
  }
}

/// A category of hukums found on an ayah or a word: its name, the names of its hukums there, and whether it is
/// coloured on the page now.
class TjLine {
  const TjLine({required this.cat, required this.name, required this.on, required this.kinds});
  final String cat, name, kinds;
  final bool on;
}
