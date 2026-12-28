// The top bar is the reader's own (Ahmad, 27 Dec 2026): «إعدادات الشريط العلوي» chooses which tools stand in it and in
// what order (the web app's BAR_DEF, barOrder and placeTools). A phone's bar and a wide screen's are two orders, each kept
// by itself. On a phone the search floats unless it is put in the bar, and full screen is a swipe, so it is no tool
// there; the settings may move but never leave.
import 'dart:convert';

import '../data/store.dart';

class BarOrder {
  const BarOrder(this.phone, this.on, this.off);

  /// A phone's bar (the search floating outside it), or a wide screen's.
  final bool phone;

  /// The tools in the bar, in their order; and the rest.
  final List<String> on, off;

  /// What a phone's bar holds.
  static const most = 8;

  static const settings = 'set-open', search = 'find-open', marks = 'marks-go', index = 'bar-idx', listen = 'lis-go', full = 'full-open';
  static const _phone = [index, 'me-open', 'hifz-open', 'ts-go', listen, marks, 'theme-go', settings];
  static const _wide = [full, 'me-open', 'hifz-open', 'ts-go', listen, index, search, marks, 'theme-go', settings];

  static const names = {
    full: 'ملء الشاشة',
    index: 'الفهرس',
    'me-open': 'مساحتي',
    'hifz-open': 'الحفظ',
    'ts-go': 'تسميع',
    listen: 'استماع',
    search: 'بحث وتنقّل',
    marks: 'علاماتي',
    'theme-go': 'الليلي والنهاري',
    settings: 'الإعدادات',
  };

  static String _key(bool phone) => phone ? 'bar-phone' : 'bar-wide';

  /// The last tool that may leave.
  static int _lastFree(List<String> l) => l.length - 1 - (l.last == settings ? 1 : 0);

  factory BarOrder.standard({required bool phone}) => BarOrder(phone, phone ? _phone : _wide, phone ? const [search] : const []);

  /// The order kept, mended: what is not known is passed over, the settings are always in, and a tool the app gained
  /// since stands where the app puts it while there is room, or waits among those outside the bar.
  factory BarOrder.read(Store store, {required bool phone}) {
    final all = phone ? [..._phone, search] : _wide;
    Object? o;
    try {
      o = jsonDecode(store.get(_key(phone), ''));
    } catch (_) {}
    if (o is! Map || o['on'] is! List) return BarOrder.standard(phone: phone);
    List<String> known(Object? l) => l is List ? {...l.whereType<String>().where(all.contains)}.toList() : [];
    final on = known(o['on']), off = known(o['off'])..removeWhere(on.contains);
    final standard = phone ? _phone : _wide;
    for (final (i, id) in standard.indexed) {
      if (on.contains(id) || off.contains(id) || (phone && on.length >= most)) continue;
      final before = i == 0 ? -1 : on.indexOf(standard[i - 1]);
      on.insert(before >= 0 ? before + 1 : (on.isEmpty ? 0 : _lastFree(on) + 1), id);
    }
    if (!on.contains(settings)) {
      on.add(settings);
      off.remove(settings);
    }
    while (phone && on.length > most) {
      off.insert(0, on.removeAt(_lastFree(on)));
    }
    off.addAll(all.where((i) => !on.contains(i) && !off.contains(i)).toList());
    return BarOrder(phone, on, off);
  }

  void keep(Store store) => store.set(_key(phone), jsonEncode({'on': on, 'off': off}));
  static void reset(Store store, {required bool phone}) => store.set(_key(phone), '');

  bool get isFull => phone && on.length >= most;

  /// [id] moved to place [to] of the bar.
  BarOrder moved(String id, int to) => BarOrder(
    phone,
    [...on]
      ..remove(id)
      ..insert(to, id),
    off,
  );

  /// [id] taken off the bar; or put in it, before the settings when they stand last.
  BarOrder without(String id) => BarOrder(phone, [...on]..remove(id), [...off, id]);
  BarOrder having(String id) => BarOrder(phone, [...on]..insert(_lastFree(on) + 1, id), [...off]..remove(id));

  /// What stands in the bar, and what floats over the page. Where eight tools do not fit ([tight]) one of them floats
  /// above the search: «علاماتي», or the last before the settings.
  (List<String> bar, List<String> floating) placed({required bool tight}) {
    final bar = [...on], float = <String>[];
    if (phone && tight && bar.length > most - 1) float.add(bar.removeAt(bar.contains(marks) ? bar.indexOf(marks) : _lastFree(bar)));
    if (phone && off.contains(search)) float.add(search);
    return (bar, float);
  }
}
