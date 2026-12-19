// A date as the web app writes it everywhere (its fmtDate()): the weekday, the date in the Hijri calendar of Umm
// al-Qura and the Gregorian one together: «الجمعة ٩ رجب ١٤٤٨ هـ · ١٨ ديسمبر ٢٠٢٦ م», in the device's own time.
//
// A browser takes the Umm al-Qura calendar from tables (ICU's); the same tables are kept here, as the lengths of the
// months from Muharram 1318 (30 April 1900) to the end of 1500 (2077), taken from them (tool: Node's Intl, ICU 78).

const _weekdays = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
const _months = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];
const _hijriMonths = ['محرم', 'صفر', 'ربيع الأول', 'ربيع الآخر', 'جمادى الأولى', 'جمادى الآخرة', 'رجب', 'شعبان', 'رمضان', 'شوال', 'ذو القعدة', 'ذو الحجة'];

/// The first day of Muharram 1318, in days from 1 January 1970.
const _firstDay = -25448;
const _firstYear = 1318;

/// For each year from 1318, three hex digits: the months of 30 days (the first month is the lowest bit).
const _long =
    '56db5a752f25e8ad16a56ab56b4da9b92b2564ba9b35a6d95d4da5d4aa955369752f46e96d46a953525d4bd9ba3b4b69b2aa554ada5d2da6d9eaae94d2ac564aea6d56ad55d4aa9352ba5b53a6b5ea9d52d29a554ad56daea6e4ed1da2aaa95a2da5b9bb27646c95552ab4dbaba5b4da9d52aa592d26d8ed2daad5aa5a4b4979372b6975d69d52c9592b25b4db9d55d2da5d4aa9554daad3aabd2bc4b89a9552d5adb6a6d4dc9d92aa69562ae56d36ab55aaa94d49d95d2ba5b55aad55a9a92e26e55dada6d46a5b27a4d4ad56db5a754f49e92d26a563566b5baab92b2568ba9b55aada5b4da9b52a9a536276575af26d46a95552ad4bd9ba574b69b52a9552da5d4daad96b2e95e2ac9692eaad56ad65d4a';

String _ar(int n) => n.toString().replaceAllMapped(RegExp(r'\d'), (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)]);

/// The Hijri date (year, month from 1, day) of a day counted from 1 January 1970, or nothing outside the tables.
(int, int, int)? hijriOf(int day) {
  var left = day - _firstDay;
  if (left < 0) return null;
  for (var y = 0; y * 3 < _long.length; y++) {
    final bits = int.parse(_long.substring(y * 3, y * 3 + 3), radix: 16);
    for (var m = 0; m < 12; m++) {
      final length = bits & (1 << m) != 0 ? 30 : 29;
      if (left < length) return (_firstYear + y, m + 1, left + 1);
      left -= length;
    }
  }
  return null;
}

/// «الجمعة ٩ رجب ١٤٤٨ هـ · ١٨ ديسمبر ٢٠٢٦ م» for a moment in milliseconds from 1970, in [local] time (the device's
/// own unless one is given).
String fmtDate(int ms, {DateTime? local}) {
  final d = local ?? DateTime.fromMillisecondsSinceEpoch(ms);
  final day = DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/ 86400000, h = hijriOf(day);
  return '${_weekdays[d.weekday - 1]} ${h == null ? '' : '${_ar(h.$3)} ${_hijriMonths[h.$2 - 1]} ${_ar(h.$1)} هـ · '}${_ar(d.day)} ${_months[d.month - 1]} ${_ar(d.year)} م';
}
