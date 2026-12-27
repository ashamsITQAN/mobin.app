// Following a recitation: where in the mushaf the reader is, from what the model heard.
//
// This is the web app's own following (public/index.html: folIndex, folLocate, folTrack … folReveal, takeEnd,
// folCut), function for function and number for number, so that both follow the same recitation to the same word;
// test/follow_test.dart holds the two to that, on streams the web's own code was run on (tool/follow_cases.mjs).
//
// It only follows: it finds the place, shows the words as they are read and tells the reader where they are. It
// judges nothing and never marks a word right or wrong (that is the engine's, after a take: engine.dart).
//
// The distances are kept in single precision (Float32List), as the web keeps them in Float32Array: a cost such as
// 0.4 added again and again rounds the same way in both.
import 'dart:math' as math;
import 'dart:typed_data';

import '../data/ayat.dart';
import '../ui/colors.dart' show ar;

/// The expected units of one ayah, as the SDK's reference gives them: [units] with the word bar between words,
/// [words] the spoken word of each unit, and [wordCount] spoken words.
class AyahUnits {
  const AyahUnits(this.units, this.words, this.wordCount);
  final List<int> units, words;
  final int wordCount;
}

/// A stretch of the mushaf's units: from [from] to before [pos].
class Hit {
  const Hit(this.from, this.pos);
  final int from, pos;
}

/// One take: the audio from a start to a stop, given to the model as one.
class Take {
  Take(this.startPos, this.context);
  int? startPos, endPos, low;
  final String context;
  bool away = false, extra = false, back = false, judge = false, ended = false;
}

/// The reading has left the place it was followed at.
class Away {
  Away(this.cut, {this.shown = false});
  int cut;
  Hit? hit, cand;
  bool shown, hold = false;
  int? heldAt;
}

/// The start of a surah the place has reached: is the basmala being said?
class SurahEdge {
  SurahEdge(this.pos, this.take, this.h);
  int pos, h;
  Take? take;
  bool said = false, no = false;
  int? skip;
}

/// What opens a sitting and says nothing of the place: the isti'adha and the basmala.
class Opening {
  int? ist, bsm;
  bool done = false, said = false;
  Take? take;
}

/// On the first page, a place taken from the basmala alone: al-Fatiha, or another surah it opens?
/// [cut]: where it began in what was heard in [take]; [end]: where it ended; [rest]: how much was heard after it;
/// [run]: the take in which what came after it began to be followed as al-Fatiha.
class OpeningFatiha {
  OpeningFatiha(this.take, this.cut, this.end);
  final Take? take;
  final int cut, end;
  int rest = 0;
  bool runs = false;
  Take? run;
}

class _Mark {
  _Mark(this.take, this.h, this.pos);
  final Take? take;
  final int h;
  final int? pos;
}

class _Kept {
  _Kept(this.take, this.seen, this.g, this.pos, this.from, this.now, this.done, this.skipW);
  final Take? take;
  final int seen, g;
  final int? pos, from;
  final String now;
  final Map<String, List<int>> done;
  final Set<String> skipW;
}

/// What the following asks of the screen it runs under.
abstract class FollowHost {
  /// The page the mushaf is open at, and the pages in sight.
  int get page;
  List<int> get pages;

  /// Is the word (s:a:w) drawn on a page in sight?
  bool inSight(String word);

  /// The first word of the line [up] lines above the line of [word], on the pages in sight (the first line with
  /// words from there down to the word's own); null when the word is not in sight.
  String? lineStart(String word, int up);

  String surahName(int surah);

  /// The line of the recitation bar.
  void say(String text);

  /// The words shown have changed; [move]: bring the word reached into sight, turning the page if it must.
  void paint(bool move);

  /// The bar's alert or its «انتقل» button has changed.
  void bar();

  /// The alert a reader feels (the web's vibration).
  void shake();

  /// Show these words for [ms] milliseconds, then hide them again.
  void hint(List<String> words, int ms);

  /// A clock in milliseconds.
  double get now;

  /// The ayat of one surah read in a take, for the SDK's count.
  void recited(int surah, int from, int to);
}

double _cost(int x, int y) => x == y ? 0 : (x > 30 && y > 30 && (x - y).abs() == 3 ? 0.4 : 1); // a short vowel for its long one is a near match
double _min3(double a, double b, double c) => a < b ? (a < c ? a : c) : (b < c ? b : c);
List<int> _from(List<int> l, int i) => l.sublist(math.min(math.max(i, 0), l.length));
List<int> _last(List<int> l, int k) => l.sublist(math.max(0, l.length - k));

const _wait = -1;

class Follow {
  Follow(this.host);
  final FollowHost host;
  static const k6 = 6;

  // the reader's choices (the web's imam, tsStrict, tsHide, tsHint, tsFb)
  bool imam = false, strict = false, hide = false, hints = true, feedback = true;
  bool on = false;

  // the index
  Uint8List U = Uint8List(0), uw = Uint8List(0);
  Uint16List ug = Uint16List(0);
  Int32List start = Int32List(1);
  int n = 0, blank = 0, wordBar = 1;
  Map<int, List<int>> idx = const {};
  List<AyahRow> rows = const [];
  final Map<String, int> ix = {};
  Uint8List ist = Uint8List(0), takbir = Uint8List(0);
  bool get indexed => rows.isNotEmpty;

  // the place
  int? pos, from, heardFrom, alignFrom, g1, g2, hintPos;
  int seen = 0, cut = 0, bad = 0, walked = 0, notes = 0, hinted = 0, judged = 0;
  String now = '';
  Map<String, List<int>> done = {};
  Set<String> skipW = {}, full = {};
  Set<int> gs = {};
  List<List<int>> skips = [];
  List<int>? miss;
  Away? away;
  SurahEdge? edge;
  Opening? open;
  OpeningFatiha? fat;
  List<int>? _hamd;
  Take? take;
  double? hintAt;
  bool awayBar = false, jumpHidden = true;
  List<_Mark> _marks = [];
  ({Take? take, int h, int pos})? _back;
  ({Take? take, int h})? _rsAt;
  ({Take? take, int end})? _tk;
  List<_Kept> _hist = [];
  _Kept? _tbHold;

  /// The place is held after a takbir until the imam reads on.
  bool get tbHold => _tbHold != null;

  String _key(int g) => '${rows[g].surah}:${rows[g].ayah}';
  String name(int g) => '${host.surahName(rows[g].surah)}، الآية ${ar(rows[g].ayah)}';
  void _fSay(String t) {
    if (!imam) host.say(t); // what the following says to a reader: nothing of it to the imam in his prayer
  }

  bool _sameWord(int a, int b) => ug[a] == ug[b] && uw[a] == uw[b];

