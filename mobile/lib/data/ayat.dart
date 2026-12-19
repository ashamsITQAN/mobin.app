// The words of every ayah (data/search.json, as scripts/build.py writes it for the web app: rows of
// [surah, ayah, page, [words]], in the everyday spelling with its marks). The index names a juz, a hizb or a quarter
// by the opening words of its first ayah; and the search looks here for what a reader writes.
//
// The search is the web app's own, rule for rule (public/index.html: fold, near, search, searchPlaces), so the same
// words find the same ayat in both; test/search_test.dart holds the two to that.
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../ui/colors.dart';
import 'meta.dart';

final _marks = RegExp('[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640]'), _alifs = RegExp('[أإآٱ]'), _spaces = RegExp(r'\s+');

/// A word as it is compared: without its marks, and with what people commonly mistype made one (the seats of the
/// hamza, the forms of the alif, ta marbuta and ha, alif maqsura and ya).
String fold(String s) => s.replaceAll(_marks, '').replaceAll(_alifs, 'ا').replaceAll('ؤ', 'و').replaceAll('ئ', 'ي').replaceAll('ء', '').replaceAll('ى', 'ي').replaceAll('ة', 'ه');

/// True when [a] and [b] differ by at most [max] single-letter edits (a letter added, dropped, or put for another).
bool near(String a, String b, int max) {
  if ((a.length - b.length).abs() > max) return false;
  var prev = List<int>.generate(b.length + 1, (i) => i), row = List<int>.filled(b.length + 1, 0);
  for (var i = 1; i <= a.length; i++) {
    row[0] = i;
    var best = i;
    final ca = a.codeUnitAt(i - 1);
    for (var j = 1; j <= b.length; j++) {
      var v = prev[j - 1] + (ca == b.codeUnitAt(j - 1) ? 0 : 1);
      if (prev[j] + 1 < v) v = prev[j] + 1;
      if (row[j - 1] + 1 < v) v = row[j - 1] + 1;
      row[j] = v;
      if (v < best) best = v;
    }
    if (best > max) return false;
    final t = prev;
    prev = row;
    row = t;
  }
  return prev[b.length] <= max;
}

/// One ayah: where it is, its words as written, and as compared.
class AyahRow {
  AyahRow(this.surah, this.ayah, this.page, this.words) : norm = [for (final w in words) fold(w)] {
    line = ' ${norm.join(' ')} ';
  }
  final int surah, ayah, page;
  final List<String> words, norm;
  late final String line;
  String get key => '$surah:$ayah';
}

/// An ayah found, and which of its words answer what was written (counted from 0).
class AyahHit {
  AyahHit(this.row, this.words);
  final AyahRow row;
  final List<int> words;
}

/// What a search found; [fuzzy]: only by letting a letter or two differ from what was written.
class Found {
  const Found(this.hits, this.fuzzy);
  final List<AyahHit> hits;
  final bool fuzzy;
}

/// A place offered above the ayat found: a surah, a page, a juz, a hizb, a quarter.
class PlaceHit {
  const PlaceHit(this.title, this.sub, this.page, [this.ayah]);
  final String title, sub;
  final int page;

  /// The ayah the place begins with, shaded on arriving (a surah and a page have none).
  final String? ayah;
}

class Ayat {
  Ayat(this.rows) {
    final seen = <String>{};
    for (var i = 0; i < rows.length; i++) {
      _at[rows[i].key] = i;
      seen.addAll(rows[i].norm);
    }
    vocab = seen.toList();
  }
  factory Ayat.parse(String text) => Ayat([for (final r in jsonDecode(text) as List) AyahRow(r[0], r[1], r[2], List<String>.from(r[3]))]);

  final List<AyahRow> rows;
  final _at = <String, int>{};

  /// Every different word of the mushaf, as compared.
  late final List<String> vocab;

  /// The ayah named [key] ("2:7").
  AyahRow? row(String key) {
    final i = _at[key];
    return i == null ? null : rows[i];
  }

  List<String>? words(String key) {
    final i = _at[key];
    return i == null ? null : rows[i].words;
  }

