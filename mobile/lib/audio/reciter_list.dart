// Choosing the reciter (the web app's recPicker and #recpick): under each reciter's name where the recitation comes
// from, in small grey, and in blue down to what it is timed. A button shows the one chosen; pressed, it opens the list
// of them all in a window of its own.
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../ui/colors.dart';
import '../ui/dot.dart';
import '../ui/exact_text.dart';
import '../ui/on_point.dart';
import '../ui/window.dart';
import 'recitations.dart';

/// The lines that tell of a reciter: the name, the source of the recitation when it is known, and its timing.
class ReciterLines extends StatelessWidget {
  const ReciterLines({super.key, required this.reciter, required this.timed, required this.colors, required this.gap});
  final Reciter reciter;

  /// «مزمّنة على مستوى …» ([timedDownTo]).
  final String timed;
  final MobinColors colors;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final c = colors, small = TextStyle(fontFamily: windowFace, fontSize: 12.5, color: c.muted, fontWeight: FontWeight.w400);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExactText(
          reciter.short,
          style: TextStyle(fontFamily: windowFace, fontSize: 15, color: c.ink, fontWeight: FontWeight.w600),
          lineHeight: 21,
          hug: true,
          onPoint: true,
        ),
        if (reciter.source.isNotEmpty) ...[SizedBox(height: gap), ExactText(reciter.source, style: small, lineHeight: 16.875, hug: true, onPoint: true)],
        if (timed.isNotEmpty) ...[SizedBox(height: gap), ExactText(timed, style: small.copyWith(color: c.mut), lineHeight: 16.875, hug: true, onPoint: true)],
      ],
    );
  }
}

/// What a screen reader says of a reciter.
String reciterSaid(Reciter r, String timed) => '${r.short}${r.source.isEmpty ? '' : '، مصدر التلاوة: ${r.source}'}${timed.isEmpty ? '' : '، $timed'}';

/// The button that shows the reciter chosen and opens the list (the web app's .rp-btn).
class ReciterButton extends StatelessWidget {
  const ReciterButton({super.key, required this.reciter, required this.timed, required this.colors, required this.onTap});

