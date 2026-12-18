// The reader's plans and goals, as the web app keeps and reckons them (public/index.html: planSegs, planClip, planBack,
// planName, segText, planCur, planView's status, goalState, goalTitle), over the same `activity` (rawAct.plans,
// rawAct.goals, rawAct.gd) so a backup file or the Drive copy means the same in both. Every ayah is named by its place
// in the whole mushaf counted from 0 (the web app's "g", as in data/search.json).
import '../ui/colors.dart' show ar;
import 'dates.dart';
import 'meta.dart';

/// The mushaf counted ayah by ayah (the web app's gIdx, gOf, gKey, gPage).
class Mushaf {
  Mushaf._(this.meta) {
    var g = 0;
    for (final n in (meta.surahs.keys.toList()..sort())) {
      surahFirst[n] = g;
      g += meta.surahs[n]!.ayahs;
    }
    total = g;
    pageFirst = [for (final p in meta.pages) gOf(p.first)];
  }
  static final _made = Expando<Mushaf>();
  factory Mushaf.of(Meta meta) => _made[meta] ??= Mushaf._(meta);

  final Meta meta;
  final surahFirst = <int, int>{};
  late final int total;

  /// The first ayah of every page, in the pages' order.
  late final List<int> pageFirst;

  int gOf(String key) {
    final a = key.split(':');
    return surahFirst[int.parse(a[0])]! + int.parse(a[1]) - 1;
  }

  /// The surah and the ayah of [g].
  (int, int) gKey(int g) {
    var su = 1;
    for (final e in surahFirst.entries) {
      if (e.value <= g && e.key > su) su = e.key;
    }
    return (su, g - surahFirst[su]! + 1);
  }

  String keyOf(int g) {
    final (s, a) = gKey(g);
    return '$s:$a';
  }

  int gPage(int g) {
    var lo = 0, hi = pageFirst.length - 1;
    while (lo < hi) {
      final m = (lo + hi + 1) >> 1;
      if (pageFirst[m] <= g) {
        lo = m;
      } else {
        hi = m - 1;
      }
    }
    return meta.pages[lo].page;
  }

  /// «البقرة ١٤١»
  String posName(int g) {
    final (s, a) = gKey(g);
    return '${meta.surahs[s]!.name} ${ar(a)}';
  }

  /// «من الفاتحة ١ (ص ١) إلى البقرة ١٤١ (ص ٢١)»
  String segText(List<int> s) => 'من ${posName(s[0])} (ص ${ar(gPage(s[0]))}) إلى ${posName(s[1])} (ص ${ar(gPage(s[1]))})';
}

/// The kinds of khatma, each a track of its own: [kind, name].
const planKinds = [('read', 'ختمة تلاوة'), ('listen', 'ختمة سماع'), ('hifz', 'ختمة تسميع'), ('rev', 'ختمة مراجعة'), ('voice', 'ختمة صوتية مسجّلة'), ('mem', 'ختمة حفظ')];

/// Reading's divisions: [template, name, what it is].
const planTemplates = [
  ('week', 'كل أسبوع', 'تحزيب السلف «فمي بشوق»: سبعة أوراد بالسور'),
  ('ten', 'كل عشرة أيام', 'ثلاثة أجزاء كل يوم'),
  ('month', 'كل شهر', 'جزء كل يوم'),
  ('custom', 'مخصّصة', 'تختار عدد الأيام، ويُقسَّم المصحف عليها بالصفحات'),
];
const planUnits = [('page', 'صفحة'), ('rub', 'ربع حزب'), ('rub2', 'ربعان'), ('hizb', 'حزب'), ('juz', 'جزء')];
const planEveries = [(1, 'كل يوم'), (2, 'كل يومين'), (7, 'كل أسبوع')];

/// Memorising goes a page, a quarter or two at a time.
const memUnits = [('page', 'صفحة'), ('rub', 'ربع حزب'), ('rub2', 'ربعان')];

/// The kinds that go by an amount and how often, in place of reading's divisions.
const planByUnit = ['hifz', 'rev', 'mem'];

String planKindName(String kind) => planKinds.firstWhere((k) => k.$1 == kind, orElse: () => planKinds.first).$2;

