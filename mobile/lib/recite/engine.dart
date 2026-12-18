// The feedback engine, as Quran Lab documents it (https://sdk.quranlab.ai/docs/engine) and as the web app has it in
// public/engine.js: the one computation the model's thresholds were fitted for. It reads the heads of a whole take,
// once the take has ended, with the thresholds of the loaded model's calibration and the expected units of the ayah,
// and gives, per place, what the model heard against what the ayah has. No number here is a threshold: every cut
// comes from the calibration passed in. test/engine_test.dart holds it to Quran Lab's published vectors, the same
// files the web app's own engine is held to (tests/fixtures/engine-vectors).
// Token ids: blank 0, word bar 1, consonants 2..29, ikhfa nasal 30, short vowels 31..33, long vowels 34..36.
import 'dart:math' as math;
import 'dart:typed_data';

const double _neg = double.negativeInfinity;
const int _blank = 0, _bar = 1;

// log(1 + x), exact to the last place for the small x met here (dart:math has none).
double _log1p(double x) {
  final u = 1.0 + x;
  return u == 1.0 ? x : math.log(u) * x / (u - 1.0);
}

double _lae(double a, double b) => a == _neg ? b : (b == _neg ? a : (a > b ? a + _log1p(math.exp(b - a)) : b + _log1p(math.exp(a - b))));
bool _isCons(int u) => u >= 2 && u <= 29;
bool _isVowel(int u) => u >= 31 && u <= 36;
bool _isLong(int u) => u >= 34 && u <= 36;
bool _isShort(int u) => u >= 31 && u <= 33;
double _clip(double x, List<dynamic> c) => x.isNaN ? -30 : math.max((c[0] as num).toDouble(), math.min((c[1] as num).toDouble(), x));

/// One head of the model over a take: frames x classes, row by row.
class Head {
  const Head(this.frames, this.classes, this.values);
  final int frames, classes;
  final Float32List values;
}

/// The forward and backward variables of a path on one CTC head.
class Lattice {
  Lattice(this.al, this.be, this.s, this.ll);
  final Float64List al, be;
  final int s;
  final double ll;
}

/// Forward and backward variables of the path on one CTC head (log-probabilities).
Lattice lattice(Float64List h, int frames, int classes, List<int> p) {
  final n = p.length, s = 2 * n + 1, sym = Int32List(s);
  for (var i = 0; i < n; i++) {
    sym[2 * i + 1] = p[i];
  }
  final al = Float64List(frames * s)..fillRange(0, frames * s, _neg), be = Float64List(frames * s)..fillRange(0, frames * s, _neg);
  al[0] = h[_blank];
  if (n > 0) al[1] = h[p[0]];
  for (var t = 1; t < frames; t++) {
    final o = t * s, q = o - s, hh = t * classes;
    for (var j = 0; j < s; j++) {
      var v = al[q + j];
      if (j > 0) v = _lae(v, al[q + j - 1]);
      if (j > 1 && sym[j] != _blank && sym[j] != sym[j - 2]) v = _lae(v, al[q + j - 2]);
      al[o + j] = v == _neg ? _neg : v + h[hh + sym[j]];
    }
  }
  final last = (frames - 1) * s;
  be[last + s - 1] = 0;
  if (s > 1) be[last + s - 2] = 0;
  for (var t = frames - 2; t >= 0; t--) {
    final o = t * s, q = o + s, hh = (t + 1) * classes;
    for (var j = 0; j < s; j++) {
      var v = be[q + j] == _neg ? _neg : be[q + j] + h[hh + sym[j]];
      if (j + 1 < s && be[q + j + 1] != _neg) v = _lae(v, be[q + j + 1] + h[hh + sym[j + 1]]);
      if (j + 2 < s && sym[j + 2] != _blank && sym[j + 2] != sym[j] && be[q + j + 2] != _neg) v = _lae(v, be[q + j + 2] + h[hh + sym[j + 2]]);
      be[o + j] = v;
    }
  }
  final ll = s > 1 ? _lae(al[last + s - 1], al[last + s - 2]) : al[last + s - 1];
  return Lattice(al, be, s, ll);
}

