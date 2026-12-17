// The mushaf's index (data/meta.json, as scripts/build.py writes it for the web app): pages, surahs, juz, hizb, quarters.
import 'dart:convert';

class PageMeta {
  PageMeta(Map<String, dynamic> j)
      : page = j['page'],
        surahs = List<int>.from(j['surahs']),
        first = j['first'],
        last = j['last'],
        juz = j['juz'],
        hizb = j['hizb'],
        rub = j['rub'];
  final int page, juz, hizb, rub;
  final List<int> surahs;
  final String first, last;
}

class SurahMeta {
  SurahMeta(this.number, Map<String, dynamic> j)
      : name = j['name'],
        ayahs = j['ayahs'],
        place = j['place'],
        page = j['page'];
  final int number, ayahs, page;
  final String name, place;
}

class Meta {
  Meta(Map<String, dynamic> j)
      : first = j['first'],
        last = j['last'],
        pages = [for (final p in j['pages']) PageMeta(p)],
        surahs = {for (final e in (j['surahs'] as Map<String, dynamic>).entries) int.parse(e.key): SurahMeta(int.parse(e.key), e.value)};
  factory Meta.parse(String text) => Meta(jsonDecode(text));

  final int first, last;
  final List<PageMeta> pages;
  final Map<int, SurahMeta> surahs;

  PageMeta page(int n) => pages.firstWhere((p) => p.page == n);
  String surahName(int s) => 'سورة ${surahs[s]!.name}';
}
