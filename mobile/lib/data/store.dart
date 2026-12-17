// The reader's settings on this device. Every key is the web app's own key (with its "iqra-" prefix), so a setting means
// the same thing in both, and the backup file keeps one shape.
import 'package:shared_preferences/shared_preferences.dart';

class Store {
  Store(this._prefs);
  final SharedPreferences _prefs;
  static Future<Store> open() async => Store(await SharedPreferences.getInstance());

  String get(String key, String fallback) => _prefs.getString('iqra-$key') ?? fallback;
  void set(String key, String value) => _prefs.setString('iqra-$key', value);
}