/// The likelihood of the path with units [i, i+k) replaced by [w]: the forward variables before the window, a short
/// forward over the changed window on every frame, and the backward variables after it. Exact.
double llAlt(Float64List h, int frames, int classes, List<int> p, Lattice lat, int i, int k, List<int> w) {
  final n = p.length, s = lat.s, al = lat.al, be = lat.be, m = w.length, jn = 2 * m + 1, sym = Int32List(jn);
  for (var j = 0; j < m; j++) {
    sym[2 * j + 1] = w[j];
  }
  final pre = i > 0 ? 2 * i - 1 : -1, prevU = i > 0 ? p[i - 1] : -1, q = i + k < n ? 2 * (i + k) + 1 : -1, nextU = q >= 0 ? p[i + k] : -1;
  var a = Float64List(jn)..fillRange(0, jn, _neg), b = Float64List(jn)..fillRange(0, jn, _neg);
  var total = _neg;
  if (i == 0) {
    a[0] = h[_blank];
    if (m > 0) a[1] = h[w[0]];
    if (q >= 0 && m == 0) total = h[nextU] + be[q]; // the take may begin on the unit after an emptied window
  }
  for (var t = 1; t < frames; t++) {
    final hh = t * classes, inPrev = pre >= 0 ? al[(t - 1) * s + pre] : _neg;
    if (q >= 0) {
      // what enters the first state after the window at this frame
      var e = a[jn - 1];
      if (m > 0) {
        if (w[m - 1] != nextU) e = _lae(e, a[jn - 2]);
      } else if (pre >= 0 && prevU != nextU) {
        e = _lae(e, inPrev);
      }
      if (e != _neg && be[t * s + q] != _neg) total = _lae(total, e + h[hh + nextU] + be[t * s + q]);
    }
    for (var j = 0; j < jn; j++) {
      var v = a[j];
      if (j > 0) v = _lae(v, a[j - 1]);
      if (j > 1 && sym[j] != _blank && sym[j] != sym[j - 2]) v = _lae(v, a[j - 2]);
      if (j == 0) {
        v = _lae(v, inPrev);
      } else if (j == 1 && w[0] != prevU) {
        v = _lae(v, inPrev);
      }
      b[j] = v == _neg ? _neg : v + h[hh + sym[j]];
    }
    final x = a;
    a = b;
    b = x;
  }
  if (q < 0) {
    total = a[jn - 1];
    if (m > 0) {
      total = _lae(total, a[jn - 2]);
    } else if (pre >= 0) {
      total = _lae(total, al[(frames - 1) * s + pre]);
    }
  }
  return total;
}

/// One alternative of a window: the units in its place, its class, and the edit that makes it.
class Alternative {
  const Alternative(this.w, this.cls, this.edit);
  final List<int> w;
  final String cls;
  final List<Object> edit;
}

/// The alternatives of a window, in the documented order: per position every substitution within the group in
/// ascending id, then the deletion, then (a consonant or the nasal with no vowel after it inside the window) each
/// vowel inserted.
List<Alternative> alternatives(List<int> win) {
  final out = <Alternative>[];
  for (var p = 0; p < win.length; p++) {
    final u = win[p], v = _isVowel(u), lo = v ? 31 : 2, hi = v ? 36 : 30;
    for (var x = lo; x <= hi; x++) {
      if (x == u) continue;
      final w = [...win]..[p] = x;
      out.add(Alternative(w, v ? ((x - u).abs() == 3 ? (u < 34 ? 'short_to_long' : 'long_to_short') : 'vowel_sub') : 'cons_sub', ['sub', p, x]));
    }
    out.add(Alternative([...win]..removeAt(p), v ? 'vowel_del' : 'cons_del', ['del', p]));
    if (!v && !(p + 1 < win.length && _isVowel(win[p + 1]))) {
      for (var x = 31; x <= 36; x++) {
        out.add(Alternative([...win]..insert(p + 1, x), 'vowel_ins', ['ins', p + 1, x]));
      }
    }
  }
  return out;
}

bool _shows(Object? status, bool chosen) => status == 'validated' || ((status == 'experimental' || status == 'unverified') && chosen);

/// The best alternative of one class at a site.
class ClassRead {
  const ClassRead(this.alternative, this.edit, this.llrLogProbs, this.llrInter1, this.fused);
  final List<int> alternative;
  final List<Object> edit;
  final double llrLogProbs, llrInter1, fused;
}

/// A consonant of the path with the vowel after it: each class's best alternative, and per set the classes over
/// their threshold with the strongest of them.
class Site {
  const Site(this.i, this.window, this.word, this.classes, this.flagged);
  final int i, word;
  final List<int> window;
  final Map<String, ClassRead> classes;
  final Map<String, ({List<String> classes, String? siteClass})> flagged;
}