  /// The whole mushaf as one run of the model's sound units, with the ayah and the word of each unit, and a table
  /// of every run of six units for finding a place quickly.
  void index(List<AyahRow> rows, List<AyahUnits> got, {required int blank, required int wordBar}) {
    var total = 0;
    for (final u in got) {
      total += u.units.length;
    }
    final U = Uint8List(total), ug = Uint16List(total), uw = Uint8List(total), start = Int32List(rows.length + 1);
    var n = 0;
    for (var g = 0; g < got.length; g++) {
      final u = got[g];
      start[g] = n;
      final extra = math.max(0, u.wordCount - rows[g].words.length); // opening letters are several spoken words but one written word
      for (var k = 0; k < u.units.length; k++) {
        final id = u.units[k];
        if (id == wordBar) continue;
        U[n] = id;
        ug[n] = g;
        uw[n] = math.max(0, u.words[k] - extra);
        n += 1;
      }
    }
    start[rows.length] = n;
    final idx = <int, List<int>>{};
    for (var p = 0; p + k6 <= n; p++) {
      var key = 0;
      for (var k = 0; k < k6; k++) {
        key = key * 38 + U[p + k];
      }
      (idx[key] ??= []).add(p);
    }
    this
      ..U = U
      ..ug = ug
      ..uw = uw
      ..start = start
      ..n = n
      ..idx = idx
      ..rows = rows
      ..blank = blank
      ..wordBar = wordBar;
    _hamd = null;
    ix.clear();
    for (var g = 0; g < rows.length; g++) {
      ix.putIfAbsent(rows[g].key, () => g);
    }
    // the isti'adha is not an ayah: its sounds are put together from words of the mushaf that hold them (113:1 and
    // the end of 16:98); the takbir of the prayer the same way: «ٱللَّهُ» (112:2, its first word) and «أَكْبَرُ» (29:45, word 17)
    List<int> wordU(int s, int a, int w1, int w2) {
      final g = ix['$s:$a'], o = <int>[];
      if (g == null) return o;
      for (var p = start[g]; p < start[g + 1]; p++) {
        if (uw[p] >= w1 - 1 && uw[p] <= w2 - 1) o.add(U[p]);
      }
      return o;
    }

    ist = Uint8List.fromList([...wordU(113, 1, 2, 2), ...wordU(16, 98, 5, 8)]);
    takbir = Uint8List.fromList([...wordU(112, 2, 1, 1), ...wordU(29, 45, 17, 17)]);
  }

  /// A sitting begins (the web's folStart: nothing shown yet).
  void begin() {
    on = true;
    done = {};
    skipW = {};
    full = {};
    gs = {};
    now = '';
    g1 = g2 = null;
  }

  /// The microphone opens (the web's folTake: the place is looked for afresh).
  void sitting() {
    pos = null;
    seen = 0;
    cut = 0;
    bad = 0;
    walked = 0;
    away = null;
    notes = 0;
    judged = 0;
    full = {};
    gs = {};
    take = null;
    open = Opening();
    edge = null;
    fat = null;
    hinted = 0;
    awayBar = false;
    jumpHidden = true;
    host.bar();
  }

  /// «ابدأ التلاوة» pressed again after a sitting ended: what was shown is cleared.
  void again() {
    done = {};
    skipW = {};
    now = '';
    g1 = g2 = null;
    host.paint(false);
  }

  /// A new take begins at the place reached.
  Take newTake(String context) {
    seen = 0;
    cut = 0;
    return take = Take(pos, context);
  }

  /// The sitting is over.
  void stop() {
    on = false;
    setImam(false);
    away = null;
    awayBar = false;
    host.bar();
  }

  /// «فاتح», the imam's guide: the place is kept through the takbir, the bowing and al-Fatiha, with no word said.
  bool? _imamHide;

  /// The reader changed «إخفاء الآيات» while the imam's guide is on: it is kept for when the guide is put away.
  set keptHide(bool v) => _imamHide = v;
  void setImam(bool v) {
    if (v == imam) return;
    imam = v;
    if (v) {
      _imamHide = hide;
      hide = false;
    } else if (_imamHide != null) {
      hide = _imamHide!;
      _imamHide = null;
    }
    _hist = [];
    _tk = null;
    if (v) {
      awayBar = false;
      jumpHidden = true;
      away?.shown = true;
      host.say('فاتح: أظلّل ما تقرؤه، فإن تردّدت رأيت موضعك والكلمة التالية. وأبقى على موضعك في التكبير والركوع والسجود والفاتحة. أنهِ الجلسة بعد الصلاة.');
    } else if (on) {
      host.say(pos != null ? 'أتابعك. تظهر الكلمات كلما قرأتها.' : '');
    }
    host.bar();
  }

  /// Where is this being read? The last heard units vote, six at a time, for the places of the mushaf that hold the
  /// same run.
  Hit? locate(List<int> H, bool force) {
    final L = math.min(H.length, 36), off = H.length - L, votes = <int, int>{};
    if (L < 12) return null;
    for (var i = 0; i + k6 <= L; i++) {
      var key = 0;
      for (var k = 0; k < k6; k++) {
        key = key * 38 + H[off + i + k];
      }
      final list = idx[key];
      if (list == null || list.length > 600) continue;
      for (final p in list) {
        votes[p - i] = (votes[p - i] ?? 0) + 1;
      }
    }
    final cands = <List<int>>[];
    int v(int d) => votes[d] ?? 0;
    votes.forEach((d, c) {
      final sc = c + v(d - 1) + v(d + 1) + v(d - 2) + v(d + 2);
      if (sc >= 5 && c >= v(d - 1) && c >= v(d + 1)) cands.add([d, sc]);
    });
    double top(Iterable<List<int>> l) => l.fold(double.negativeInfinity, (m, c) => math.max(m, c[1].toDouble()));
    // The imam reads al-Fatiha in every rak'ah: it marks a new rak'ah and is never the place being read. Its phrases
    // are found in other surahs too, so while al-Fatiha itself is among the places found, nowhere is taken.
    if (imam) {
      final top0 = top(cands);
      if (cands.any((c) => c[0] < start[7] && c[1] >= top0 * 0.6)) return null;
      cands.removeWhere((c) => c[0] < start[7]);
    }
    if (cands.isEmpty) return null;
    // The basmala is the first ayah of al-Fatiha and opens every other surah too (Ahmad, 24 Dec 2026): heard, it does
    // not say by itself that al-Fatiha is read. What is heard after it does: only that is looked for, unless it goes
    // on as al-Fatiha.
    if (!imam) {
      List<int>? f;
      for (final c in cands) {
        if (c[0] < start[1] && (f == null || c[1] > f[1])) f = c;
      }
      if (f != null) {
        final rest = _from(H, off + math.max(0, start[1] - f[0]));
        if (isFatiha(rest) < 0 && !(host.page == 1 && pos == null && rest.length < 8)) return locate(rest, force);
      }
    }
    final best = top(cands),
        tops = [
          for (final c in cands)
            if (c[1] >= best * 0.8) c,
        ];
    // the same words occur in many places: wait for more of the reading, then take the place nearest the open page
    final shown = [...host.pages, host.page], p1 = shown.reduce(math.min), p2 = shown.reduce(math.max);
    final i1 = rows.indexWhere((r) => r.page >= p1), i2 = rows.indexWhere((r) => r.page > p2), lo = start[math.max(0, i1)], hi = i2 < 0 ? n : start[i2];
    // The reading is expected on the open pages: a place there is taken at once, even when another place matches
    // somewhat better. A place elsewhere is taken only once the reader has gone on long enough for it to be clear.
    var here = [
      for (final c in cands)
        if (c[0] + L > lo && c[0] < hi && c[1] >= best * (H.length >= 44 ? 0.8 : 0.5)) c,
    ];
    if (here.isNotEmpty) {
      final hb = top(here);
      here = [
        for (final c in here)
          if (c[1] >= hb * 0.8) c,
      ];
    }
    final far = tops.any((c) => (c[0] - tops[0][0]).abs() > 40);
    if (here.isEmpty && !force && (H.length < 30 || (far && H.length < 44))) return null;
    final pick = here.isNotEmpty ? here : tops;
    var d = pick[0][0], near = (d - lo).abs(); // (the nearest, and of equals the first: a stable sort's first)
    for (final c in pick) {
      if ((c[0] - lo).abs() < near) {
        d = c[0];
        near = (d - lo).abs();
      }
    }
    return Hit(math.max(0, d), math.min(n, d + L));
  }

