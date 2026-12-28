// Fanar is told that it is Mobin asking: where the questions go, and the sound files' addresses.
import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/audio/kept.dart';
import 'package:mobin/data/fanar.dart';

void main() {
  const file = 'https://storage.cms.itqan.dev/media/uploads/assets/199/recitations/107/112-cc1cf3289648.mp3';

  test('a sound file is fetched with the app\'s name, whatever name its address came with', () {
    expect(fanarSound(file), '$file?c=$fanarApp');
    expect(fanarSound('$file?c=another'), '$file?c=$fanarApp');
    expect(fanarSound('https://example.invalid/a.mp3'), 'https://example.invalid/a.mp3');
    expect(fanarSound('file:///a.mp3'), 'file:///a.mp3');
  });

  test('a file is known by its address without a name, so a kept one is not taken for a replaced one', () {
    expect(fanarBare('$file?c=another'), file);
    expect(fanarBare(file), file);
    expect(fanarBare('$file?v=2&c=another'), '$file?v=2');
    final t = FanarTrack.parse({'surah_number': 112, 'audio_url': '$file?c=another'})!;
    expect(t.url, file);
    expect(KeptRecitations.got(KeptRec('199', '', '', {112: const KeptSurah(url: file, size: 1, sha: '', duration: 1)}), t), 2);
  });

  test('a question about recitations goes through the worker, then to Fanar itself; the site\'s files go where they are', () {
    expect(fanarAsk('https://api.cms.itqan.dev/recitations/199/?page=112&page_size=1').map((u) => '$u'), [
      'https://mobin-fanar-report.a-shams.workers.dev/recitations/199/?page=112&page_size=1&client=mobin-app',
      'https://api.cms.itqan.dev/recitations/199/?page=112&page_size=1&client=mobin-app',
    ]);
    expect(fanarAsk('https://mobin.app/data/timings.json').map((u) => '$u'), ['https://mobin.app/data/timings.json']);
  });
}
