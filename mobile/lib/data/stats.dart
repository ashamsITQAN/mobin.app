// Usage, counted together, as the site counts it (the web app's statAdd and what is round it; Ahmad, 31 Dec 2026, for the
// phone's apps too). Each day this device sends plain sums to the project's own counter on Cloudflare
// (tools/stats-worker), which adds them to the day's totals: nothing names the reader or the device, and no ayah, note,
// tag or sound is sent. public/privacy.html says what is counted: a new count here must be written there first.
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;

import '../settings/contact_form.dart' show siteUrl, statsUrl;
import 'ayat.dart';
import 'store.dart';

/// The app's counter: none in the tests and in a trial build, and then nothing is counted.
Stats? stats;

/// A page read by the eye: the letters and the ayat that begin on it.
typedef PageSum = ({int letters, int ayat});

/// Every page's letters and ayat, in the print shown; null when they cannot be read.
Future<Map<int, PageSum>?> pageSums(AyatSource ayat) async {
  try {
    final (rows, l) = await (ayat.load(), ayat.letters()).wait;
    if (l == null) return null;
    final out = <int, PageSum>{};
    for (final (g, r) in rows.rows.indexed) {
      final p = out[r.page] ?? (letters: 0, ayat: 0);
      out[r.page] = (letters: p.letters + (g < l.length ? l[g] : 0), ayat: p.ayat + 1);
    }
    return out;
  } catch (_) {
    return null;
  }
}

class Stats {
  Stats(this.store, this.web, {required this.letters, this.system = '', DateTime Function()? now}) : now = now ?? DateTime.now;
  final Store store;
  final http.Client web;

  /// The letters of each ayah, counted from 0 in the mushaf (data/letters.json).
  final Future<List<int>?> Function() letters;

  /// The phone's system, counted once a day beside the device ("ios", "andr"): how many use each app.
  final String system;
  final DateTime Function() now;

  static const keys = ['o', 'p', 's', 'rs', 'rm', 'l'];
  static final events = RegExp(r'^(ar|at|ah|ls|pl|cv|sha|shr|shc|nt|nv|tg|rp|kn|kr|kl|kh|kv|ko|km|ios|andr)$|^c\.[A-Za-z0-9_-]{1,60}$');

  /// Letters a second, and how long a page may stand with nothing touching the screen (as the site has them).
  static const pace = 8, idle = 5 * 60000;

  static String dayOf(DateTime t) => '${t.year}-${'${t.month}'.padLeft(2, '0')}-${'${t.day}'.padLeft(2, '0')}';
  String get _day => dayOf(now());

  // The days not sent yet: {day: {first, seen, k: {...}, e: {...}}}. A day older than yesterday is let go: the counter
  // would add it to another day.
  Map<String, dynamic> _all() {
    Map<String, dynamic> m;
    try {
      m = Map<String, dynamic>.from(jsonDecode(store.get('statq', '{}')) as Map);
    } catch (_) {
      m = {};
    }
    final t = now(), have = {_day, dayOf(DateTime(t.year, t.month, t.day - 1))};
    m.removeWhere((d, v) => !have.contains(d) || v is! Map);
    m.putIfAbsent(_day, () => {'first': true, 'seen': <dynamic>[], 'k': <String, dynamic>{}, 'e': <String, dynamic>{}});
    return m;
  }

  void _add(String part, Map<String, num> what) {
    final m = _all(), into = (m[_day] as Map)[part] as Map;
    what.forEach((k, v) {
      if (v > 0 && (part == 'k' ? keys.contains(k) : events.hasMatch(k))) into[k] = ((into[k] as num?) ?? 0) + v;
    });
    store.set('statq', jsonEncode(m));
  }

  void add(Map<String, num> sums) => _add('k', sums);
  void ev(String k, [num n = 1]) => _add('e', {k: n});

  Future<void>? _sending;

  /// Sends what is counted and not sent; what does not arrive waits for the next time.
  Future<void> flush() => _sending ??= _send().whenComplete(() => _sending = null);