  /// What was heard after a basmala: does it go on as al-Fatiha, «الحمد لله رب العالمين»? 1 it does, -1 it does not,
  /// 0 it may: four other surahs open with «الحمد لله» too, and what was heard so far reads as well as one of them.
  int isFatiha(List<int> S) {
    final s1 = start[1], Q = S.sublist(0, math.min(S.length, 36)), L = Q.length;
    if (L < 5) return -1;
    final c = lay(Q, s1).$1;
    if (c / L > 0.35) return -1;
    final like = _hamd ??= [
      for (var g = 1; g < rows.length; g++)
        if (rows[g].ayah == 1 && start[g] + 8 <= n && Iterable<int>.generate(8).every((k) => U[start[g] + k] == U[s1 + k])) g,
    ];
    final o = like.fold(double.infinity, (double m, g) => math.min(m, lay(Q, start[g]).$1));
    return c + 2 <= o
        ? 1
        : o + 2 <= c
        ? -1
        : 0;
  }

  /// On the first page the basmala is shown as it is read, as the first ayah of al-Fatiha, but the place is not settled
  /// by it ([fat]): the reader may be opening another surah with it. What comes after it is held until it reads as
  /// al-Fatiha (it is followed then as always, all of it) or as another place, which is gone to.
  /// -1: the chunk is done with; n > 0: the last n units are to be followed; 0: as always.
  int _fatiha(List<int> H, bool isFinal) {
    final F = fat!;
    if (imam || pos == null || away != null || pos! > start[2] || (F.runs && !identical(F.run, take))) {
      fat = null;
      return 0;
    }
    var at = 0; // (in a take begun after it, all that is heard comes after it)
    if (identical(F.take, take)) {
      final b = basmala(_from(H, F.cut));
      if (b == _wait) return 0;
      at = b > 0 ? F.cut + b : F.end;
    }
    final rest = _from(H, at);
    F.rest = rest.length;
    if (rest.isEmpty) return 0;
    final si = isFatiha(rest), runs = F.runs;
    if (si >= 0) {
      if (si > 0) fat = null;
      F
        ..runs = true
        ..run = take;
      return runs ? 0 : rest.length;
    }
    if (pos! < start[1] && !strict) {
      pos = start[1]; // the basmala itself was said whole
      reveal();
    }
    if (rest.length < 8) return -1;
    var hit = locate(rest, isFinal);
    if (hit != null && hit.from >= start[2] && hit.pos <= start[7]) {
      fat = null;
      return runs ? 0 : rest.length;
    }
    if (hit != null && hit.from < start[2]) hit = null;
    if (hit == null && rest.length < 60) return -1;
    fat = null;
    // another surah (or nothing found yet: it is looked for afresh): nothing of al-Fatiha was read
    for (var g = 0; g < 2; g++) {
      done.remove(_key(g));
      full.remove(_key(g));
      gs.remove(g);
    }
    g1 = g2 = null;
    now = '';
    bad = 0;
    walked = 0;
    final tk = take;
    if (tk != null) {
      tk.startPos = null;
      if (at > 0) tk.extra = true;
    }
    if (hit == null) {
      pos = null;
      cut = at;
      host.paint(false);
      return -1;
    }
    pos = hit.pos;
    from = hit.from;
    final s0 = start[ug[hit.from]];
    if (hit.from - s0 <= 2) {
      if (at == 0) tk?.startPos = s0;
      if (!strict) from = s0;
    }
    reveal();
    return -1;
  }

  /// Follow on from a known place: the latest heard units are laid along the text around it, allowing for sounds
  /// the model missed, added or heard differently; where they end is the new place.
  bool track(List<int> H, int fresh, List<int>? tail, [double limit = 0.42]) {
    // (the text looked at goes back to the start of the ayah before the one being read, so that a reader who goes
    //  back to repeat it is followed there; no further)
    final p = pos!, a = math.max(0, floor()), T = tail ?? _last(H, math.min(28, math.max(10, p - a + fresh + 4))), b = math.min(n, p + 52), m = b - a, N = T.length;
    final D = [Float32List(m + 1)];
    for (var i = 1; i <= N; i++) {
      final prev = D[i - 1], row = Float32List(m + 1), x = T[i - 1];
      row[0] = i.toDouble();
      for (var j = 1; j <= m; j++) {
        row[j] = _min3(prev[j - 1] + _cost(x, U[a + j - 1]), prev[j] + 1, row[j - 1] + 1);
      }
      D.add(row);
    }
    final last = D[N], want = p + fresh - a;
    var bj = 0, bc = double.infinity;
    for (var j = 1; j <= m; j++) {
      if (last[j] < bc - 1e-6 || ((last[j] - bc).abs() < 1e-6 && (j - want).abs() < (bj - want).abs())) {
        bc = last[j];
        bj = j;
      }
    }
    if (bc / N > limit) return false;
    // Where in the text the newest sounds begin: walk the best alignment back to the row before them. Text passed
    // over between the place reached before and that point was not heard (a skip), and is never shown as read.
    var i = N, j = bj;
    final r0 = math.max(0, N - math.min(fresh, N));
    while (i > r0) {
      if (j > 0 && (D[i - 1][j - 1] + _cost(T[i - 1], U[a + j - 1]) - D[i][j]).abs() < 1e-4) {
        i--;
        j--;
      } else if ((D[i - 1][j] + 1 - D[i][j]).abs() < 1e-4) {
        i--;
      } else if (j > 0) {
        j--;
      } else {
        i--;
      }
    }
    heardFrom = a + j;
    pos = a + bj;
    // Strict recitation: each word the alignment passes over, whole, with less than half of its sounds heard as
    // they are written. The usual following lets one or two such words pass as sounds the model missed; strict
    // recitation holds the place at the first of them (strictHold), one word being enough.
    miss = null;
    if (strict && !imam) {
      final ok = Uint8List(bj + 1);
      var x = N, y = bj;
      while (x > 0 && y > 0) {
        final c = _cost(T[x - 1], U[a + y - 1]);
        if ((D[x - 1][y - 1] + c - D[x][y]).abs() < 1e-4) {
          if (c < 1) ok[y] = 1;
          x--;
          y--;
        } else if ((D[x - 1][y] + 1 - D[x][y]).abs() < 1e-4) {
          x--;
        } else {
          y--;
        }
      }
      final end = a + bj, found = <int>[];
      alignFrom = a + y; // (where what was laid begins in the text)
      for (var u = a + y; u < end; u++) {
        if (u > 0 && _sameWord(u, u - 1)) continue; // words begin only (and whole in what was laid)
        var e = u, got = 0;
        while (e < n && _sameWord(e, u)) {
          if (e < end) got += ok[e - a + 1];
          e++;
        }
        if (e <= end && got < (e - u) / 2) found.add(u);
      }
      miss = found;
    }
    return true;
  }

