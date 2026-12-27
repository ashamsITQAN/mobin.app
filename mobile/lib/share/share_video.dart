// The videos shared (the web app's videoOf, reciteVideo and mp4Video): the card as the picture, and as the sound the
// reader's voice comment, or the recitation of the ayat shared alone from the first to the last, what is being recited
// coloured as it is heard in three layers where the recitation has word timings (the ayah, the reciter's sentence in it,
// the word in that), else the ayah alone. An ordinary MP4 (H.264 and AAC) that WhatsApp and the other apps take. The
// pictures are drawn at their exact moments; the phone puts them and the sound together, faster than it plays.
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../audio/player.dart' show withBasmala;
import '../audio/recitations.dart';
import '../media/mp3_cut.dart';
import '../media/sounds.dart';
import 'share_card.dart';
import 'share_doc.dart';

/// A video that cannot be made, in the reader's words.
class VideoError implements Exception {
  const VideoError(this.say);
  final String say;
  @override
  String toString() => say;
}

/// The layers of what is being recited, each deeper than the one beneath: the ayah, the sentence, the word; a reciter
/// timed by the ayah alone has only the ayah's (the web app's RV_TINT, RV_AYAH_ONLY).
const rvTint = [Color(0xFFD8EDE1), Color(0xFFBFE2CF), Color(0xFF9ED2B6)], rvAyahOnly = Color(0xFFC4E4D2);

/// The reciter, the riwayah and the publisher, in grey above the app's name on the video's card.
String reciterFoot(Reciter r) =>
    'القارئ ${r.who.isNotEmpty ? r.who : r.name.split(' · ').first} برواية ${r.riwayah.isNotEmpty ? r.riwayah : 'حفص عن عاصم'}${r.source.isNotEmpty ? ' - ${r.source}' : ''}';

const untimedSay = 'تلاوة هذا القارئ غير مزمّنة لهذه الآيات في فنار، فلا يمكن قصّها.';

double _med(List<double> a) {
  if (a.isEmpty) return 0;
  final s = [...a]..sort();
  return s[s.length >> 1];
}

/// Where the sound of the ayat is cut (the web app's rvCut), [st] being where their voice begins. Fanar's timings begin and
/// end an ayah on the voice itself, and a cut there clips a letter wherever the timing is a little off (Ahmad, 26 Dec 2026):
/// 200 ms before, and after it 200, or 100 where the next ayah begins sooner than that.
(int, int) rvCut(Map<int, (int, int)> at, int st, int to) {
  final en = at[to]!.$2, next = at[to + 1];
  return (math.max(0, st - 200), en + (next != null && next.$1 - en < 200 ? 100 : 200));
}

class _Line {
  final mids = <double>[];
  double m = double.nan, foot = 0;
}

/// What is recited at a moment, and how it is coloured on the card.
class RecitedLayers {
  RecitedLayers(this.card, ShareRange r, Track tr, Fine? fine) : su = r.surah, from = r.from, to = r.to, at = tr.at ?? const {} {
    if (at[from] == null || at[to] == null) throw const VideoError(untimedSay);
    // from the first ayah of a surah, the opening (and the basmala the card shows) comes too
    first = withBasmala(su, from) ? 0 : at[from]!.$1;
    final cut = rvCut(at, first, to);
    st = cut.$1;
    en = cut.$2;
    for (var a = from; a <= to; a++) {
      final ws = fine?.words[a] ?? const <(int, int)>[], ends = fine?.ends[a] ?? const <int>[];
      for (final (i, (w, s0)) in ws.indexed) {
        final e0 = i < ends.length && ends[i] >= 0 ? ends[i] : (i + 1 < ws.length ? ws[i + 1].$2 : at[a]?.$2 ?? s0);
        words.add((s: s0, e: e0, key: '$su:$a:$w'));
      }
    }
    if (fine != null && words.isNotEmpty) {
      for (final g in fine.groups) {
        if (g.to >= from && g.from <= to) groups.add((s: g.start, e: g.end, keys: fine.wordsIn(su, g.from, g.to, g.start, g.end).toSet()));
      }
    }
    // The card's lines are its printed strips: every word of a strip shares one middle (the median of its words'
    // middles), and every band one height (the median word height), so the colour neither rises nor falls.
    for (final b in card.boxes) {
      final u = _lines.putIfAbsent(b.strip, _Line.new);
      if (b.key.isNotEmpty || b.ayah == 0) u.mids.add(b.rect.center.dy);
      u.foot = b.foot;
    }
    for (final u in _lines.values) {
      if (u.mids.isNotEmpty) u.m = _med(u.mids);
    }
    for (final b in card.boxes) {
      final u = _lines[b.strip]!;
      if (u.m.isNaN) u.m = b.rect.center.dy;
    }
    final keyed = [
      for (final b in card.boxes)
        if (b.key.isNotEmpty) b.rect.height,
    ];
    bh = keyed.isNotEmpty ? _med(keyed) : _med([for (final b in card.boxes) b.rect.height]);
  }

  final CardPaint card;
  final int su, from, to;
  final Map<int, (int, int)> at;

  /// Where the voice begins, and the stretch the video shows: a little before it and a little after its end.
  late final int first, st, en;
  final words = <({int s, int e, String key})>[];
  final groups = <({int s, int e, Set<String> keys})>[];
  final _lines = <int, _Line>{};
  late final double bh;

  /// What is coloured at [t]: the opening, the ayah, the sentence and the word (their places; -1 none).
  (bool, int, int, int) state(num t) {
    var ay = 0;
    for (var a = from; a <= to; a++) {
      final x = at[a];
      if (x != null && t >= x.$1 && t < x.$2) ay = a;
    }
    final gr = groups.indexWhere((x) => t >= x.s && t < x.e), wd = words.indexWhere((x) => t >= x.s && t < x.e);
    return (ay == 0 && first < at[from]!.$1 && t < at[from]!.$1, ay, gr, wd);
  }

