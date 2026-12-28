// The reader's settings on this device. Every key is the web app's own key (with its "iqra-" prefix), so a setting means
// the same thing in both, and the backup file keeps one shape.
import 'package:shared_preferences/shared_preferences.dart';

class Store {
  Store(this._prefs);
  final SharedPreferences _prefs;
  static Future<Store> open() async => Store(await SharedPreferences.getInstance());

  String get(String key, String fallback) => _prefs.getString('iqra-$key') ?? fallback;
  void set(String key, String value) => _prefs.setString('iqra-$key', value);

  /// The setting as kept, or null when there is none.
  String? raw(String key) => _prefs.getString('iqra-$key');

  /// What a backup does not carry (PREF_SKIP): sign-ins, keys, caches, what belongs to one device's link with Drive.
  static final skip = RegExp(
    r'^(marks|notes|activity|api|drive.*|fanar-token|fanar-uid|fanar-email|fanar-report-url|gcid|qlkey|reciters2|reciters3|recbk-sig|recentq|surah-api|page|apptour|tstour|ghtip|mttip|qrtip|notetour|news|welcome|swipefull|settour-.*|hzguide|presshint|author-asked|statq|moved|gmail|qid-.*)$',
  );

  /// The settings that go into a backup (prefsOut): every one kept as text, by its name without "iqra-".
  Map<String, String> prefsOut() => {
    for (final k in _prefs.getKeys())
      if (k.startsWith('iqra-') && !skip.hasMatch(k.substring(5)) && _prefs.get(k) is String) k.substring(5): _prefs.getString(k)!,
  };

  /// The book of rare words the reader chose, by its id: its words are the ones coloured ("": the first).
  String get gharibBook => get('gharibbook', '');

  /// The words coloured on the page («التمييز في صفحة المصحف»): the reader's choice ("", "gharib", "mut", "qir", "tj"), or
  /// what the older three switches said.
  String get wordMark {
    final v = _prefs.getString('iqra-wmark');
    if (v != null) return v;
    return get('qir', '0') == '1' ? 'qir' : (get('mut', '0') == '1' ? 'mut' : (get('gharib', '1') == '1' ? 'gharib' : ''));
  }
}
