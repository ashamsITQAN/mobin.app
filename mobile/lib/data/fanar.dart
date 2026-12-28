// Fanar is told that it is Mobin asking (Ahmad, 28 Dec 2026), so that its publishers see their content used here, as the
// web app does (public/index.html, fanarUrl and api). A question goes through Ahmad's small worker, which adds the app's
// key (worker/fanar-report.js, the one that sends the reports); when it does not answer, Fanar is asked directly. Every
// sound file is asked for with the app's public name in Fanar (c=…). Nothing about the reader is sent.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// The app's public name in Fanar. A new key has a new name (cms.itqan.dev, «مفاتيح API»): change it here and in the web app.
const fanarApp = 'mobinapp-221c';
const _api = 'https://api.cms.itqan.dev', _worker = 'https://mobin-fanar-report.a-shams.workers.dev', _sounds = 'https://storage.cms.itqan.dev/';

/// A sound file's address as it is fetched or played: Fanar's own files with the app's name, any other as it is.
String fanarSound(String url) {
  if (!url.startsWith(_sounds)) return url;
  final u = Uri.parse(url);
  return u.replace(queryParameters: {...u.queryParameters, 'c': fanarApp}).toString();
}

/// A sound file's address without an app's name: what a file is known by (a kept one is compared by it). Fanar's answer
/// may carry this app's name, another's or none, for its cache gives one app's answer to the next.
String fanarBare(String url) {
  if (!url.startsWith(_sounds) || !url.contains('?')) return url;
  final u = Uri.parse(url), q = {...u.queryParameters}..remove('c');
  return q.isEmpty ? url.substring(0, url.indexOf('?')) : u.replace(queryParameters: q).toString();
}

/// Where to ask [url], in order: a question about recitations through the worker, then of Fanar itself; anything else
/// where it is. The name in the address keeps Fanar's cache from answering with what it made for another app.
List<Uri> fanarAsk(String url) {
  if (!url.startsWith('$_api/recitations/')) return [Uri.parse(url)];
  final rest = '${url.substring(_api.length)}${url.contains('?') ? '&' : '?'}client=mobin-app';
  return [Uri.parse('$_worker$rest'), Uri.parse('$_api$rest')];
}

/// The text at [url], asked for as [fanarAsk] says.
Future<String> webText(HttpClient client, String url) async {
  final places = fanarAsk(url);
  for (final u in places) {
    try {
      final first = places.length > 1 && u == places.first, req = await client.getUrl(u);
      if (first) req.headers.set('Origin', 'https://mobin.app'); // (the worker answers Mobin alone)
      final res = await req.close().timeout(Duration(seconds: first ? 6 : 20));
      if (res.statusCode != 200) {
        await res.drain<void>();
        throw HttpException('${res.statusCode}', uri: u);
      }
      return await res.transform(utf8.decoder).join().timeout(const Duration(seconds: 40));
    } catch (_) {
      if (u == places.last) rethrow;
    }
  }
  throw StateError('nowhere to ask');
}
