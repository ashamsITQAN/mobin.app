// The stretch of a recitation's file, exact to the frame wherever it lies in the surah (Ahmad, 24 Dec 2026: the shared video
// of an-Nisa 27 began 9.4 seconds before the ayah).
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/media/mp3_cut.dart';

import 'mp3_support.dart';

void main() {
  ReadBytes of(Uint8List f, [List<int>? asked]) => (a, b) async {
    asked?.add(b - a);
    return Uint8List.sublistView(f, a.clamp(0, f.length), b.clamp(0, f.length));
  };

  for (final padded in [false, true]) {
    test('the cut begins at the moment asked, ${padded ? 'frames padded' : 'every frame alike'}', () async {
      const frames = 186476; // (an-Nisa by Sami as-Sulami: 81 minutes)
      final f = madeMp3(frames: frames, padded: padded);
      for (final (from, to) in [(0, 5000), (120, 900), (999680, 1014920), (2500000, 2503000), (4860000, 4871200)]) {
        final asked = <int>[], c = (await cutMp3(of(f, asked), from, to))!;
        final first = frameNo(c.bytes, 0);
        expect(first * frameMs + c.from, closeTo(from, 1), reason: '$from');
        expect(c.to - c.from, closeTo(to - from, 1));
        expect(c.from, lessThan(300)); // (reached by decoding, without a jump)
        // it holds the stretch to its end, and little more was fetched
        expect(c.bytes.length / 418 * frameMs, greaterThanOrEqualTo(c.to - 60));
        expect(asked.last, lessThan((to - from) * 16 + 12000));
      }
    });
  }

  test('the encoder\'s silence at the head is not counted', () async {
    final c = (await cutMp3(of(madeMp3(frames: 40000, delay: 1105)), 500000, 510000))!;
    expect(frameNo(c.bytes, 0) * frameMs + c.from, closeTo(500000 + 1105 / 44.1, 1));
  });

  test('a stretch asked past the end of the file ends with it', () async {
    final c = (await cutMp3(of(madeMp3(frames: 4000)), 100000, (4000 * frameMs).floor() + 200))!;
    expect(c.to - c.from, closeTo(4000 * frameMs - 100000, 2));
  });

  test('a bitrate that varies, or a file that is not an MP3: no cut rather than a wrong one', () async {
    expect(await cutMp3(of(madeMp3(frames: 4000, tag: 'Xing')), 1000, 2000), isNull);
    expect(await cutMp3(of(Uint8List(20000)), 1000, 2000), isNull);
  });
}