/// A word's strongest alternative (none: a word nothing could be put in place of).
class WordRead {
  const WordRead(this.word, this.flagged, {this.fused, this.cls, this.edit, this.alternative});
  final int word;
  final Map<String, bool> flagged;
  final double? fused;
  final String? cls;
  final List<Object>? edit;
  final List<int>? alternative;
}

class MaddItem {
  const MaddItem(this.i, this.cls, this.scoring, this.aaredAtStop, this.ratio, this.count, this.flagged);
  final int i;
  final String cls;
  final List<int> scoring;
  final bool aaredAtStop;
  final double? ratio;
  final Map<String, int?> count;
  final Map<String, bool> flagged;
}

/// A qalqalah letter's burst, or a geminate letter's hold ([p]: none when the take ends before it can be read).
class Held {
  const Held(this.i, this.p, this.flagged);
  final int i;
  final double? p;
  final Map<String, bool> flagged;
}

class EngineResult {
  const EngineResult({
    required this.path,
    required this.pathWord,
    required this.sites,
    required this.words,
    required this.spans,
    required this.shortVowelMedian,
    required this.madd,
    required this.qalqalah,
    required this.gemination,
    required this.ll,
  });
  final List<int> path, pathWord;
  final List<Site> sites;
  final List<WordRead> words;

  /// Per unit of the path: its index, its first frame and the frame after its last, on the timing head.
  final List<List<int>> spans;
  final double? shortVowelMedian;
  final List<MaddItem> madd;
  final List<Held> qalqalah, gemination;
  final ({double logProbs, double inter1}) ll;
}