  /// Is unit u in the ayah being read or the two after it, in the same surah?
  bool ahead(int u) {
    final g0 = ug[math.min(n - 1, pos!)], g = ug[u];
    return g >= g0 && g <= g0 + 2 && rows[g].surah == rows[g0].surah;
  }

  /// Back on the text further on: align what was heard since the reading left its place and look for a stretch of
  /// text with nothing heard in it, a phrase passed over inside the ayah. What was heard before it is shown, the
  /// stretch is not, and the reader is told.
  bool gapSkip(List<int> T, int p0, int end) {
    final a = math.max(0, p0 - 30), m = end - a, N = T.length;
    if (m <= 0 || N < 6) return false;
    final D = [Float32List(m + 1)];
    for (var i = 1; i <= N; i++) {
      final prev = D[i - 1], row = Float32List(m + 1);
      row[0] = i.toDouble();
      for (var j = 1; j <= m; j++) {
        row[j] = _min3(prev[j - 1] + _cost(T[i - 1], U[a + j - 1]), prev[j] + 1, row[j - 1] + 1);
      }
      D.add(row);
    }
    var i = N, j = m, run = 0;
    ({int n, int from, int to})? best;
    while (i > 0 && j > 0) {
      if ((D[i - 1][j - 1] + _cost(T[i - 1], U[a + j - 1]) - D[i][j]).abs() < 1e-4) {
        i--;
        j--;
        run = 0;
      } else if ((D[i - 1][j] + 1 - D[i][j]).abs() < 1e-4) {
        i--;
        run = 0;
      } else {
        j--;
        run++;
        if (best == null || run > best.n) best = (n: run, from: a + j, to: a + j + run);
      }
    }
    if (best == null || best.from < p0 - 2) return false;
    final keep = from!;
    pos = math.max(best.from, keep);
    from = math.min(keep, pos!);
    reveal(); // what was heard before the stretch
    heardFrom = best.to;
    skipped(best.from);
    // (a stretch too short to be a skip leaves `from` where it was: the caller shows it as read)
    pos = end;
    return true;
  }

  bool _shown(int g, int w) {
    final r = done[_key(g)];
    return r != null && w >= r[0] && w <= r[1];
  }

  /// The ayah being read comes first: reading that goes on in a later ayah while words of this one were not heard
  /// (three words or more, or a whole ayah) is not followed there: the place stays, and the reader is prompted.
  bool cross(int? p0, int? q) {
    if (imam || p0 == null || q == null || q <= p0 || p0 >= n) return false; // (the imam is followed wherever he reads on)
    if (!strict && ug[math.min(n - 1, q)] == ug[p0]) return false; // (strict recitation holds inside the ayah too)
    final ws = [
      for (final x in wordsIn(p0, q))
        if (!_shown(x.g, x.w)) x,
    ];
    bool whole(int g) => !done.containsKey(_key(g)) && ws.where((x) => x.g == g).length >= rows[g].words.length;
    return ws.length >= (strict ? 1 : 3) || ws.any((x) => whole(x.g));
  }

  /// Strict recitation: what is read on past a word not heard is not followed there. The words before it are shown,
  /// the place stays at it, and the reader is told to read it.
  bool strictHold(List<int> H, int? p0) {
    final ms = miss;
    if (!strict || imam || p0 == null || ms == null || ms.isEmpty) return false;
    var w0 = math.min(p0, n - 1);
    while (w0 > 0 && _sameWord(w0 - 1, w0)) {
      w0 -= 1; // (from the start of the word the place was in: it may have stopped inside one)
    }
    int? u;
    for (final x in ms) {
      if (x < w0) continue;
      if (!_shown(ug[x], uw[x] + 1)) {
        u = x;
        break;
      }
    }
    if (u == null) return false;
    final other = pos!;
    pos = u;
    bad = 0;
    if (u > from!) reveal();
    hold(H, other);
    return true;
  }

  /// Held at the place: the reader is told where they are to go on from, and its next words are shown for a moment.
  void hold(List<int> H, int other) {
    final aw = away ??= Away(H.length);
    aw.hold = true;
    take?.away = true;
    final g0 = ug[math.min(n - 1, pos!)], gB = ug[math.max(0, math.min(n, other) - 1)];
    if (aw.heldAt == gB) return;
    aw.heldAt = gB; // said once for each ayah read ahead
    offPlace(Hit(other, other));
    hintPos = pos;
    hint(true);
    if (strict) {
      _fSay(gB == g0 ? 'تجاوزت كلمة لم أسمعها في ${name(g0)}. ارجع إليها واقرأها، ثم أكمل.' : 'لم تُكمل ${name(g0)} بعد؛ ما تقرؤه الآن من الآية ${ar(rows[gB].ayah)}. ارجع إلى موضعك وأكمل.');
    } else {
      _fSay('لم تُكمل ${name(g0)} بعد؛ ما تقرؤه الآن من الآية ${ar(rows[gB].ayah)}. أكمل من موضعك، وانظر الكلمتين اللتين تظهران لحظة.');
    }
  }

  /// Whole words of the text in units [p, q): the words passed over with nothing heard in them.
  List<({int g, int w})> wordsIn(int p, int q) {
    final out = <({int g, int w})>[];
    for (var u = p; u < q; u++) {
      final first = u == 0 || !_sameWord(u - 1, u);
      if (!first || u < p) continue;
      var e = u;
      while (e + 1 < n && _sameWord(e + 1, u)) {
        e++;
      }
      if (e < q) out.add((g: ug[u], w: uw[u] + 1));
    }
    return out;
  }

  /// Words passed over: they stay unshown, the stretch shown starts again after them, and the reader is told which
  /// they were.
  void skipped(int p0) {
    final q = heardFrom;
    if (q == null || q <= p0) return;
    final ws = [
      for (final x in wordsIn(p0, q))
        if (!_shown(x.g, x.w)) x, // (a word already shown was heard)
    ];
    // A skip needs evidence: one or two words with nothing heard are most often sounds the model missed, and are
    // shown as read. Three words or more, or a whole ayah, are a skip.
    bool whole(int g) => !done.containsKey(_key(g)) && ws.where((x) => x.g == g).length >= rows[g].words.length;
    if (ws.length < 3 && !ws.any((x) => whole(x.g))) return;
    from = q;
    skips.add([p0, q]);
    for (final x in ws) {
      skipW.add('${_key(x.g)}:${x.w}'); // shown only once they are read
    }
    final byG = <int, List<int>>{};
    for (final x in ws) {
      (byG[x.g] ??= []).add(x.w);
    }
    final parts = [for (final e in byG.entries) !done.containsKey(_key(e.key)) ? 'الآية ${ar(rows[e.key].ayah)}' : '${ar(e.value.length)} من كلمات الآية ${ar(rows[e.key].ayah)}'];
    _fSay('لم أسمع ${parts.join(' و')}. ارجع إليها إن شئت، أو تابع.');
    notes += 1;
  }

