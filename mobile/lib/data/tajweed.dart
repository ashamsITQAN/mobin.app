// The colours of tajweed on the printed page (the web app's TJ_TOPICS, TJ_DEF, TJ_COL, tjMeta, tjSelected, tjApply).
// The page's letters each have their own ink, and every outline carries, itself or through its letter, `data-at`: the
// place in its word's text of the character it draws. The site's content/tajweed/{page}.json names the hukums on each
// such character, and data/tajweed-rules.json names the hukums, their categories and their topics. Nothing is moved or
// redrawn: a letter only takes the colour of its category. The reader chooses the hukums coloured in the settings; a
// character under several takes the colour of the topic that comes first in [tjTopics]. The colours are the app's own,
// and each is named beside its sample in the «ألوان التجويد» tab, so that a colour is never the only sign.
import 'dart:convert';
import 'dart:ui' show Color;

/// The topics, in the order that decides which hukum colours a character that is under several.
const tjTopics = ['madd', 'qalqalah', 'noon-tanween', 'meem-sakinah', 'mushaddadatan', 'letter-relations', 'tafkheem-tarqeeq'];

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
};

/// The colour of a category in the look shown.
Color? tjColor(String category, {required bool dark}) {
  final c = tjColors[category];
  return c == null ? null : (dark ? c.$2 : c.$1);
}

/// A category of hukums («الإخفاء الحقيقي»): what has one colour. [rank]: its topic's place in [tjTopics].
class TjCat {
  const TjCat(this.id, this.name, this.topic, this.rank);
  final String id, name, topic;
  final int rank;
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
  /// hukum...], ...]), of the hukums [chosen] the one whose topic comes first.
  Map<int, String> letters(List<dynamic> chars, Set<String> chosen) {
    final out = <int, String>{};
    for (final c in chars) {
      if (c is! List || c.isEmpty) continue;
      TjCat? best;
      for (final x in c.skip(1)) {
        final h = x is int && x >= 0 && x < all.length ? all[x] : null, cat = h?.of;
        if (cat != null && chosen.contains(h!.id) && (best == null || cat.rank < best.rank)) best = cat;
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
