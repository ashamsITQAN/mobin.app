// An MP3 as Fanar's are: 128 kbit/s at 44100, a picture's room at its head (ID3), the «Info» frame, then frames that each
// carry their number in place of a sound.
import 'dart:typed_data';

const frameMs = 1152 * 1000 / 44100;

/// [padded]: one byte more in most frames (the exact bitrate), as some of the files are; else every frame of 417 bytes.
Uint8List madeMp3({required int frames, bool padded = false, String tag = 'Info', int delay = 0, int id3 = 40000}) {
  final sound = BytesBuilder(copy: false);
  var owed = 0;
  for (var n = 0; n < frames; n++) {
    var more = 0;
    if (padded && (owed += 42300) >= 44100) {
      owed -= 44100;
      more = 1;
    }
    sound.add(Uint8List(417 + more)..setAll(0, [0xFF, 0xFB, 0x90 | more << 1, 0x44])..setAll(100, _be(n)));
  }
  final body = sound.takeBytes();
  final info = Uint8List(417)
    ..setAll(0, [0xFF, 0xFB, 0x90, 0x44])
    ..setAll(36, tag.codeUnits)
    ..setAll(40, _be(15))
    ..setAll(44, _be(frames))
    ..setAll(48, _be(body.length + 417))
    ..setAll(36 + 141, [delay >> 4, (delay & 15) << 4]);
  final head = Uint8List(10 + id3)..setAll(0, [0x49, 0x44, 0x33, 3, 0, 0, id3 >> 21 & 127, id3 >> 14 & 127, id3 >> 7 & 127, id3 & 127]);
  return (BytesBuilder(copy: false)..add(head)..add(info)..add(body)).takeBytes();
}

/// The number of the frame that begins at [i].
int frameNo(Uint8List b, int i) => ByteData.sublistView(b, i + 100, i + 104).getUint32(0);

List<int> _be(int n) => [n >> 24 & 255, n >> 16 & 255, n >> 8 & 255, n & 255];
