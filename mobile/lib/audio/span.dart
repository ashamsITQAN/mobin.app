import '../data/meta.dart';
import '../ui/colors.dart' show ar;
import 'recitations.dart';

/// A stretch of the mushaf to listen to that is not one surah: the page, from the page on, a juz, a hizb or a quarter
/// (Ahmad, 28 Dec 2026). It goes from ayah [a] to ayah [b], counted from 0 over the whole mushaf, and is played surah by
/// surah, each part a listening session that carries the stretch with it (the web app's c.span). [run] of [times] counts
/// the whole stretch, and with [next] it goes on: a page to the next page, "from the page" to the surah after it.
class Span {
  const Span(this.name, this.a, this.b, {this.page, this.ayat = false, this.times = 1, this.run = 1, this.next = false});
  final String name;
  final int a, b, times, run;
  final int? page;

  /// Some of a surah's ayat, as the reader chose them: going on is then the rest of the surah, once.
  final bool ayat;
  final bool next;

  factory Span.page(Meta meta, int page) {
    final m = meta.page(page);
    return Span('الصفحة ${ar(page)}', meta.placeOf(m.first), meta.placeOf(m.last), page: page);
  }

  /// From the start of a page to the end of the last surah on it (a page may end one surah and begin another).
  factory Span.from(Meta meta, int page) {
    final m = meta.page(page), surah = int.parse(m.last.split(':')[0]);
    return Span('من ص ${ar(page)}', meta.placeOf(m.first), meta.placeOf('$surah:${meta.surahs[surah]!.ayahs}'));
  }

  /// Some of a surah's ayat, from one to another (Ahmad, 28 Dec 2026).
  factory Span.ayat(Meta meta, int surah, int a, int b) =>
      Span('${meta.surahs[surah]!.name} ${ar(a)}${b > a ? '–${ar(b)}' : ''}', meta.placeOf('$surah:$a'), meta.placeOf('$surah:$b'), ayat: true);

  /// A juz, a hizb or a quarter, one of [all] in their order: up to the ayah before the next one.
  factory Span.part(Meta meta, String name, List<Division> all, int i) => Span(name, meta.placeOf(all[i].ayah), i + 1 < all.length ? meta.placeOf(all[i + 1].ayah) - 1 : meta.placeOf('114:6'));

  Span asked({int? times, int? run, bool? next}) => Span(name, a, b, page: page, ayat: ayat, times: times ?? this.times, run: run ?? this.run, next: next ?? this.next);

  int lastSurah(Meta meta) => meta.ayahAt(b).$1;

  /// Whether it goes over more than one surah.
  bool many(Meta meta) => meta.ayahAt(a).$1 != lastSurah(meta);

  /// Whether a reciter's recitation is timed in every surah of it (one without moments can only be heard surah by surah).
  bool timedFor(Meta meta, Reciter reciter) {
    for (var s = meta.ayahAt(a).$1; s <= lastSurah(meta); s++) {
      if (!reciter.timedIn(s)) return false;
    }
    return true;
  }
}
