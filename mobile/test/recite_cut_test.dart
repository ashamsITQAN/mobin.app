// Where the sound of the shared ayat is cut (Ahmad, 26 Dec 2026: the video clipped the first and the last letters, for it was
// cut on the voice itself).
import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/share/share_video.dart';

void main() {
  test('a little before the voice and a little after it', () {
    const at = {1: (5210, 7540), 2: (7900, 10930), 3: (11050, 14590), 4: (14590, 17580)};
    expect(rvCut(at, 7900, 2), (7700, 11030)); // (the next begins 120 ms after: 100)
    expect(rvCut(at, 5210, 1), (5010, 7740));
    expect(rvCut(at, 11050, 3), (10850, 14690)); // (timed end to start)
    expect(rvCut(at, 7900, 4), (7700, 17780)); // (the surah's last)
  });

  test('never before the file begins', () => expect(rvCut(const {1: (120, 900)}, 0, 1), (0, 1100)));
}