  /// «سورة البقرة ﴿سَيَقُولُ السُّفَهَاءُ مِنَ النَّاسِ مَا…﴾»: the surah and the first [n] words of the ayah.
  static String opener(Meta meta, Ayat? ayat, String key, [int n = 5]) {
    final surah = meta.surahName(int.parse(key.split(':')[0])), w = ayat?.words(key);
    if (w == null) return surah;
    return '$surah ﴿${w.take(n).join(' ')}${w.length > n ? '…' : ''}﴾';
  }

  /// The ayat that hold what was written: first the words as written, in their order (a written word may be part of
  /// a longer one); failing that, every word present in any order; failing that, each word one letter off (two for a
  /// long word).
  Found search(String query) {
    final qw = fold(query).split(_spaces).where((w) => w.isNotEmpty).toList();
    if (qw.isEmpty || qw.join().length < 2) return const Found([], false);
    final phrase = qw.join(' '), n = qw.length;
    List<int> pick(AyahRow r, bool Function(String) test) => [
      for (var i = 0; i < r.norm.length; i++)
        if (test(r.norm[i])) i,
    ];
    var hits = <AyahHit>[];
    for (final r in rows) {
      if (!r.line.contains(phrase)) continue;
      final idx = <int>{};
      for (var i = 0; i + n <= r.norm.length; i++) {
        var all = true;
        for (var k = 0; k < n && all; k++) {
          final w = qw[k], x = r.norm[i + k];
          all = n == 1 ? x.contains(w) : (k == 0 ? x.endsWith(w) : (k == n - 1 ? x.startsWith(w) : x == w));
        }
        if (all) {
          for (var k = 0; k < n; k++) {
            idx.add(i + k);
          }
        }
      }
      hits.add(AyahHit(r, idx.toList()));
    }
    if (hits.isNotEmpty) return Found(hits, false);
    hits = [
      for (final r in rows)
        if (qw.every(r.line.contains)) AyahHit(r, pick(r, (x) => qw.any(x.contains))),
    ];
    if (hits.isNotEmpty) return Found(hits, false);
    final sets = <Set<String>>[];
    for (final w in qw) {
      final alts = w.length < 3
          ? {w}
          : {
              for (final v in vocab)
                if (near(w, v, w.length >= 7 ? 2 : 1)) v,
            };
      if (alts.isEmpty) return const Found([], true);
      sets.add(alts);
    }
    hits = [
      for (final r in rows)
        if (sets.every((set) => r.norm.any(set.contains))) AyahHit(r, pick(r, (x) => sets.any((set) => set.contains(x)))),
    ];
    return Found(hits, true);
  }

  static final _number = RegExp(r'^(سوره|السوره|جز|الجز|حزب|الحزب|صفحه|الصفحه|ص)?\s*(\d{1,3})$'), _surahWord = RegExp(r'^(سوره|السوره)\s+'), _al = RegExp('^ال'), _spaceOrAlif = RegExp(r'[\sا]');
  static const _quarters = ['الحزب', 'ربع الحزب', 'نصف الحزب', 'ثلاثة أرباع الحزب'];

