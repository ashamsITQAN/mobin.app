// «مرشد»: the guide to stopping and starting again (the web app's loadWaqf and markWaqf). data/waqf.json holds every stop
// inside an ayah of al-Husary in the Mu'allim mushaf and the word he went back to; the guide takes where he stopped and
// nothing else, and his going back starts the next sentence. Each sentence is shaded in one of two tones in turn; a
// sentence read again keeps its tone, so the words read twice come out darker in it.

/// The stops of each ayah ("2:3"): the word stopped on, and the word gone back to (0: none).
class Waqf {
  Waqf(this.guide, this.length);

  /// [length]: how many words an ayah has ("2:3").
  factory Waqf.parse(Object? j, int Function(String ayah) length) {
    final m = j as Map<String, dynamic>, reciters = (m['reciters'] as List?) ?? const [];
    // the reciter(s) the guide follows
    final two = [
      for (final (i, r) in reciters.indexed)
        if (r is Map && r['id'] == 'muallim') i,
    ];
    final guide = <String, List<(int, int)>>{};
    int inAyah(String a, Object? k) => k is String && k.startsWith('$a:') ? int.tryParse(k.substring(a.length + 1)) ?? 0 : 0;
    for (final e in ((m['s'] as Map<String, dynamic>?) ?? const {}).entries) {
      final i = e.key.lastIndexOf(':'), a = e.key.substring(0, i), w = int.parse(e.key.substring(i + 1));
      final v = e.value as List, bits = (v[0] as num).toInt(), back = v.length > 1 && v[1] is Map ? v[1] as Map<String, dynamic> : const <String, dynamic>{};
      final t = [
        for (var ri = 0; ri < reciters.length; ri++)
          if (bits & (1 << ri) != 0 && two.contains(ri)) ri,
      ];
      if (t.isEmpty) continue;
      final bk = [for (final ri in t) inAyah(a, back['$ri'])].where((b) => b > 0 && b <= w).toList();
      final again = bk.isEmpty ? 0 : bk.reduce((x, y) => x > y ? x : y);
      final list = guide.putIfAbsent(a, () => []), had = list.indexWhere((x) => x.$1 == w);
      if (had >= 0) {
        if (list[had].$2 == 0) list[had] = (w, again);
      } else {
        list.add((w, again));
      }
    }
    for (final l in guide.values) {
      l.sort((x, y) => x.$1.compareTo(y.$1));
    }
    return Waqf(guide, {for (final a in guide.keys) a: length(a)});
  }

  final Map<String, List<(int, int)>> guide;
  final Map<String, int> length;

  /// The sentences of an ayah: from a word to a word, and its tone (0 or 1); none when it has no stop.
  List<(int, int, int)> sentences(String ayah, {int? words}) {
    final stops = guide[ayah];
    if (stops == null) return const [];
    final n = (length[ayah] ?? 0) > 0 ? length[ayah]! : (words ?? 0);
    final out = <(int, int, int)>[];
    var from = 1, tone = 0;
    for (final (w, back) in stops) {
      final again = back > 0 && back <= w;
      out.add((from, w, tone));
      if (!again) tone ^= 1;
      from = again ? back : w + 1;
    }
    if (from <= n) out.add((from, n, tone));
    return out;
  }
}