  /// None while the list is being read: «…».
  final Reciter? reciter;
  final String timed;
  final MobinColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = colors, r = reciter;
    return Semantics(
      button: true,
      label: r == null ? 'القارئ' : 'القارئ: ${reciterSaid(r, timed)}',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: r == null ? null : onTap,
        child: GroundOnPoint(
          color: c.paper,
          line: c.line,
          radius: 8,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(10, 6, 30, 6),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  widthFactor: 1,
                  child: r == null
                      ? ExactText(
                          '…',
                          style: TextStyle(fontFamily: windowFace, fontSize: 15, color: c.ink, fontWeight: FontWeight.w600),
                          lineHeight: 21,
                          hug: true,
                          onPoint: true,
                        )
                      : ReciterLines(reciter: r, timed: timed, colors: c, gap: 1),
                ),
                // «▾» 10 from the button's end, in the middle of its height
                PositionedDirectional(
                  end: -20,
                  top: -2, // (the sign's line is a point higher than a name alone)
                  bottom: -2,
                  child: Center(child: DownMark(size: 15, line: 22, color: c.muted)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The list of reciters, in the middle of the screen: the one chosen is framed in the accent with a tick, and stands
/// in the middle of the list as it opens.
class ReciterList extends StatefulWidget {
  const ReciterList({
    super.key,
    required this.reciters,
    required this.chosen,
    required this.timed,
    required this.colors,
    required this.onPick,
    required this.onClose,
    this.favourite = '',
    this.onStar,
  });

  /// «القارئ المفضل» ('' for none): he stands first, in sight however far the list is moved (Ahmad, 30 Dec 2026).
  final String favourite;

  /// The star beside each reciter makes him the favourite, or takes that from him (none: no stars).
  final ValueChanged<String>? onStar;
  final List<Reciter> reciters;
  final String chosen;
  final String Function(Reciter r) timed;
  final MobinColors colors;
  final ValueChanged<String> onPick;
  final VoidCallback onClose;

  @override
  State<ReciterList> createState() => _ReciterListState();
}

class _ReciterListState extends State<ReciterList> {
  final _chosen = GlobalKey();
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final at = _chosen.currentContext;
      if (at == null || Scrollable.maybeOf(at) == null) return; // (the favourite above the list needs no moving)
      Scrollable.ensureVisible(at, alignment: .5);
      // (a browser brings a row into sight by a whole number of points)
      final list = Scrollable.of(at).position;
      list.jumpTo(list.pixels.roundToDouble().clamp(list.minScrollExtent, list.maxScrollExtent));
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.colors, stars = widget.onStar != null;
    final first = widget.reciters.where((r) => r.id.isNotEmpty && r.id == widget.favourite).firstOrNull;
    final pinned = stars ? first : null;
    final rows = [...widget.reciters.where((r) => r.id.isEmpty), if (!stars) ?first, ...widget.reciters.where((r) => r.id.isNotEmpty && r.id != first?.id)];
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      label: 'اختر القارئ',
      explicitChildNodes: true,
      child: Container(
        decoration: windowFrame(c),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            WindowTop(
              title: 'اختر القارئ',
              sub: 'وتحت كل قارئ مصدر التلاوة${stars ? '، والنجمة تجعله المفضل: يبدأ به التطبيق ويبقى أعلى القائمة' : ''}',
              colors: c,
              buttons: [CornerButton(key: const ValueKey('rp-close'), sign: '×', label: 'إغلاق', colors: c, onTap: widget.onClose)],
            ),
            if (pinned != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 2),
                child: PointOrigin(pixelRatio: MediaQuery.devicePixelRatioOf(context), viewport: double.infinity, child: _row(pinned)),
              ),
            Flexible(
              child: SingleChildScrollView(
                key: const ValueKey('rp-list'),
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 14),
                child: PointOrigin(
                  pixelRatio: MediaQuery.devicePixelRatioOf(context),
                  viewport: double.infinity,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (i, r) in rows.indexed) ...[if (i > 0) const SizedBox(height: 6), _row(r)],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(Reciter r) {
    final item = _item(r, r.id == widget.chosen);
    if (widget.onStar == null || r.id.isEmpty) return item;
    final fav = r.id == widget.favourite, c = widget.colors;
    return Stack(
      fit: StackFit.passthrough, // (the frame keeps the list's whole width)
      children: [
        item,
        PositionedDirectional(
          end: 2,
          top: 2,
          bottom: 2,
          width: 52,
          child: Semantics(
            button: true,
            toggled: fav,
            label: 'القارئ المفضل: ${r.short}',
            excludeSemantics: true,
            child: GestureDetector(
              key: ValueKey('star-${r.id}'),
              behavior: HitTestBehavior.opaque,
              onTap: () {
                widget.onStar!(fav ? '' : r.id);
                if (!fav && _scroll.hasClients) _scroll.jumpTo(0);
              },
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _star(fav, c.accent),
                  // (the favourite says so in a word too)
                  if (fav)
                    Text(
                      'المفضل',
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(fontFamily: windowFace, fontSize: 11, height: 1.3, color: c.accent),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  static Widget _star(bool full, Color color) {
    final ink = '#${(color.toARGB32() & 0xffffff).toRadixString(16).padLeft(6, '0')}';
    return SvgPicture.string(
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="${full ? ink : 'none'}" stroke="$ink" stroke-width="1.6" stroke-linejoin="round">'
      '<path d="M12 3.2l2.7 5.6 6.1.8-4.5 4.2 1.1 6.1L12 17l-5.4 2.9 1.1-6.1-4.5-4.2 6.1-.8z"/></svg>',
      width: 22,
      height: 22,
    );
  }

  Widget _item(Reciter r, bool on) {
    final starred = widget.onStar != null && r.id.isNotEmpty;
    final c = widget.colors, timed = widget.timed(r);
    return Semantics(
      key: on ? _chosen : null,
      button: true,
      selected: on,
      label: reciterSaid(r, timed),
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey('rp-${r.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: () => widget.onPick(r.id),
        child: GroundOnPoint(
          color: on ? c.tint : c.paper,
          line: on ? c.accent : c.line,
          thick: on ? 2 : 1,
          radius: 10,
          child: Padding(
            padding: EdgeInsetsDirectional.fromSTEB(12, 8, starred ? 84 : 36, 8),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  widthFactor: 1,
                  child: ReciterLines(reciter: r, timed: timed, colors: c, gap: 2),
                ),
                // (the one chosen says so by a sign, not by its colour alone)
                if (on)
                  PositionedDirectional(
                    end: starred ? -26 : -24,
                    top: -2, // (the sign's line is a point higher than a name alone)
                    bottom: -2,
                    child: Center(
                      child: ExactText(
                        '✓',
                        style: TextStyle(fontFamily: windowFace, fontSize: 15, color: c.accent, fontWeight: FontWeight.w700),
                        lineHeight: 22,
                        hug: true,
                        onPoint: true,
                        oneLine: true,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