  // the chosen words as one band on each line they sit on
  void _band(Canvas g, bool Function(CardBox b) pick, Color tint) {
    final rows = <_Line, (double, double)>{};
    for (final b in card.boxes) {
      if (!pick(b)) continue;
      final ln = _lines[b.strip]!, u = rows[ln];
      rows[ln] = u == null ? (b.rect.left, b.rect.right) : (math.min(u.$1, b.rect.left), math.max(u.$2, b.rect.right));
    }
    // laid under the ink, which stays dark; each layer deepens the one beneath
    final p = Paint()
      ..color = tint
      ..blendMode = BlendMode.multiply;
    rows.forEach((ln, u) {
      final top = ln.m - bh / 2, bot = math.max(ln.m + bh / 2, ln.foot - 2);
      g.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(u.$1, top, u.$2, bot), const Radius.circular(10)), p);
    });
  }

  /// The card at [s] (from [state]).
  void paint(Canvas g, (bool, int, int, int) s) {
    final src = card.pages.first;
    g.drawRect(Rect.fromLTWH(0, 0, src.width.toDouble(), src.height + 1), Paint()..color = const Color(0xFFEEF1EE));
    g.drawImage(src, Offset.zero, Paint());
    final (open, ay, gr, wd) = s;
    if (open) _band(g, (b) => b.ayah == 0, rvAyahOnly); // the opening: the basmala the card shows
    if (ay > 0) _band(g, (b) => b.ayah == ay, words.isNotEmpty ? rvTint[0] : rvAyahOnly);
    if (gr >= 0) _band(g, (b) => groups[gr].keys.contains(b.key), rvTint[1]);
    if (wd >= 0) _band(g, (b) => b.key == words[wd].key, rvTint[2]);
  }
}

Future<Uint8List> _rgba(int w, int h, void Function(Canvas g) draw) async {
  final rec = ui.PictureRecorder();
  draw(Canvas(rec));
  final im = await rec.endRecording().toImage(w, h);
  try {
    return (await im.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List();
  } finally {
    im.dispose();
  }
}

/// Makes the reciter's video of [layers] at [path] from the recitation's file at the address [audio]: only its stretch is
/// fetched, cut to the frame (cutMp3), and handed on as a small file. [onTick] says how far it is (0–1).
Future<bool> reciteVideo(RecitedLayers layers, String audio, Sounds sounds, String path, {void Function(double frac)? onTick}) async {
  const fps = 15;
  final src = layers.card.pages.first, w = src.width, h = src.height + src.height % 2;
  final cut = await cutMp3((a, b) => sounds.bytes(audio, a, b), layers.st, layers.en);
  if (cut == null) throw const VideoError('تعذّر قصّ صوت هذه التلاوة بدقة.');
  final piece = File('$path.mp3');
  var ok = false;
  VideoJob? job;
  try {
    await piece.parent.create(recursive: true);
    await piece.writeAsBytes(cut.bytes, flush: true);
    job = await sounds.video(path, w: w, h: h, fps: fps, bitRate: 6000000, audio: piece.path, from: cut.from, to: cut.to);
    final frames = math.max(1, ((cut.to - cut.from) / 1000 * fps).ceil());
    (bool, int, int, int)? last;
    for (var k = 0; k < frames; k++) {
      final s = layers.state(layers.st + k * 1000 / fps);
      await job.frame(s == last ? null : await _rgba(w, h, (g) => layers.paint(g, s)));
      last = s;
      if (k % 15 == 0) onTick?.call(k / frames);
    }
    ok = true;
  } finally {
    if (job != null) ok = await job.close(keep: ok) && ok;
    if (await piece.exists()) await piece.delete();
  }
  onTick?.call(1);
  return ok;
}

/// Makes the video of a voice comment at [path]: the comment's card as the picture, the voice [audio] of [ms] as the sound.
Future<bool> voiceVideo(ui.Image src, String audio, int ms, Sounds sounds, String path, {void Function(double frac)? onTick}) async {
  const fps = 10, w = 1080;
  final h = math.min(1920, math.max(1080, src.height + src.height % 2));
  final job = await sounds.video(path, w: w, h: h, fps: fps, bitRate: 3000000, audio: audio, from: 0, to: ms);
  var ok = false;
  try {
    final k = math.min(w / src.width, h / src.height), dw = src.width * k, dh = src.height * k;
    final first = await _rgba(w, h, (g) {
      g.drawRect(Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()), Paint()..color = const Color(0xFFFBFCF8));
      g.drawImageRect(src, Rect.fromLTWH(0, 0, src.width.toDouble(), src.height.toDouble()), Rect.fromLTWH((w - dw) / 2, (h - dh) / 2, dw, dh), Paint()..filterQuality = FilterQuality.high);
    });
    final frames = math.max(1, (ms / 1000 * fps).ceil());
    for (var n = 0; n < frames; n++) {
      await job.frame(n == 0 ? first : null);
      if (n % 10 == 0) onTick?.call(n / frames);
    }
    ok = true;
  } finally {
    ok = await job.close(keep: ok) && ok;
  }
  onTick?.call(1);
  return ok;
}

extension ShareDocFoot on ShareDoc {
  /// The doc with another line above the app's name.
  ShareDoc withFoot(String foot) => ShareDoc(
    name: name,
    title: title,
    source: source,
    body: body,
    foot: foot,
    page: page,
    ayah: ayah,
    mark: mark,
    word: word,
    voice: voice,
    sections: sections,
    range: range,
    bare: bare,
    isMark: isMark,
  );
}