  /// Between two surahs the reader says the basmala, which is not in the run of ayat. At the start of a surah the
  /// newly heard units are therefore laid against the basmala first: -1, they read as a basmala still being said;
  /// n > 0, it was said in full within the first n of them; 0, it is not a basmala.
  /// ([B]: another opening formula in its place; [lead]: how many stray sounds may come first.)
  int basmala(List<int> S, [List<int>? B, int? lead]) {
    B ??= Uint8List.sublistView(U, start[0], start[1]);
    final nb = B.length;
    if (S.length < 5) return _wait;
    var bestFull = false, bestWait = false, bestAt = 0;
    double bestC = 0;
    for (var off = 0; off <= math.min(lead ?? 8, S.length - 5); off++) {
      // a few last sounds of the surah just ended may come first
      final X = S.sublist(off, math.min(S.length, off + nb + 8)), N = X.length;
      var prev = Float32List(nb + 1), row = Float32List(nb + 1);
      for (var j = 0; j <= nb; j++) {
        prev[j] = j.toDouble();
      }
      int? fullAt;
      double fullC = 0;
      for (var i = 1; i <= N; i++) {
        row[0] = i.toDouble();
        final x = X[i - 1];
        for (var j = 1; j <= nb; j++) {
          row[j] = _min3(prev[j - 1] + _cost(x, B[j - 1]), prev[j] + 1, row[j - 1] + 1);
        }
        final t = prev;
        prev = row;
        row = t;
        if (i >= nb - 3 && prev[nb] / nb <= 0.3 && (fullAt == null || prev[nb] < fullC)) {
          fullAt = i;
          fullC = prev[nb];
        }
      }
      if (fullAt != null) {
        if (!bestFull || fullC < bestC) {
          bestFull = true;
          bestAt = off + fullAt;
          bestC = fullC;
        }
        continue;
      }
      if (N < nb + 2) {
        var c = double.infinity;
        for (var j = math.max(1, N - 4); j <= math.min(nb, N + 4); j++) {
          c = math.min(c, prev[j]);
        }
        if (c / N <= 0.34 && !bestFull) bestWait = true;
      }
    }
    return bestFull ? bestAt : (bestWait ? _wait : 0);
  }

  /// The start of the ayah before the one being read: the following never goes back past it by itself; and no more
  /// than two lines of the page above the line being read. (The imam's al-Fatiha is never gone back into.)
  int floor() {
    final p = pos;
    if (p == null) return 0;
    final g = ug[math.min(n - 1, p)], up = linesUp(2);
    var f = up >= 0 ? math.max(start[math.max(0, g - 1)], up) : start[math.max(0, g - 1)];
    if (imam) f = math.max(f, start[7]);
    return f;
  }

  /// The first unit of the line k lines above the line of the word last read, on the pages in sight; -1 when not
  /// known.
  int linesUp(int k) {
    if (now.isEmpty) return -1;
    final w = host.lineStart(now, k);
    return w == null ? -1 : unitOf(w);
  }

  /// The first unit of the word s:a:w.
  int unitOf(String key) {
    final i = key.lastIndexOf(':'), g = ix[key.substring(0, i)], w = int.parse(key.substring(i + 1));
    if (g == null) return -1;
    for (var p = start[g]; p < start[g + 1]; p++) {
      if (uw[p] >= w - 1) return p;
    }
    return start[g];
  }

  /// The start of a surah that the place has reached, or is within a few sounds of; -1 when there is none.
  int surahEdge() {
    final p = pos;
    if (p == null || p <= 0 || p >= n) return -1;
    final g = ug[p];
    if (p == start[g] && rows[g].ayah == 1) return p;
    return g + 1 < rows.length && rows[g + 1].ayah == 1 && start[g + 1] - p <= 6 ? start[g + 1] : -1;
  }

  /// The imam's takbir between the moves of the prayer is not Quran, but «الله» in it is like the word of an ayah
  /// near the place. Once the takbir has been heard whole, the place goes back to where it stood before it began,
  /// and is held there without a word until the reading goes on. 1: heard; -1: may be beginning; 0: no.
  int _takbir(List<int> H) {
    final B = takbir, nb = B.length;
    ({int b, double c, int end})? full;
    var wait = false;
    // (its first two sounds, the hamzat wasl, are not said when it is joined to the word before)
    for (var b = math.max(0, H.length - nb - 12); b <= H.length - 3; b++) {
      final m = math.min(H.length - b, nb + 6);
      var prev = Float32List(nb + 1), row = Float32List(nb + 1);
      for (var j = 0; j <= nb; j++) {
        prev[j] = math.max(0, j - 2).toDouble();
      }
      ({double c, int end})? best;
      for (var i = 1; i <= m; i++) {
        row[0] = i.toDouble();
        for (var j = 1; j <= nb; j++) {
          row[j] = _min3(prev[j - 1] + _cost(H[b + i - 1], B[j - 1]), prev[j] + 1, row[j - 1] + 1);
        }
        final t = prev;
        prev = row;
        row = t;
        if (i >= nb - 3 && (best == null || prev[nb] < best.c)) best = (c: prev[nb], end: b + i);
      }
      if (best != null && best.c / nb <= 0.3) {
        if (full == null || best.c <= full.c) full = (b: b, c: best.c, end: best.end);
      } else if (m < nb) {
        var c = double.infinity;
        for (var j = math.max(1, m - 3); j < math.min(nb, m + 3) + 1 && j <= nb; j++) {
          c = math.min(c, prev[j]);
        }
        if (c / m <= 0.34) wait = true;
      }
    }
    // what may still become a takbir is not followed into the next ayah yet
    if (full == null) return wait ? _wait : 0;
    final end = full.end, begin = full.b, t = _tk;
    if (t != null && identical(t.take, take) && end <= t.end + 2) return 0; // (that takbir was seen already)
    _tk = (take: take, end: end);
    if (pos == null) {
      cut = math.max(cut, end); // the opening takbir: the place is looked for after it
      return 1;
    }
    // (two units of slack: the takbir's first vowel may be the last vowel of the ayah before it)
    _Kept? h;
    for (final x in _hist.reversed) {
      if (!identical(x.take, take) || x.seen <= begin + 2) {
        h = x;
        break;
      }
    }
    if (h != null) {
      pos = h.pos;
      from = h.from;
      now = h.now;
      done = Map.of(h.done);
      skipW = Set.of(h.skipW);
      host.paint(false);
    }
    away = Away(H.length, shown: true);
    bad = 0;
    edge = null;
    take?.away = true;
    return 1;
  }

