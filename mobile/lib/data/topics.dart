// The thematic division (the site's data/topics.json, the «العنوان لموضوعات القرآن» set): every surah is a list of
// subjects, each from an ayah to an ayah with its title. Nothing of it is changed here.

/// One subject of a surah: its place in the surah's list (neighbours alternate between two colours by it), its
/// ayat and its title; [proposed]: the title awaits the scholars' review.
class Topic {
  const Topic(this.surah, this.index, this.from, this.to, this.title, this.proposed);
  final int surah, index, from, to;
  final String title;
  final bool proposed;

  /// The second of the two colours (the web app's "b").
  bool get odd => index.isOdd;

  /// «الآية ٥» or «الآيات ٦–٧», as the web app writes them.
  String get range => from == to ? 'الآية ${_ar(from)}' : 'الآيات ${_ar(from)}–${_ar(to)}';
}

String _ar(int n) => n.toString().replaceAllMapped(RegExp(r'\d'), (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)]);

class Topics {
  Topics(this.by);
  factory Topics.parse(dynamic j) {
    final by = <int, List<Topic>>{};
    for (final e in (j as Map<String, dynamic>).entries) {
      final s = int.tryParse(e.key);
      if (s == null) continue;
      by[s] = [
        for (final (i, t) in (e.value as List).indexed)
          Topic(s, i, (t[0] as num).toInt(), (t[1] as num).toInt(), '${t[2] ?? ''}', (t as List).length > 3 && t[3] != null && t[3] != 0 && t[3] != false),
      ];
    }
    return Topics(by);
  }

  final Map<int, List<Topic>> by;

  /// The first word of every subject ("2:6:1"): a bar stands before it on the page.
  late final Set<String> starts = {
    for (final l in by.values)
      for (final t in l) '${t.surah}:${t.from}:1',
  };

  /// The subject an ayah belongs to: the first in its surah's list that holds it.
  Topic? of(int surah, int ayah) {
    for (final t in by[surah] ?? const <Topic>[]) {
      if (ayah >= t.from && ayah <= t.to) return t;
    }
    return null;
  }

  /// The same, for "2:7".
  Topic? ofKey(String ayah) {
    final cut = ayah.indexOf(':'), s = cut < 0 ? null : int.tryParse(ayah.substring(0, cut)), a = cut < 0 ? null : int.tryParse(ayah.substring(cut + 1));
    return s == null || a == null ? null : of(s, a);
  }
}