  Future<void> _send() async {
    for (final MapEntry(key: d, value: q) in _all().entries) {
      final first = q['first'] == true;
      final k = {for (final e in (q['k'] as Map).entries) '${e.key}': (e.value as num).round()}..removeWhere((_, v) => v <= 0);
      final e = {for (final x in (q['e'] as Map).entries) '${x.key}': (x.value as num).round()}..removeWhere((_, v) => v <= 0);
      if (!first && k.isEmpty && e.isEmpty) continue;
      final body = {
        'd': d,
        'n': first ? 1 : 0,
        for (final x in keys) x: k[x] ?? 0,
        'e': {...e, if (first && system.isNotEmpty) system: 1},
      };
      try {
        // (the counter answers the site's own address only, as with «تواصل معنا»)
        final r = await web.post(Uri.parse('$statsUrl/hit'), headers: {'Content-Type': 'text/plain', 'Origin': siteUrl}, body: jsonEncode(body)).timeout(const Duration(seconds: 15));
        if (r.statusCode >= 300) return;
      } catch (_) {
        return;
      }
      // only what was sent is taken away: more may have been counted meanwhile
      final m = _all(), left = m[d];
      if (left is! Map) continue;
      left['first'] = false;
      void less(Map from, Map<String, int> sent) => sent.forEach((x, v) => from[x] = math.max(0, ((from[x] as num?) ?? 0) - v));
      less(left['k'] as Map, k);
      less(left['e'] as Map, e);
      store.set('statq', jsonEncode(m));
    }
  }

  // ---------- the app in view ----------
  int? _shown, _left;
  int get _ms => now().millisecondsSinceEpoch;

  /// The app came to the screen. Back after half an hour away it is opened anew: a phone keeps an app for days.
  void shown() {
    if (_shown != null) return;
    if (_left == null || _ms - _left! >= 30 * 60000) add({'o': 1});
    _shown = _touch = _ms;
    unawaited(flush());
  }

  /// The app left the screen: the last page of the sitting is not lost, and the sums are sent.
  Future<void> hidden() async {
    if (_shown == null) return;
    read();
    add({'s': math.min(3 * 3600, ((_ms - _shown!) / 1000).round())});
    _shown = null;
    _left = _ms;
    await flush();
  }

  // ---------- pages read by the eye ----------
  // As the site counts them (Ahmad, 28 Dec 2026): each page needs the time of its own letters while nothing covers it, is
  // then turned on from by hand (or the app is left), and the screen was not left alone. Once a day each.
  List<int> _pages = const [];
  Map<int, PageSum> _sums = const {};
  final _had = <int, num>{};
  String _hadDay = '';
  int _touch = 0;

  void touched() => _touch = _ms;

  num _need(int n) => (_sums[n]?.letters ?? 0) / pace * 1000;

  /// A second of [pages] shown with nothing over them; [sums]: every page's letters and ayat.
  void second(List<int> pages, Map<int, PageSum> sums) {
    _pages = pages;
    _sums = sums;
    if (_shown == null || pages.isEmpty) return;
    if (_hadDay != _day) {
      _had.clear();
      _hadDay = _day;
    }
    if (_ms - _touch >= idle * pages.length) return pages.forEach(_had.remove);
    final all = pages.fold<num>(0, (s, n) => s + _need(n)); // two pages share the second by their letters
    for (final n in pages) {
      _had[n] = (_had[n] ?? 0) + 1000 * (all > 0 ? _need(n) / all : 1 / pages.length);
    }
  }

  /// The pages shown are left behind: those that had their time are read.
  void read() {
    if (_hadDay != _day) return;
    final m = _all(), seen = (m[_day] as Map)['seen'] as List;
    final fresh = [
      for (final n in _pages)
        if (_need(n) > 0 && (_had[n] ?? 0) >= _need(n) - 1 && !seen.contains(n)) n,
    ];
    if (fresh.isEmpty) return;
    seen.addAll(fresh);
    store.set('statq', jsonEncode(m));
    add({'p': fresh.length});
    ev('pl', fresh.fold(0, (s, n) => s + _sums[n]!.letters));
    ev('ar', fresh.fold(0, (s, n) => s + _sums[n]!.ayat));
  }

  // ---------- the rest ----------

  /// A khatma completed, by its kind (the plans' own names; the web's STAT_KH). A plan begun is `kn`.
  void khatma(String kind) => ev(const {'read': 'kr', 'listen': 'kl', 'hifz': 'kh', 'rev': 'kv', 'voice': 'ko', 'mem': 'km'}[kind] ?? '');

  /// A sitting of «تسميع»: the ayat read whole, each by its place in the mushaf counted from 0.
  Future<void> session(int seconds, Set<int> ayat) async {
    final l = await letters() ?? const <int>[];
    add({'rs': 1, 'rm': seconds, 'l': ayat.fold<int>(0, (s, g) => s + (g < l.length ? l[g] : 0))});
    ev('at', ayat.length);
  }

  /// [ms] of a reciter really heard.
  void heard(int ms) => ev('ls', math.min(3 * 3600, ms / 1000));

  void shared({required bool reciter, required bool bare}) => ev(reciter ? 'shr' : (bare ? 'sha' : 'shc'));

  /// A content opened, by its name and never its place.
  void viewed(String id) {
    ev('cv');
    ev('c.$id');
  }
}