  /// A repeat: the units heard since the place was last reached are laid from the start of each word back to
  /// [floor], and from the place itself. When they read as the words from an earlier one on, and not as what
  /// follows the place, the reader has gone back to repeat: the place goes there.
  bool restart(List<int> H) {
    final marks = [
      for (final r in _marks)
        if (identical(r.take, take) && r.pos != null) r,
    ];
    if (marks.isEmpty) return false;
    final fl = floor();
    // a repeat in the units Q, heard after the place at: where it begins, its cost, and where it ends
    ({int k, double c, int e})? find(List<int> Q, int at) {
      final L = Q.length;
      if (L < 4 || L > 40) return null;
      // Q laid from unit k on (free end). lead: how many of the first sounds heard may belong to something else
      (double, int) lay(int k, int lead) {
        final m = math.min(n - k, L + 8);
        if (m <= 0) return (L.toDouble(), k);
        var prev = Float32List(m + 1), row = Float32List(m + 1);
        for (var j = 0; j <= m; j++) {
          prev[j] = math.max(0, j - 2).toDouble(); // (the first two sounds of the word may go unheard)
        }
        for (var i = 1; i <= L; i++) {
          row[0] = math.max(0, i - lead).toDouble();
          for (var j = 1; j <= m; j++) {
            row[j] = _min3(prev[j - 1] + _cost(Q[i - 1], U[k + j - 1]), prev[j] + 1, row[j - 1] + 1);
          }
          final t = prev;
          prev = row;
          row = t;
        }
        var bj = 0;
        for (var j = 1; j <= m; j++) {
          if (prev[j] < prev[bj]) bj = j;
        }
        return (prev[bj], k + bj);
      }

      for (final lead in L >= 8 ? const [0, 3] : const [0]) {
        if (lay(at, lead).$1 / (L - lead) < 0.5) return null; // it goes on from the place: not a repeat
        ({int k, double c, int e})? best;
        for (var k = fl; k < at - 2; k++) {
          if (k > 0 && _sameWord(k, k - 1)) continue; // words begin only
          final (c, e) = lay(k, lead);
          if (c / (L - lead) <= 0.25 && (best == null || c <= best.c)) best = (k: k, c: c, e: e); // (the nearest of equals)
        }
        if (best != null) return best;
      }
      return null;
    }

    final last = marks.last;
    var best = find(_from(H, last.h), last.pos!), fromH = last.h;
    if (best == null) return false;
    // The sounds come a few at a time, and the first ones of a repeat may have been taken as steps on: heard from
    // the places before those steps, the repeat is laid on more of what was heard, and the longest that still reads
    // as one is taken.
    for (var i = marks.length - 2; i >= 0; i--) {
      final b = find(_from(H, marks[i].h), marks[i].pos!);
      if (b == null) break;
      best = b;
      fromH = marks[i].h;
    }
    final p0 = pos;
    backFrom(p0, best!.e, H);
    pos = best.e;
    from = best.k;
    bad = 0;
    _marks = [_Mark(take, H.length, pos)];
    _rsAt = (take: take, h: fromH); // following goes on from what was heard from the repeat on
    final tk = take;
    if (tk != null) {
      tk.back = true;
      tk.low = tk.low == null ? best.k : math.min(tk.low!, best.k);
    }
    if (away != null) backOn();
    now = '';
    reveal();
    if (pos == p0) host.paint(false);
    return true;
  }

  /// A step back taken in error: a mistaken word can read like words a little before the place, and the place goes
  /// back there. The place it left is kept; when what is read next goes on from that place, it returns there.
  void backFrom(int? p0, int? p, List<int> H) {
    if (p0 != null && p != null && p < p0 - 6) _back = (take: take, h: H.length, pos: p0);
  }

  /// Q laid from unit k on, with a free end: its cost and the unit where it ends.
  (double, int) lay(List<int> Q, int k) {
    final L = Q.length, m = math.min(n - k, L + 8);
    if (m <= 0) return (L.toDouble(), k);
    var prev = Float32List(m + 1), row = Float32List(m + 1);
    for (var j = 0; j <= m; j++) {
      prev[j] = math.max(0, j - 2).toDouble(); // (the first two sounds may go unheard)
    }
    for (var i = 1; i <= L; i++) {
      row[0] = i.toDouble();
      for (var j = 1; j <= m; j++) {
        row[j] = _min3(prev[j - 1] + _cost(Q[i - 1], U[k + j - 1]), prev[j] + 1, row[j - 1] + 1);
      }
      final t = prev;
      prev = row;
      row = t;
    }
    var bj = 0;
    for (var j = 1; j <= m; j++) {
      if (prev[j] < prev[bj]) bj = j;
    }
    return (prev[bj], k + bj);
  }

  bool resume(List<int> H) {
    final B = _back;
    if (B == null || !identical(B.take, take) || pos == null) return false;
    final Q = _from(H, B.h), L = Q.length;
    if (L > 40 || pos! >= B.pos) {
      _back = null; // read on past it, or long enough to be a true repeat
      return false;
    }
    if (L < 6) return false;
    final (c, e) = lay(Q, B.pos);
    final (c2, _) = lay(Q, pos!);
    if (c / L > 0.25 || c2 / L < 0.5) return false; // not plainly the reading going on from the place it left
    _back = null;
    from = B.pos;
    pos = e;
    bad = 0;
    _rsAt = null;
    _marks = [_Mark(take, H.length, e)];
    if (away != null) backOn();
    now = '';
    reveal();
    host.paint(false);
    return true;
  }

  /// One chunk of the take: the ids of its tokens so far, how many of them are settled, and whether it is the last.
  void heard(List<int> tokens, int settled, bool isFinal) {
    final p0 = pos;
    _heard1(tokens, settled, isFinal);
    // (a takbir may be beginning: the place does not go back, nor on into the next ayah, yet)
    final th = _tbHold;
    _tbHold = null;
    if (th != null && pos != null && (pos! < th.pos! || ug[math.max(0, pos! - 1)] != th.g)) {
      pos = th.pos;
      from = th.from;
      now = th.now;
      done = th.done;
      skipW = th.skipW;
      host.paint(false);
    }
    // the last places reached, and where the units heard after each begin (for a repeat)
    final mk = _marks, lm = mk.isEmpty ? null : mk.last;
    if (lm == null || !identical(lm.take, take)) {
      _marks = [_Mark(take, pos != p0 ? seen : 0, pos)];
    } else if (pos != p0) {
      mk.add(_Mark(take, seen, pos));
      if (mk.length > 8) mk.removeAt(0);
    }
    // the imam: the place as it stood after each chunk, to go back to when a takbir turns out to have moved it
    if (imam && pos != null) {
      final l = _hist.isEmpty ? null : _hist.last;
      if (l == null || !identical(l.take, take) || l.seen != seen) {
        _hist.add(_Kept(take, seen, 0, pos, from, now, Map.of(done), Set.of(skipW)));
        if (_hist.length > 80) _hist.removeAt(0);
      }
    }
  }