const day = 86400000;

/// The mushaf cut into wirds: each [first, last].
List<List<int>> planSegs(Mushaf m, String tpl, int days, String unit) {
  final meta = m.meta;
  List<int> starts;
  if (tpl == 'unit') {
    starts = unit == 'page'
        ? m.pageFirst.toSet().toList()
        : [
            for (final (i, d)
                in (unit == 'juz'
                        ? meta.juz
                        : unit == 'hizb'
                        ? meta.hizb
                        : meta.rub)
                    .indexed)
              if (unit != 'rub2' || i.isEven) m.gOf(d.ayah),
          ];
    starts.sort();
  } else if (tpl == 'week') {
    starts = [
      for (final n in const [1, 5, 10, 17, 26, 37, 50]) m.surahFirst[n]!,
    ];
  } else if (tpl == 'ten') {
    starts = [
      for (final j in meta.juz)
        if ((j.n - 1) % 3 == 0) m.gOf(j.ayah),
    ];
  } else if (tpl == 'month') {
    starts = [for (final j in meta.juz) m.gOf(j.ayah)];
  } else {
    starts = {for (var k = 0; k < days; k++) m.pageFirst[(k * meta.pages.length) ~/ days]}.toList();
  }
  return [
    for (final (i, g) in starts.indexed) [g, (i + 1 < starts.length ? starts[i + 1] : m.total) - 1],
  ];
}

/// Revision: the amounts of the whole mushaf cut to the part held by heart [a, b].
List<List<int>> planClip(List<List<int>> segs, List<int> range) => [
  for (final s in segs)
    if (s[1] >= range[0] && s[0] <= range[1]) [s[0] > range[0] ? s[0] : range[0], s[1] < range[1] ? s[1] : range[1]],
];

/// Memorising from the end: the surahs from the last back (juz 'Amma first), each read from its start.
List<List<int>> planBack(Mushaf m, List<List<int>> segs) {
  final order = [for (final (i, s) in segs.indexed) (s, i)];
  order.sort((p, q) {
    final d = m.gKey(q.$1[0]).$1 - m.gKey(p.$1[0]).$1;
    return d != 0 ? d : p.$2 - q.$2;
  });
  return [for (final p in order) p.$1];
}

int planEvery(Map<String, dynamic> pl) => (pl['every'] as num?)?.toInt() ?? 1;

List<List<int>> planSegsOf(Map<String, dynamic> pl) => [
  for (final s in pl['segs'] as List? ?? const [])
    if (s is List && s.length == 2) [(s[0] as num).toInt(), (s[1] as num).toInt()],
];

Map<String, dynamic> planDone(Map<String, dynamic> pl) => pl['done'] is Map<String, dynamic> ? pl['done'] as Map<String, dynamic> : (pl['done'] = <String, dynamic>{});

/// The first wird not done yet (-1: none left).
int planCur(Map<String, dynamic> pl) {
  final done = planDone(pl), n = planSegsOf(pl).length;
  for (var i = 0; i < n; i++) {
    if (done['$i'] == null) return i;
  }
  return -1;
}

/// «كل أسبوع», «مخصّصة (١٥ يومًا)», «ربعان كل يومين», «حزب كل أسبوع · من النبإ ١ إلى الناس ٦», «صفحة كل يوم · من آخر المصحف».
String planName(Mushaf m, Map<String, dynamic> pl) {
  if (pl['tpl'] == 'unit') {
    final unit = planUnits.firstWhere((x) => x.$1 == pl['unit'], orElse: () => planUnits.first).$2;
    final every = planEveries.firstWhere((x) => x.$1 == planEvery(pl), orElse: () => planEveries.first).$2;
    final range = pl['range'] is List ? pl['range'] as List : null;
    final tail = pl['kind'] == 'rev' && range != null
        ? ' · من ${m.posName((range[0] as num).toInt())} إلى ${m.posName((range[1] as num).toInt())}'
        : pl['kind'] == 'mem'
        ? (pl['dir'] == 'end' ? ' · من آخر المصحف' : ' · من أول المصحف')
        : '';
    return '$unit $every$tail';
  }
  final tpl = planTemplates.firstWhere((x) => x.$1 == pl['tpl'], orElse: () => planTemplates.first);
  final n = (pl['segs'] as List?)?.length ?? 0;
  return tpl.$2 + (pl['tpl'] == 'custom' ? ' (${ar(n)} ${n >= 3 && n <= 10 ? 'أيام' : 'يومًا'})' : '');
}

