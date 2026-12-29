// The mushaf's index (data/meta.json, as scripts/build.py writes it for the web app): pages, surahs, juz, hizb, quarters.
import 'dart:convert';

class PageMeta {
  PageMeta(Map<String, dynamic> j) : page = j['page'], surahs = List<int>.from(j['surahs']), first = j['first'], last = j['last'], juz = j['juz'], hizb = j['hizb'], rub = j['rub'];
  final int page, juz, hizb, rub;
  final List<int> surahs;
  final String first, last;
}

class SurahMeta {
  SurahMeta(this.number, Map<String, dynamic> j) : name = j['name'], ayahs = j['ayahs'], place = j['place'], page = j['page'];
  final int number, ayahs, page;
  final String name, place;
}

/// Where a juz, a hizb or a quarter of a hizb begins: its number, its first ayah ("2:142") and that ayah's page.
/// A quarter also says which hizb it is of ([n] is then 1 to 4 within it).
class Division {
  Division(Map<String, dynamic> j) : n = j['n'], ayah = j['ayah'], page = j['page'], hizb = j['hizb'] ?? 0, juz = j['juz'];
  final int n, page, hizb;

  /// The juz that begins here (a quarter's list names it on the first quarter of a juz only).
  final int? juz;
  final String ayah;
  int get surah => int.parse(ayah.split(':')[0]);
  int get verse => int.parse(ayah.split(':')[1]);
}

class Meta {
  Meta(Map<String, dynamic> j)
    : first = j['first'],
      last = j['last'],
      pages = [for (final p in j['pages']) PageMeta(p)],
      surahs = {for (final e in (j['surahs'] as Map<String, dynamic>).entries) int.parse(e.key): SurahMeta(int.parse(e.key), e.value)},
      juz = [for (final d in j['juz'] ?? const []) Division(d)],
      hizb = [for (final d in j['hizb'] ?? const []) Division(d)],
      rub = [for (final d in j['rub'] ?? const []) Division(d)];
  factory Meta.parse(String text) => Meta(jsonDecode(text));

  final int first, last;
  final List<PageMeta> pages;
  final Map<int, SurahMeta> surahs;
  final List<Division> juz, hizb, rub;

  PageMeta page(int n) => pages.firstWhere((p) => p.page == n);

  /// How many ayat come before each surah in the mushaf.
  late final Map<int, int> _before = () {
    var n = 0;
    return {for (final s in surahs.keys.toList()..sort()) s: (n += surahs[s]!.ayahs) - surahs[s]!.ayahs};
  }();

  /// An ayah's place in the whole mushaf, counted from 0; and the ayah that stands at a place.
  int placeOf(String key) {
    final [s, a] = key.split(':').map(int.parse).toList();
    return _before[s]! + a - 1;
  }

  (int, int) ayahAt(int place) {
    final s = _before.keys.lastWhere((s) => _before[s]! <= place);
    return (s, place - _before[s]! + 1);
  }

  /// The place of the last ayah of the surah that the ayah at [place] is in.
  int surahEndOf(int place) {
    final (s, _) = ayahAt(place);
    return _before[s]! + surahs[s]!.ayahs - 1;
  }

  String surahName(int s) => 'سورة ${surahs[s]!.name}';

  /// The surah a page belongs to: the last one that begins on it or before it.
  String pageSurah(int p) {
    SurahMeta? at;
    for (final s in surahs.values) {
      if (s.page <= p && (at == null || s.number > at.number)) at = s;
    }
    return at?.name ?? '';
  }
}