  void _heard1(List<int> tokens, int settled, bool isFinal) {
    final H = <int>[];
    for (var i = 0; i < (isFinal ? tokens.length : math.min(settled, tokens.length)); i++) {
      final id = tokens[i];
      if (id != blank && id != wordBar && id < 37) H.add(id);
    }
    var fresh = H.length - seen;
    if (fresh <= 0) return;
    seen = H.length;
    if (fat != null) {
      final k = _fatiha(H, isFinal);
      if (k < 0) return;
      if (k > 0) fresh = k;
    }
    final tb = imam ? _takbir(H) : 0;
    if (tb == 1) return;
    _tbHold = tb == _wait && pos != null && pos! > 0 ? _Kept(take, seen, ug[pos! - 1], pos, from, now, Map.of(done), Set.of(skipW)) : null;
    // (not a repeat: what may be a takbir beginning, nor what the imam says after one before he reads on)
    if (pos != null && tb != _wait && !imam && resume(H)) return;
    if (pos != null && tb != _wait && !(imam && away != null) && restart(H)) return;
    if (pos == null) {
      // A sitting opens with the isti'adha and the basmala, which say nothing of where the reading is: they are
      // let pass, and the place is looked for only in what is read after them.
      final o = open;
      if (o != null && !o.done) {
        for (final step in const ['ist', 'bsm']) {
          if ((step == 'ist' ? o.ist : o.bsm) != null) continue;
          if (step == 'bsm' && host.page == 1) {
            o.bsm = 0; // on the first page the basmala is the first ayah of al-Fatiha
            continue;
          }
          final r = basmala(_from(H, cut), step == 'ist' ? ist : null, 3);
          if (r == _wait) {
            if (isFinal) continue;
            return;
          }
          if (step == 'ist') {
            o.ist = r;
          } else {
            o.bsm = r;
          }
          if (r > 0) {
            cut += r;
            o.said = true;
            o.take = take;
            take?.extra = true;
            _fSay('أكمل القراءة… أتابعك من أول ما تقرؤه بعد الاستعاذة والبسملة.');
          }
        }
        if (o.ist != null && o.bsm != null) o.done = true;
      }
      final hit = locate(_from(H, cut), isFinal);
      if (hit == null) return;
      // the basmala opens every surah: away from the first page it does not say where the reading is
      if (ug[hit.pos - 1] == 0 && host.page != 1) {
        cut = H.length;
        return;
      }
      pos = hit.pos;
      from = hit.from;
      bad = 0;
      final tk = take;
      if (tk != null && tk.startPos == null && cut == 0) {
        final s0 = start[ug[hit.from]];
        if (hit.from - s0 <= 2) {
          tk.startPos = s0; // the take began with this ayah
          if (!strict) from = s0;
        }
      }
      // (al-Fatiha's place taken from the basmala alone is not settled yet: _fatiha)
      if (!imam && hit.from < start[1] && host.page == 1) {
        final int end = math.max(0, H.length - math.max(0, hit.pos - start[1])), si = isFatiha(_from(H, end));
        if (si < 1) {
          fat = OpeningFatiha(take, cut, end)
            ..rest = H.length - end
            ..runs = si == 0
            ..run = si == 0 ? take : null;
        }
        if (si < 0) pos = math.min(pos!, start[1]);
      }
      reveal();
      return;
    } else if (away != null) {
      // The reading left the place it was following. The place is kept: the reader is told which other place the
      // reading matches and chooses whether to go there. Reading on from the kept place takes the following up again.
      final aw = away!, since = _from(H, aw.cut), back = _last(since, 28), p0 = pos!;
      if (back.length >= 9 && track(H, fresh, back, 0.3)) {
        // (held in strict recitation, the words read again from the place are in what was laid, not only in its newest sounds)
        if (cross(p0, strict && alignFrom != null ? alignFrom : heardFrom)) {
          final other = pos!;
          pos = p0;
          hold(H, other);
          return;
        }
        if (strictHold(H, p0)) return;
        backFrom(p0, pos, H);
        if (pos! < p0 && heardFrom! < from!) from = heardFrom;
        backOn();
        bad = 0;
      } else {
        final hit = locate(since, isFinal), tk = take;
        // the same passage: a little further on, or back as far as floor
        if (hit != null && hit.pos < p0 && tk != null) tk.back = true;
        // further on, in the next ayat: held at the place, once it is clear the reading is there
        if (hit != null && hit.from > p0 && (ahead(hit.from) || hit.pos < p0 + 70) && cross(p0, hit.from)) {
          if (since.length >= 20 || isFinal) hold(H, hit.pos);
          return;
        }
        // back no further than floor: reading from earlier than that is not followed there
        if (hit != null && hit.pos < p0 + 70 && hit.from >= floor()) {
          pos = hit.pos;
          from = hit.from;
          backOn();
          bad = 0;
          if (hit.pos > p0 && !strict) {
            gapSkip(since, p0, hit.pos);
          } else if (tk != null) {
            tk.low = tk.low == null ? hit.from : math.min(tk.low!, hit.from);
          }
        } else if (hit != null && hit.pos > p0 - 500 && hit.pos < p0 + 70) {
          return;
        }
        // The imam cannot tap «go there»: a place elsewhere is taken once a second finding goes on from the first
        else if (imam) {
          final c = aw.cand;
          if (hit != null && ug[hit.pos - 1] != 0) {
            if (c != null && hit.from >= c.pos - 2 && hit.from - c.pos < 120) {
              pos = hit.pos;
              from = hit.from;
              backOn();
              bad = 0;
              reveal();
            } else if (c == null || hit.from < c.from || hit.from >= c.pos + 120) {
              aw.cand = hit; // (one that overlaps the first goes on with it)
            }
          }
          return;
        } else {
          if (hit != null && ug[hit.pos - 1] != 0 && (aw.hit == null || ug[aw.hit!.pos - 1] != ug[hit.pos - 1])) {
            offPlace(hit);
          } else if (!aw.shown && since.length >= 24) {
            offPlace();
          }
          return;
        }
      }
      reveal();
      return;
    } else {
      // at the start of a surah: is this the basmala being said?
      final eb = surahEdge();
      if (eb >= 0) {
        if (edge == null || edge!.pos != eb) {
          edge = SurahEdge(eb, take, H.length - fresh);
        } else if (!identical(edge!.take, take)) {
          edge!
            ..take = take
            ..h = 0;
        }
        final e = edge!;
        if (!e.said && !e.no) {
          final r = basmala(_from(H, e.h));
          if (r == _wait) return;
          if (r > 0) {
            // (a take that holds a basmala is not looked over: the engine expects ayat only)
            e.said = true;
            e.skip = e.h + r;
            bad = 0;
            take?.extra = true;
            if (pos! < eb && !strict) {
              pos = eb; // the surah before it is taken as read to its end (not in strict recitation)
              reveal();
            }
          } else if (pos! < eb) {
            edge = null; // the end of the surah is still being read: look again after it
          } else {
            e.no = true;
          }
        }
      } else if (!(edge != null && edge!.said && identical(edge!.take, take) && (edge!.skip ?? -1 << 40) > H.length - 28)) {
        edge = null; // (kept while the basmala is still among the last units heard)
      }
      final e = edge, sk = e != null && e.said && identical(e.take, take) ? (e.skip ?? 0) : 0;
      List<int>? tail;
      if (sk > H.length - 28) {
        tail = _from(H, sk);
        if (tail.length < 5) return; // only what came after the basmala is followed
      }
      final rs = _rsAt, rh = rs != null && identical(rs.take, take) ? rs.h : -1; // and after a repeat, only what was heard from its start
      if (tail == null && rh > H.length - 28) tail = _from(H, rh);
      final p0 = pos!;
      if (track(H, tail != null ? math.min(fresh, tail.length) : fresh, tail)) {
        if (cross(p0, heardFrom)) {
          final other = pos!;
          pos = p0;
          bad = 0;
          hold(H, other);
          return;
        }
        if (strictHold(H, p0)) return;
        // a step back (to the ayah left unfinished, or to repeat): what is read from there is shown again as it is read
        backFrom(p0, pos, H);
        if (pos! < p0 && heardFrom! < from!) from = heardFrom;
        bad = 0;
        walked += fresh;
        final tk = take;
        if (pos! < p0 - 2 && tk != null) {
          tk.back = true;
          tk.low = tk.low == null ? pos : math.min(tk.low!, pos!);
        }
        skipped(p0);
        reveal();
        return;
      }
    }
    if ((bad += 1) >= 4) {
      if (walked < 24 && !(strict && done.isNotEmpty)) {
        pos = null; // hardly begun: find the place afresh (not in strict recitation once a word is shown)
        cut = math.max(0, H.length - 14);
        return;
      }
      // Off the place: the reader is told only once the evidence holds, not on the newest sounds alone; a return to
      // the place, a skip or a step back found in the meantime goes on with no alert.
      away = Away(math.max(0, H.length - 14));
      take?.away = true;
      return;
    }
    // (no prompt here: a reader who said something else is let correct themselves; the prompt comes after a pause)
  }