  /// A surah by its name or its number, a juz, a hizb or a page by its number, a quarter by the words it opens with
  /// as those who know the Quran by heart name it («سيقول السفهاء»).
  List<PlaceHit> places(Meta meta, String query) {
    final q = fold(query).replaceAllMapped(RegExp('[٠-٩]'), (m) => '${m[0]!.codeUnitAt(0) - 0x660}').replaceAllMapped(RegExp('[۰-۹]'), (m) => '${m[0]!.codeUnitAt(0) - 0x6f0}').trim();
    final out = <PlaceHit>[], m = _number.firstMatch(q);
    void surah(SurahMeta x) => out.add(PlaceHit('سورة ${x.name}', '${x.place} · ${ar(x.ayahs)} آية · الصفحة ${ar(x.page)}', x.page));
    if (m != null) {
      // a bare number: the page first, then the surah, the hizb and the juz
      final n = int.parse(m[2]!), kind = (m[1] ?? '').replaceFirst(_al, ''); // (the fold drops the hamza of «جزء»)
      if ((kind.isEmpty || kind == 'صفحه' || kind == 'ص') && n >= 1 && n <= 604) out.add(PlaceHit('الصفحة ${ar(n)}', '', n));
      if ((kind.isEmpty || kind == 'سوره') && meta.surahs[n] != null) surah(meta.surahs[n]!);
      for (final (list, word, name) in [(meta.hizb, 'حزب', 'الحزب '), (meta.juz, 'جز', 'الجزء ')]) {
        if (kind.isNotEmpty && kind != word) continue;
        for (final d in list) {
          if (d.n == n) {
            out.add(PlaceHit('$name${ar(n)}', 'الصفحة ${ar(d.page)}', d.page, d.ayah));
            break;
          }
        }
      }
      return out;
    }
    final name = q.replaceFirst(_surahWord, ''), bareName = name.replaceFirst(_al, '');
    if (name.length >= 2) {
      // («الم» is not «م»: a bare letter would match half the surahs)
      final numbers = meta.surahs.keys.toList()..sort();
      numbers
          .where((k) {
            final f = fold(meta.surahs[k]!.name);
            return f.contains(name) || (bareName.length >= 2 && f.replaceFirst(_al, '').contains(bareName));
          })
          .take(8)
          .forEach((k) => surah(meta.surahs[k]!));
    }
    // From the start of the quarter's first ayah, the next one joined when the first is under four words («حم»);
    // spaces and alifs aside, since «يا أيها» is «ياأيها» in the text.
    String key(String t) => t.replaceAll(_spaceOrAlif, '');
    final qk = key(q);
    if (qk.length >= 3) {
      var taken = 0;
      for (final r in meta.rub) {
        final i = _at[r.ayah];
        if (i == null) continue;
        final a = rows[i], next = a.words.length < 4 && i + 1 < rows.length ? rows[i + 1] : null;
        final w = next == null ? a.words : [...a.words, ...next.words], nw = next == null ? a.norm : [...a.norm, ...next.norm];
        if (!key(nw.join()).startsWith(qk)) continue;
        out.add(
          PlaceHit(
            '${_quarters[(r.n - 1) % 4]} ${ar(r.hizb)} · الجزء ${ar((r.hizb / 2).ceil())}',
            'سورة ${meta.surahs[r.surah]!.name} ﴿${w.take(5).join(' ')}${w.length > 5 ? '…' : ''}﴾ · الصفحة ${ar(r.page)}',
            r.page,
            r.ayah,
          ),
        );
        if (++taken == 8) break;
      }
    }
    return out;
  }
}

/// Read once, when first wanted, and kept. The app's own file (a megabyte and a half) is read and made ready for the
/// search away from the screen's own work, so opening the search never holds a frame back.
class AyatSource {
  AyatSource([this._read, this._readLetters, this.pageOf]);
  final Future<String> Function()? _read, _readLetters;

  /// The page of the mushaf shown that holds an ayah, when it is not the print the rows name (the 1405 print).
  final int Function(String key)? pageOf;
  Future<List<int>?>? _letters;

  /// The letters of each ayah as written in this mushaf (the web app's data/letters.json), counted from 0 in the
  /// mushaf; null when they cannot be read.
  Future<List<int>?> letters() => _letters ??= (_readLetters ?? () => rootBundle.loadString('assets/data/letters.json'))().then<List<int>?>(
    (t) => [for (final v in jsonDecode(t) as List) (v as num).toInt()],
    onError: (Object _) => null,
  );
  Future<Ayat>? _loading;
  Ayat? ready;

  Future<Ayat> load() {
    if (_loading != null) return _loading!;
    final read = _read;
    final f = read == null ? rootBundle.loadString('assets/data/search.json').then((t) => compute(Ayat.parse, t)) : read().then(Ayat.parse);
    final turn = pageOf;
    return _loading = f.then(
      (a) => ready = turn == null ? a : Ayat([for (final r in a.rows) AyahRow(r.surah, r.ayah, turn(r.key), r.words)]),
      onError: (Object e, StackTrace s) {
        _loading = null; // asked again, it is read again
        Error.throwWithStackTrace(e, s);
      },
    );
  }
}
