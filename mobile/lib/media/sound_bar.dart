// A sound kept on the device, to be heard: as a browser draws <audio controls> (the web app's voice comments and
// recordings): a light grey bar, the play button, the time heard of the whole, and the line to move along it.
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../ui/colors.dart';
import 'sounds.dart';

class SoundBar extends StatefulWidget {
  const SoundBar({super.key, required this.path, required this.sounds, required this.colors, this.autoplay = false, this.onEnded});
  final String path;
  final Sounds sounds;
  final MobinColors colors;
  final bool autoplay;

  /// Told when the sound was heard to its end (a list goes on to its next).
  final VoidCallback? onEnded;

  @override
  State<SoundBar> createState() => _SoundBarState();
}

class _SoundBarState extends State<SoundBar> {
  late final SoundPlay _p = widget.sounds.player();
  Duration _at = Duration.zero, _all = Duration.zero;
  bool _playing = false;
  final _subs = <StreamSubscription<Object?>>[];

  @override
  void initState() {
    super.initState();
    _subs.add(_p.position.listen((d) => mounted ? setState(() => _at = d) : null));
    _subs.add(_p.playing.listen((v) => mounted ? setState(() => _playing = v) : null));
    _subs.add(_p.ended.listen((_) => mounted ? widget.onEnded?.call() : null));
    _p.load(widget.path).then((d) {
      if (mounted) setState(() => _all = d ?? Duration.zero);
      if (widget.autoplay) _p.play();
    }, onError: (Object _) {});
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _p.dispose();
    super.dispose();
  }

  static String _t(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final c = widget.colors, dark = c.dark, ground = dark ? const Color(0xFF3B3B3B) : const Color(0xFFF1F3F4), ink = dark ? const Color(0xFFE8EAED) : const Color(0xFF202124);
    final part = _all.inMilliseconds == 0 ? 0.0 : (_at.inMilliseconds / _all.inMilliseconds).clamp(0.0, 1.0);
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
        height: 36,
        decoration: BoxDecoration(color: ground, borderRadius: BorderRadius.circular(18)),
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Row(
          children: [
            Semantics(
              button: true,
              label: _playing ? 'إيقاف مؤقت' : 'تشغيل',
              child: GestureDetector(
                key: const ValueKey('sound-play'),
                behavior: HitTestBehavior.opaque,
                onTap: () => _playing ? _p.pause() : _p.play(),
                child: SizedBox(width: 32, height: 36, child: Icon(_playing ? Icons.pause : Icons.play_arrow, size: 22, color: ink)),
              ),
            ),
            Text(
              '${_t(_at)} / ${_t(_all)}',
              style: TextStyle(fontFamily: 'IBM Plex Sans Arabic', fontSize: 12.5, color: ink),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) => GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (d) => _p.seek(_all * (d.localPosition.dx / box.maxWidth).clamp(0.0, 1.0)),
                  onHorizontalDragUpdate: (d) => _p.seek(_all * (d.localPosition.dx / box.maxWidth).clamp(0.0, 1.0)),
                  child: SizedBox(height: 36, child: CustomPaint(painter: _Track(part, ink, ink.withValues(alpha: .25)))),
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
        ),
      ),
    );
  }
}

class _Track extends CustomPainter {
  _Track(this.part, this.on, this.off);
  final double part;
  final Color on, off;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2, w = size.width * part;
    canvas.drawRRect(RRect.fromLTRBR(0, y - 2, size.width, y + 2, const Radius.circular(2)), Paint()..color = off);
    canvas.drawRRect(RRect.fromLTRBR(0, y - 2, w, y + 2, const Radius.circular(2)), Paint()..color = on);
    canvas.drawCircle(Offset(w, y), 6, Paint()..color = on);
  }

  @override
  bool shouldRepaint(_Track old) => old.part != part || old.on != on;
}
