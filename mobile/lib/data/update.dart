// A newer app in the phone's store: the site's small file app-version.json says which version each store gives now, and
// the app compares it with its own (Ahmad, 29 Dec 2026: «إشعارا بالتحديث للمستخدمين»). Nothing about the reader is sent.
import 'dart:convert';

/// The version the store gives («1.0.9») and its page there.
typedef AppUpdate = ({String version, Uri page});

/// «1.0.10» is after «1.0.9»: part by part, as numbers; what is not a version is after nothing.
bool versionAfter(String a, String b) {
  final shape = RegExp(r'^\d{1,6}(\.\d{1,6}){0,3}$');
  if (!shape.hasMatch(a) || !shape.hasMatch(b)) return false;
  final x = a.split('.').map(int.parse).toList(), y = b.split('.').map(int.parse).toList();
  for (var i = 0; i < x.length || i < y.length; i++) {
    final d = (i < x.length ? x[i] : 0) - (i < y.length ? y[i] : 0);
    if (d != 0) return d > 0;
  }
  return false;
}

/// Built for Huawei's store (AppGallery): mobile-store-huawei.yml says so.
const huaweiBuild = String.fromEnvironment('MOBIN_STORE') == 'huawei';

/// Where each store's page is. Huawei's own store (AppGallery) takes the app built with MOBIN_STORE=huawei.
const _hosts = {'ios': 'apps.apple.com', 'android': 'play.google.com', 'huawei': 'appgallery.huawei.com'};

/// What [file] (app-version.json) offers a phone of [system] («ios», «android» or «huawei») that holds version [have]: null when
/// the store has nothing newer, or no app of ours yet. Only a page of the stores is ever opened.
AppUpdate? updateIn(String file, String system, String have) {
  try {
    final it = (jsonDecode(file) as Map<String, dynamic>)[system] as Map<String, dynamic>;
    final version = it['version'] as String, page = Uri.parse(it['page'] as String);
    if (page.scheme != 'https' || page.host != _hosts[system]) return null;
    return versionAfter(version, have) ? (version: version, page: page) : null;
  } catch (_) {
    return null;
  }
}