/// [heads]: by name; [calibration]: the parsed calibration; [units] and [words] as model.reference gives them (word
/// bars included); [lengthening] `[{unit, class, scoring}]` and [geminate] `[unit]` by position in the units without
/// the word bars. Returns every value, with the flags of each set asked for.
EngineResult runEngine({
  required Map<String, Head> heads,
  required Map<String, dynamic> calibration,
  required String context,
  required List<int> units,
  required List<int> words,
  List<Map<String, dynamic>> lengthening = const [],
  List<int> geminate = const [],
  List<String>? sets,
  List<String>? lengthSets,
  List<String> optIn = const [],
}) {
  final cx = (calibration['contexts'] as Map<String, dynamic>)[context] as Map<String, dynamic>, chosen = optIn.toSet(), order = [for (final c in calibration['classes'] as List) c as String];
  final p = <int>[], pw = <int>[];
  for (var i = 0; i < units.length; i++) {
    if (units[i] != _bar) {
      p.add(units[i]);
      pw.add(words[i]);
    }
  }
  final n = p.length, hA = heads['log_probs']!, hB = heads['inter1_log_probs']!, frames = hA.frames, classes = hA.classes;
  final a = Float64List.fromList(hA.values), b = Float64List.fromList(hB.values);
  for (var t = 0; t < frames; t++) {
    // the word bar folded into blank
    b[t * classes + _blank] = _lae(b[t * classes + _blank], b[t * classes + _bar]);
    b[t * classes + _bar] = _neg;
  }
  final la = lattice(a, frames, classes, p), lb = lattice(b, frames, classes, p), fz = cx['fusion'] as Map<String, dynamic>, fa = fz['a'] as Map<String, dynamic>, fc = fz['clip'] as List;
  ({double llrA, double llrB, double fused}) score(int i, int k, Alternative alt) {
    final x = llAlt(a, frames, classes, p, la, i, k, alt.w) - la.ll, y = llAlt(b, frames, classes, p, lb, i, k, alt.w) - lb.ll, w = ((fa[alt.cls] ?? fa['default']) as num).toDouble();
    return (llrA: _clip(x, fc), llrB: _clip(y, fc), fused: _clip(w * x + (1 - w) * y, fc));
  }

  final siteSets = sets ?? const ['strict'], sites = <Site>[], cxSites = (cx['sites'] as Map<String, dynamic>?) ?? const {};
  for (var i = 0; i < n; i++) {
    if (!_isCons(p[i])) continue;
    final k = i + 1 < n && _isVowel(p[i + 1]) ? 2 : 1, win = p.sublist(i, i + k), read = <String, ClassRead>{};
    for (final alt in alternatives(win)) {
      final s = score(i, k, alt), cur = read[alt.cls];
      if (cur == null || s.fused > cur.fused) read[alt.cls] = ClassRead(alt.w, alt.edit, s.llrA, s.llrB, s.fused);
    }
    final flagged = <String, ({List<String> classes, String? siteClass})>{};
    for (final set in siteSets) {
      final list = [
        for (final c in order)
          if (read[c] != null && cxSites[c] != null && _shows(cxSites[c]['status'], chosen.contains(c)) && read[c]!.fused > ((cxSites[c]['thresholds'] as Map)[set] as num)) c,
      ];
      String? best;
      for (final c in list) {
        if (best == null || read[c]!.fused > read[best]!.fused) best = c;
      }
      flagged[set] = (classes: list, siteClass: best);
    }
    sites.add(Site(i, win, pw[i], read, flagged));
  }
  // the per-word readout
  final wordReads = <WordRead>[], cw = cx['word'] as Map<String, dynamic>?;
  if (cw != null) {
    for (var i = 0; i < n;) {
      var j = i;
      while (j < n && pw[j] == pw[i]) {
        j++;
      }
      ({double fused, Alternative alt})? best;
      for (final alt in alternatives(p.sublist(i, j))) {
        if (alt.w.isEmpty) continue;
        final s = score(i, j - i, alt);
        if (best == null || s.fused > best.fused) best = (fused: s.fused, alt: alt);
      }
      final flagged = <String, bool>{
        for (final e in (cw['presets'] as Map<String, dynamic>).entries)
          e.key: best != null && _shows(cw['status'], chosen.contains('word')) && best.fused >= math.max((e.value['tau'] as num).toDouble(), (cw['floor'] as num).toDouble()),
      };
      wordReads.add(WordRead(pw[i], flagged, fused: best?.fused, cls: best?.alt.cls, edit: best?.alt.edit, alternative: best?.alt.w));
      i = j;
    }
  }
  // the spans: the best path of the units on the timing head, one blank between words and at both ends
  final hT = heads['timing_log_probs']!, t2 = hT.frames, c2 = hT.classes, v = hT.values, st = <int>[], unitState = Int32List(n);
  st.add(-1);
  for (var i = 0; i < n; i++) {
    if (i > 0 && pw[i] != pw[i - 1]) st.add(-1);
    unitState[i] = st.length;
    st.add(i);
  }
  st.add(-1);
  final ns = st.length, back = Int8List(t2 * ns);
  double em(int t, int s) => v[t * c2 + (st[s] < 0 ? _blank : p[st[s]])];
  var dp = Float64List(ns)..fillRange(0, ns, _neg), nx = Float64List(ns);
  dp[0] = em(0, 0);
  if (ns > 1) dp[1] = em(0, 1);
  for (var t = 1; t < t2; t++) {
    for (var s = 0; s < ns; s++) {
      var x = dp[s], bk = 0; // staying comes before moving, moving before jumping
      if (s > 0 && dp[s - 1] > x) {
        x = dp[s - 1];
        bk = 1;
      }
      if (s > 1 && st[s] >= 0 && st[s - 1] < 0 && dp[s - 2] > x) {
        x = dp[s - 2];
        bk = 2;
      }
      nx[s] = x == _neg ? _neg : x + em(t, s);
      back[t * ns + s] = bk;
    }
    final x = dp;
    dp = nx;
    nx = x;
  }
  final first = Int32List(ns)..fillRange(0, ns, -1), last = Int32List(ns)..fillRange(0, ns, -1);
  var s = ns > 1 && dp[ns - 2] > dp[ns - 1] ? ns - 2 : ns - 1; // of the two ends, the last blank wins a tie
  for (var t = t2 - 1; t >= 0; t--) {
    if (last[s] < 0) last[s] = t;
    first[s] = t;
    s -= back[t * ns + s];
  }
  final spans = [
    for (var i = 0; i < n; i++) [i, first[unitState[i]], last[unitState[i]] + 1],
  ];
  int len(int i) => spans[i][2] - spans[i][1];
  final lenSets =
      lengthSets ??
      [
        for (final x in siteSets)
          if (x == 'strict' || x == 'balanced') x,
      ];
  // lengthening
  final shortLens = [
    for (var i = 0; i < n; i++)
      if (_isShort(p[i])) len(i),
  ]..sort();
  final double? med = shortLens.isEmpty
      ? null
      : (shortLens.length.isOdd ? shortLens[(shortLens.length - 1) ~/ 2].toDouble() : (shortLens[shortLens.length ~/ 2 - 1] + shortLens[shortLens.length ~/ 2]) / 2);
  final entry = {for (final e in lengthening) e['unit'] as int: e};
  final madd = <MaddItem>[], m = cx['madd'] as Map<String, dynamic>?;
  for (var i = 0; i < n; i++) {
    if (!_isLong(p[i])) continue;
    final e = entry[i];
    var cls = e?['class'] as String?, scoring = e == null ? null : [for (final x in e['scoring'] as List) (x as num).toInt()], aared = false;
    if (i == n - 2 && _isCons(p[n - 1]) && (e == null || cls == 'fixed2')) {
      // the last word is read with its stop
      cls = 'free';
      scoring = [2, 4, 6];
      aared = true;
    }
    if (cls == null) continue;
    final ok = m != null && shortLens.length >= (m['min_short_vowels'] as num) && (med ?? 0) > 0, ratio = ok ? len(i) / med! : null, count = <String, int?>{}, flagged = <String, bool>{};
    for (final set in lenSets) {
      if (!ok) {
        count[set] = null;
        flagged[set] = false;
        continue;
      }
      final presetCuts = (m['preset_cuts'] as Map<String, dynamic>?)?[set] as Map<String, dynamic>?, all = m['cuts'] as Map<String, dynamic>;
      final cuts = (presetCuts?[cls] ?? all[cls] ?? presetCuts?['free'] ?? all['free']) as Map<String, dynamic>;
      final c24 = (cuts['2|4'] as num).toDouble(), x46 = (cuts['4|6'] as num?)?.toDouble(), c46 = x46 != null && x46 > c24 ? x46 : c24, cnt = ratio! < c24 ? 2 : (ratio < c46 ? 4 : 6);
      var show = _shows(m['status'], chosen.contains('madd'));
      if (cls == 'lazim') show = show && _shows((all['lazim'] as Map<String, dynamic>?)?['status'], chosen.contains('lazim'));
      count[set] = cnt;
      flagged[set] = show && !scoring!.contains(cnt);
    }
    madd.add(MaddItem(i, cls, scoring!, aared, ratio, count, flagged));
  }
  // qalqalah: the burst after a qalqalah letter with no vowel after it
  final qal = <Held>[], hQ = heads['attr_qalqalah'], q = cx['qalqalah'] as Map<String, dynamic>?;
  if (hQ != null && q != null) {
    for (var i = 0; i < n; i++) {
      if (!const [3, 6, 9, 17, 22].contains(p[i]) || (i + 1 < n && _isVowel(p[i + 1]))) continue;
      final e = spans[i][2], from = e + 2, to = math.min(hQ.frames, e + 14);
      double? pb;
      if (from < hQ.frames) {
        var sum = 0.0;
        for (var f = from; f < to; f++) {
          sum += hQ.values[f * hQ.classes + 1] + hQ.values[f * hQ.classes + 2];
        }
        pb = sum / (to - from);
      }
      qal.add(
        Held(i, pb, {for (final set in lenSets) set: pb != null && _shows(q['status'], chosen.contains('qalqalah')) && pb < (((q['preset_tau'] as Map<String, dynamic>?)?[set] ?? q['tau']) as num)}),
      );
    }
  }
  // gemination: a geminate letter held
  final gem = <Held>[], hG = heads['gem'], g = cx['gemination'] as Map<String, dynamic>?;
  if (hG != null && g != null) {
    for (final i in geminate) {
      final from = spans[i][1], to = math.max(spans[i][2], from + 1);
      var sum = 0.0;
      for (var f = from; f < to; f++) {
        sum += hG.values[f * hG.classes + 1];
      }
      final ph = sum / (to - from);
      gem.add(Held(i, ph, {for (final set in lenSets) set: _shows(g['status'], chosen.contains('gemination')) && ph < (((g['preset_tau'] as Map<String, dynamic>?)?[set] ?? g['tau']) as num)}));
    }
  }
  return EngineResult(path: p, pathWord: pw, sites: sites, words: wordReads, spans: spans, shortVowelMedian: med, madd: madd, qalqalah: qal, gemination: gem, ll: (logProbs: la.ll, inter1: lb.ll));
}
