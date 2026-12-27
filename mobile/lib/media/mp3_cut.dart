// A stretch of a recitation's file, exact to the frame (about 26 ms), taken by its bytes.
// Fanar's files are MP3 at a constant bitrate with an «Info» header. Android's MediaExtractor, asked to go to a moment in
// such a file, goes by that header's table of a hundred places, each rounded to 1/256 of the file: in a surah of 81 minutes
// it lands up to ten seconds away and takes the place for the moment asked (Ahmad, 24 Dec 2026: an-Nisa 27 shared with its
// sound began 9.4 s early, though the player, which reckons by the bitrate, followed the words rightly). So only the frames
// of the stretch are fetched, and what cuts them has seconds to go through, not a surah.
import 'dart:math' as math;
import 'dart:typed_data';

/// Reads the bytes of a file from [from] up to [to] (not included); fewer when the file ends before.
typedef ReadBytes = Future<Uint8List> Function(int from, int to);

/// The frames around a stretch, and where the stretch begins and ends in them (thousandths of a second).
class Mp3Cut {
  const Mp3Cut(this.bytes, this.from, this.to);
  final Uint8List bytes;
  final int from, to;
}

class Mp3Header {
  const Mp3Header(this.size, this.rate, this.samples, this.side);

  /// The frame's bytes, the samples a second, the samples in a frame, and the bytes of its side information.
  final int size, rate, samples, side;

  static const _one = [0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320];
  static const _two = [0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160];

  /// The layer III frame that begins at [i], or none.
  static Mp3Header? at(Uint8List b, int i) {
    if (i < 0 || i + 4 > b.length || b[i] != 0xFF || b[i + 1] & 0xE0 != 0xE0 || b[i + 1] & 0x06 != 0x02) return null;
    final v = (b[i + 1] >> 3) & 3, br = b[i + 2] >> 4, sr = (b[i + 2] >> 2) & 3;
    if (v == 1 || br == 0 || br == 15 || sr == 3) return null;
    final one = v == 3, mono = b[i + 3] >> 6 == 3;
    final rate = const [44100, 48000, 32000][sr] ~/ (one ? 1 : (v == 2 ? 2 : 4)), samples = one ? 1152 : 576;
    final size = samples ~/ 8 * (one ? _one : _two)[br] * 1000 ~/ rate + ((b[i + 2] >> 1) & 1);
    return Mp3Header(size, rate, samples, one ? (mono ? 17 : 32) : (mono ? 9 : 17));
  }
}

int _u32(Uint8List b, int i) => b[i] << 24 | b[i + 1] << 16 | b[i + 2] << 8 | b[i + 3];

/// The frames of an MP3 that hold [from] to [to] (thousandths of a second). None when the file is not an MP3 at a constant
/// bitrate that says so: there a moment's place cannot be reckoned. A stretch asked past the file's end ends with the file.
Future<Mp3Cut?> cutMp3(ReadBytes read, int from, int to) async {
  // the pictures and names at the head of the file (ID3), which may be large, are passed over
  final head = await read(0, 10);
  var base = 0;
  if (head.length == 10 && head[0] == 0x49 && head[1] == 0x44 && head[2] == 0x33) {
    base = 10 + (head[6] << 21 | head[7] << 14 | head[8] << 7 | head[9]);
  }
  final b = await read(base, base + 8192);
  var p = 0;
  Mp3Header? h;
  for (; p < b.length; p++) {
    h = Mp3Header.at(b, p);
    if (h != null && Mp3Header.at(b, p + h.size) != null) break;
  }
  if (h == null || p >= b.length) return null;
  // the first frame carries no sound but the count of the frames and of their bytes
  final tag = p + 4 + h.side;
  if (tag + 144 > b.length || String.fromCharCodes(b, tag, tag + 4) != 'Info' || _u32(b, tag + 4) & 3 != 3) return null;
  final frames = _u32(b, tag + 8), total = _u32(b, tag + 12);
  if (frames == 0 || total <= h.size) return null;
  // the encoder's silence before the first sample, which players leave out of their clock
  final delay = _u32(b, tag + 4) & 15 == 15 ? b[tag + 141] << 4 | b[tag + 142] >> 4 : 0;
  final start = base + p + h.size, each = (total - h.size) / frames, ms = h.samples * 1000 / h.rate;
  final wait = delay * 1000 / h.rate;

  to = math.min(to, (frames * ms - wait).floor());

  // ten frames more on each side: a frame leans on the bytes of those before it
  final first = math.max(0, ((from + wait) / ms).floor() - 10), last = math.min(frames, ((to + wait) / ms).ceil() + 10);
  if (last <= first) return null;
  final at = start + (first * each).floor(), lead = math.min(at - start, 8);
  final bytes = await read(at - lead, start + (last * each).ceil() + 8);
  // the frame's first byte: a byte or so from the reckoned place, where frames are padded unevenly
  for (var i = 0; i <= lead + 8; i++) {
    final f = Mp3Header.at(bytes, i);
    if (f == null || f.rate != h.rate || Mp3Header.at(bytes, i + f.size) == null) continue;
    final skip = first * ms - wait;
    return Mp3Cut(Uint8List.sublistView(bytes, i), (from - skip).round(), (to - skip).round());
  }
  return null;
}
