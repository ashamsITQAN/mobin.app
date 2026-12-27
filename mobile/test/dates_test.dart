// Dates as the web app writes them: checked against a browser's own (Intl, ar-SA-u-ca-islamic-umalqura and ar-EG).
import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/data/dates.dart';

void main() {
  test('the weekday, the Hijri date of Umm al-Qura and the Gregorian one, as a browser gives them', () {
    for (final (day, said) in [
      (-25448, 'الاثنين ١ محرم ١٣١٨ هـ · ٣٠ أبريل ١٩٠٠ م'),
      (0, 'الخميس ٢٢ شوال ١٣٨٩ هـ · ١ يناير ١٩٧٠ م'),
      (10956, 'الجمعة ٢٣ رمضان ١٤٢٠ هـ · ٣١ ديسمبر ١٩٩٩ م'),
      (19782, 'الخميس ١٩ شعبان ١٤٤٥ هـ · ٢٩ فبراير ٢٠٢٤ م'),
      (20805, 'الجمعة ٩ رجب ١٤٤٨ هـ · ١٨ ديسمبر ٢٠٢٦ م'),
      (22099, 'الخميس ٣ ربيع الأول ١٤٥٢ هـ · ٤ يوليو ٢٠٣٠ م'),
      (39040, 'الجمعة ٢٣ ذو الحجة ١٤٩٩ هـ · ٢٠ نوفمبر ٢٠٧٦ م'),
    ]) {
      final at = DateTime.fromMillisecondsSinceEpoch(day * 86400000 + 43200000, isUtc: true);
      expect(fmtDate(at.millisecondsSinceEpoch, local: at), said);
    }
  });

  test('every month of the tables has 29 or 30 days and the years run on without a gap', () {
    var (y, m, d) = hijriOf(-25448)!;
    expect((y, m, d), (1318, 1, 1));
    for (var day = -25447; day < 39100; day++) {
      final (ny, nm, nd) = hijriOf(day)!;
      if (nd == 1) {
        expect(d, anyOf(29, 30));
        expect((ny, nm), m == 12 ? (y + 1, 1) : (y, m + 1));
      } else {
        expect((ny, nm, nd), (y, m, d + 1));
      }
      (y, m, d) = (ny, nm, nd);
    }
  });

  test('a day outside the tables is written without its Hijri date', () {
    final at = DateTime.utc(1890, 1, 1, 12);
    expect(fmtDate(at.millisecondsSinceEpoch, local: at), 'الأربعاء ١ يناير ١٨٩٠ م');
  });
}
