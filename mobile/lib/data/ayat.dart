// The words of every ayah (data/search.json, as scripts/build.py writes it for the web app: rows of
// [surah, ayah, page, [words]]). The index names a juz, a hizb or a quarter by the opening words of its first ayah.
import 'dart:convert';

import 'package:flutter/services.dart';

import 'meta.dart';

class Ayat {
  Ayat(this._words);
  factory Ayat.parse(String text) => Ayat({for (final r in jsonDecode(text) as List) '${r[0]}:${r[1]}': List<String>.from(r[3])});
  final Map<String, List<String>> _words;

  List<String>? words(String key) => _words[key];

  /// «سورة البقرة ﴿سَيَقُولُ السُّفَهَاءُ مِنَ النَّاسِ مَا…﴾»: the surah and the first [n] words of the ayah.
  static String opener(Meta meta, Ayat? ayat, String key, [int n = 5]) {
    final surah = meta.surahName(int.parse(key.split(':')[0])), w = ayat?.words(key);
    if (w == null) return surah;
    return '$surah ﴿${w.take(n).join(' ')}${w.length > n ? '…' : ''}﴾';
  }
}

/// Read once, when first wanted, and kept.
class AyatSource {
  AyatSource([this._read]);
  final Future<String> Function()? _read;
  Future<Ayat>? _loading;
  Ayat? ready;

  Future<Ayat> load() => _loading ??= (_read ?? () => rootBundle.loadString('assets/data/search.json'))().then((t) => ready = Ayat.parse(t));
}