/// Midnight of the day of [ms], on this device's clock.
int dayOf(int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  return DateTime(d.year, d.month, d.day).millisecondsSinceEpoch;
}

/// Where a plan stands today: the wird the calendar says ([ti], from 0) and the words for it.
(int, String) planStatus(Map<String, dynamic> pl, int now) {
  final ev = planEvery(pl), start = (pl['start'] as num).toInt(), cur = planCur(pl);
  final ti = ((dayOf(now) - start) / (day * ev)).floor();
  final behind = ti - cur;
  final words = ti < 0
      ? 'تبدأ ${fmtDate(start)}'
      : ti > cur
      ? 'متأخر ${ar(behind)} ${behind == 1
            ? 'وردًا'
            : behind == 2
            ? 'وردين'
            : 'أوراد'} عن الجدول'
      : ti == cur
      ? (ev > 1 && (dayOf(now) - start) % (day * ev) != 0 ? 'الورد الحالي' : 'ورد اليوم')
      : 'متقدّم على الجدول';
  return (ti, words);
}

/// The beginning of the day, of the week (on Saturday) or of the month of [now].
int periodStart(String per, int now) {
  final d = DateTime.fromMillisecondsSinceEpoch(now);
  if (per == 'month') return DateTime(d.year, d.month, 1).millisecondsSinceEpoch;
  if (per == 'week') return DateTime(d.year, d.month, d.day - (d.weekday % 7 + 1) % 7).millisecondsSinceEpoch;
  return DateTime(d.year, d.month, d.day).millisecondsSinceEpoch;
}

/// How far a goal has come in its day, week or month: (done, have, want).
(bool, int, int) goalState(Map<String, dynamic> gl, Map<String, dynamic> act, int now) {
  final from = periodStart('${gl['per'] ?? 'day'}', now);
  if (gl['kind'] == 'task') {
    final at = act['gd'] is Map ? (act['gd'] as Map)[gl['id']] : null;
    final done = at is num && at >= from;
    return (done, done ? 1 : 0, 1);
  }
  var have = 0;
  final want = (gl['n'] as num?)?.toInt() ?? 1, k = gl['kind'] == 'hifz' ? 'h' : 'r';
  final s = act['s'] is Map ? act['s'] as Map : const {};
  for (final x in s.values) {
    if (x is Map && x['del'] != true && x['r'] is List && x['t'] is num && (x['t'] as num) >= from && x['k'] == k) {
      for (final r in x['r'] as List) {
        if (r is List && r.length == 2) have += (r[1] as num).toInt() - (r[0] as num).toInt() + 1;
      }
    }
  }
  return (have >= want, have, want);
}

/// «تلاوة بالنظر: ٢٠ آية», «مراجعة: ١٠٠ آية», or the words of a task.
String goalTitle(Map<String, dynamic> gl) {
  if (gl['kind'] == 'task') return '${gl['title'] ?? ''}';
  final n = (gl['n'] as num?)?.toInt() ?? 0, title = '${gl['title'] ?? ''}';
  return '${title.isNotEmpty ? title : (gl['kind'] == 'hifz' ? 'تسميع من الحفظ' : 'تلاوة بالنظر')}: ${ar(n)} ${n >= 3 && n <= 10 ? 'آيات' : 'آية'}';
}

String goalPeriod(Map<String, dynamic> gl) => gl['per'] == 'week'
    ? 'أسبوعي'
    : gl['per'] == 'month'
    ? 'شهري'
    : 'يومي';

/// Stretches of a set of ayat: [[a, b], …].
List<List<int>> stretchesOf(Iterable<int> of) {
  final sorted = of.toList()..sort(), out = <List<int>>[];
  for (final g in sorted) {
    if (out.isNotEmpty && g <= out.last[1] + 1) {
      out.last[1] = g;
    } else {
      out.add([g, g]);
    }
  }
  return out;
}
