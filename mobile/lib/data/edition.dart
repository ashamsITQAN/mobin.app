// The two mushafs (the web app's ED, cp(), cpRange()): the current print (1439, the default) and the 1405 print, chosen in
// the settings. The 1405 pages have the current pages' structure, so every service works on them; 36 of its 604 pages hold
// other ayat, so it has its own index (data/meta-1405.json). What is filed by page (the content of every service, the
// ayah texts) stays filed by the current print's pages: an ayah's file is found whichever mushaf is shown.
import 'meta.dart';

class Edition {
  Edition(this.id, this.shown, this.filed) {
    var g = 0;
    for (var s = 1; filed.surahs.containsKey(s); s++) {
      _before[s] = g;
      g += filed.surahs[s]!.ayahs;
    }
    _shownFirst = [for (final p in shown.pages) _g(p.first)];
    _filedFirst = [for (final p in filed.pages) _g(p.first)];
  }

  /// "1439" or "1405".
  final String id;

  /// The index of the mushaf shown, and of the one the content is filed by.
  final Meta shown, filed;
  final _before = <int, int>{};
  late final List<int> _shownFirst, _filedFirst;

  bool get old => id == '1405';

  /// An ayah's place in the order of the mushaf ("2:7" or a word "2:7:3").
  int _g(String key) {
    final p = key.split(':');
    return (_before[int.parse(p[0])] ?? 0) + int.parse(p[1]);
  }

  static int _last(List<int> firsts, int g) {
    var lo = 0, hi = firsts.length - 1;
    while (lo < hi) {
      final m = (lo + hi + 1) >> 1;
      if (firsts[m] <= g) {
        lo = m;
      } else {
        hi = m - 1;
      }
    }
    return lo;
  }

  /// The page whose content files hold [key]: the shown page itself in the current print.
  int filedAt(String? key, int page) => !old || key == null ? page : filed.pages[_last(_filedFirst, _g(key))].page;

  /// The content pages a page of the mushaf shown spans.
  List<int> filedPages(int page) {
    if (!old) return [page];
    final pm = shown.pages.where((p) => p.page == page).firstOrNull;
    if (pm == null) return [page];
    final a = filedAt(pm.first, page), b = filedAt(pm.last, page);
    return [for (var i = a; i <= b; i++) i];
  }

  /// The page of the mushaf shown that holds [key].
  int pageOf(String key) => shown.pages[_last(_shownFirst, _g(key))].page;
}