  /// The prompt: when the reader stops or goes astray with the ayat hidden, the next word is shown for a moment and
  /// hidden again, as a teacher would say it. The first prompt at a place shows one word; asked again there, or when
  /// the reading is held, two.
  void hint([bool two = false]) {
    final p = pos;
    if (!hints || !hide || strict || !on || p == null || p >= n) return; // (strict recitation shows no word before it is read)
    final t = host.now;
    if (!two && hintAt != null && t - hintAt! < 3500) return;
    final g = ug[p], w = uw[p] + 1, many = two || hintPos == p;
    hintPos = p;
    final words = [
      for (final x in many ? [w, w + 1] : [w])
        if (x <= rows[g].words.length && host.inSight('${_key(g)}:$x')) '${_key(g)}:$x',
    ];
    if (words.isEmpty) return;
    hintAt = t;
    hinted += 1;
    host.hint(words, many ? 2400 : 1800);
  }

  /// Back on the place (the web's folAway(null)).
  void backOn() {
    final was = away?.shown ?? false;
    away = null;
    awayBar = false;
    jumpHidden = true;
    host.bar();
    if (was) _fSay('أتابعك. تظهر الكلمات كلما قرأتها.');
  }

  /// Off the place; [hit]: the other place the reading matches, when it is known.
  void offPlace([Hit? hit]) {
    final tk = take;
    if (imam) {
      // the imam: the place is kept, with no word, mark or vibration
      if (away != null) {
        away!.shown = true;
        if (hit != null) away!.hit = hit;
      }
      tk?.away = true;
      return;
    }
    away?.shown = true;
    final here = name(ug[math.min(n - 1, pos!)]); // the ayah to go on from
    tk?.away = true;
    hint();
    if (!awayBar) {
      awayBar = true;
      notes += 1;
      host.shake();
    }
    if (hit != null) {
      away!.hit = hit;
      jumpHidden = strict; // (strict recitation: no going on past what is not read)
      host.bar();
      host.say('تنبيه: ما تقرؤه الآن يوافق موضعًا آخر (${name(ug[hit.pos - 1])}). موضعك الذي تكمل منه: $here.');
    } else {
      jumpHidden = true;
      host.bar();
      host.say('تنبيه: ما تقرؤه الآن لا يوافق موضعك ($here). أكمل من موضعك.');
    }
  }

  /// The words between where this stretch began and the place reached.
  void reveal() {
    final to = pos!, f = from!;
    if (to <= f) return;
    final last = to - 1, endsWord = to >= n || !_sameWord(to, last);
    for (var g = ug[f]; g <= ug[last]; g++) {
      final key = _key(g), lo = g == ug[f] ? uw[f] + 1 : 1, hi = g < ug[last] ? rows[g].words.length : uw[last] + (endsWord ? 1 : 0);
      final r = done[key], nr = r != null ? [math.min(r[0], lo), math.max(r[1], hi)] : [lo, hi];
      done[key] = nr;
      for (var w = lo; w <= hi; w++) {
        skipW.remove('$key:$w');
      }
      final gap = skipW.any((k) => k.startsWith('$key:'));
      if (!gap && nr[0] <= 1 && nr[1] >= rows[g].words.length && !full.contains(key)) {
        full.add(key); // the whole ayah has been read
        gs.add(g);
      }
      if (g1 == null || g < g1!) g1 = g;
      if (g2 == null || g > g2!) g2 = g;
    }
    final g = ug[last];
    now = '${_key(g)}:${math.max(1, uw[last] + (endsWord ? 1 : 0))}';
    host.paint(true);
  }

  bool _atEdge(int? p) => p != null && (p == 0 || p >= n || ug[p] != ug[p - 1]);

  /// End the running take here; it is looked over only when it holds whole ayat from a start to a stop. (The caller
  /// then ends the SDK's take.)
  void endTake(bool judge) {
    final tk = take;
    if (tk == null || tk.ended) return;
    // (the engine reads a take as the ayat recited once from a start to a stop: a take that went back, to repeat or
    //  restart, holds some of it twice and is not looked over)
    final e = tk.endPos = pos, s = tk.startPos;
    tk.judge = judge && feedback && !imam && !tk.away && !tk.extra && !tk.back && _atEdge(s) && _atEdge(e) && e! > s!;
    if (e != null && s != null && e > s) {
      final a = rows[ug[s]], b = rows[ug[e - 1]];
      if (a.surah == b.surah) host.recited(a.surah, a.ayah, b.ayah);
    }
    // An ayah that was read but cannot be looked over (a part repeated, or the reading left its place) is said so.
    if (judge && feedback && !imam && !tk.judge && (tk.back || tk.away) && s != null && e != null && e > s) {
      final a = rows[ug[math.min(s, tk.low ?? s)]], b = rows[ug[e - 1]]; // (from the furthest back the reading went in this take)
      host.say('لم تُراجَع ${identical(a, b) ? 'الآية ${ar(a.ayah)}' : 'الآيات ${ar(a.ayah)}–${ar(b.ayah)}'} لأنك أعدت جزءًا منها أو خرجت عن موضعها. اقرأها مرة واحدة من أولها إلى آخرها لتُراجَع.');
    }
    tk.ended = true;
  }

  /// Is the take to end here? null: no; else whether it is one to look over. ([quietMs]: how long the microphone
  /// has been quiet; [spoke]: whether anything was said in this take.)
  bool? cutNow(double quietMs, bool spoke) {
    final tk = take, p = pos;
    if (tk == null || tk.ended) return null;
    final atEnd = p != null && away == null && !(fat != null && fat!.rest > 0 && !fat!.runs) && p > 0 && (p >= n || ug[p] != ug[p - 1]), e = edge, o = open;
    if (e != null && e.said && identical(e.take, tk) && p == e.pos && quietMs >= 350) return false; // a pause after the basmala: the surah begins a take of its own
    if (o != null && o.said && identical(o.take, tk) && p == null && seen - cut < 5 && quietMs >= 350) return false; // a pause after the opening isti'adha or basmala
    if (atEnd && p != tk.startPos && quietMs >= 450) return true;
    if (spoke && seen > 0 && quietMs >= 10000) return false; // a long silence in the middle (a reader thinking is let think): begin afresh
    return null;
  }

  /// «انتقل»: the reader chose to go to the other place the reading matches.
  void jump() {
    final h = away?.hit;
    if (h == null) return;
    pos = h.pos;
    from = h.from;
    walked = 24;
    backOn();
    reveal();
  }
}
