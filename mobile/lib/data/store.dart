// The reader's settings on this device. Every key is the web app's own key (with its "iqra-" prefix), so a setting means
// the same thing in both, and the backup file keeps one shape.
import 'package:shared_preferences/shared_preferences.dart';

class Store {
  Store(this._prefs);
  final SharedPreferences _prefs;
  static Future<Store> open() async => Store(await SharedPreferences.getInstance());

  String get(String key, String fallback) => _prefs.getString('iqra-$key') ?? fallback;
  void set(String key, String value) => _prefs.setString('iqra-$key', value);

  /// The words coloured on the page («تمييز الكلمات»): the reader's choice ("", "gharib", "mut", "qir", "tj"), or
  /// what the older three switches said.
  String get wordMark {
    final v = _prefs.getString('iqra-wmark');
    if (v != null) return v;
    return get('qir', '0') == '1' ? 'qir' : (get('mut', '0') == '1' ? 'mut' : (get('gharib', '1') == '1' ? 'gharib' : ''));
  }
}
