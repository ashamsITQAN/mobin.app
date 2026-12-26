// «بحث وتنقّل»: the panel that rises from the foot of the screen. A box to write in (a word, part of an ayah, a
// surah's name, or the number of a page, a juz or a hizb) with the last things looked for under it; the places and
// the ayat found; and, while nothing is being looked for, a slider through the pages with the page and its surah
// riding above its knob, and a large button for the index.
// The sizes, colours, words and rules are the web app's (#find in public/index.html, as a phone shows it).
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/rendering.dart' show OverflowBoxFit;
import 'package:material_ui/material_ui.dart';

import '../data/ayat.dart';
import '../data/meta.dart';
import '../data/store.dart';
import '../ui/colors.dart';
import '../ui/icons.dart';

class FindPanel extends StatefulWidget {
  const FindPanel({
    super.key,
    required this.meta,
    required this.ayat,
    required this.store,
    required this.colors,
    required this.page,
    required this.open,
    required this.onPage,
    required this.onIndex,
    required this.onPlace,
    required this.onAyah,
    required this.onClose,
  });
  final Meta meta;
  final AyatSource ayat;
  final Store store;
  final MobinColors colors;

  /// The page being read: where the slider's knob stands.
  final int page;

  /// Whether the panel is on the screen. Put away it keeps what was written in it and what was found, as the web
  /// app's does, until a result is chosen.
  final bool open;

  /// The slider moved to a page; [last]: the finger has let go.
  final void Function(int page, {required bool last}) onPage;
  final VoidCallback onIndex, onClose;
  final ValueChanged<PlaceHit> onPlace;
  final ValueChanged<AyahHit> onAyah;

  static const help = 'يتسامح البحث مع الهمزات والتاء المربوطة والألف المقصورة والأخطاء الإملائية القريبة.';

  /// Under the empty box, always: what can be written, and examples a touch tries (Ahmad, 20 Dec 2026: taught
  /// without tips, by the line under the box). The web app's FIND_EG.
  static const lead = 'اكتب كلمة من آية، أو سورة ورقم آيتها، أو رقم صفحة. أمثلة تضغطها:';
  static const examples = ['البقرة ٢٥٥', '٢:٢٥٥', 'الكهف', 'صفحة ٤٢', 'سيقول السفهاء'];

  /// No more ayat than this are listed.
  static const most = 150;

  @override
  State<FindPanel> createState() => FindPanelState();
}

class FindPanelState extends State<FindPanel> {
  final _box = TextEditingController(), _focus = FocusNode();
  Timer? _wait, _cool;
  String _info = FindPanel.help;
  List<PlaceHit> _places = const [];
  List<AyahHit> _hits = const [];
  bool _fuzzy = false;
  String _asked = ''; // what the results shown were found for
  int _run = 0; // each search's list begins at its top
  int? _knob; // the page under the finger while the slider is held
  int? _next; // the page the reading has yet to follow the finger to
  double _pull = 0; // how far the handle has drawn the panel down
  double? _pullFrom;

  MobinColors get c => widget.colors;
  TextStyle get _ui => TextStyle(fontFamily: 'IBM Plex Sans Arabic', color: c.ink);
  bool get _listed => _places.isNotEmpty || _hits.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_changed);
    if (widget.open) widget.ayat.load().ignore();
  }

  @override
  void didUpdateWidget(FindPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    final old = oldWidget;
    if (widget.open && !old.open) {
      _pull = 0;
      widget.ayat.load().ignore(); // read while the reader is still writing
    }
    if (!widget.open && old.open) {
      _focus.unfocus();
      _knob = null;
      _next = null;
    }
  }

  @override
  void dispose() {
    _wait?.cancel();
    _cool?.cancel();
    _focus.dispose();
    _box.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  // ---------- what was looked for before ----------
  List<String> get recent {
    try {
      return [for (final q in jsonDecode(widget.store.get('recentq', '[]')) as List) '$q'];
    } catch (_) {
      return const [];
    }
  }

  void _keep(String q) {
    q = q.trim();
    if (q.length < 2) return;
    widget.store.set('recentq', jsonEncode([q, ...recent.where((x) => x != q)].take(8).toList()));
  }

  /// An example or an earlier search, touched: written in the box and looked for.
  void _try(String q) {
    _box.text = q;
    setState(() {});
    search();
  }

  // ---------- the search ----------
  void _typed(String _) {
    _wait?.cancel();
    _wait = Timer(const Duration(milliseconds: 180), search);
    setState(() {}); // (the little × of the box, and the earlier searches, follow what is written)
  }

  /// Looks for what is written in the box now.
  Future<void> search() async {
    _wait?.cancel();
    final query = _box.text.trim();
    if (query.isEmpty) {
      setState(() {
        _places = const [];
        _hits = const [];
        _info = FindPanel.help;
      });
      return;
    }
    final Ayat ayat;
    try {
      ayat = await widget.ayat.load();
    } catch (_) {
      if (mounted) setState(() => _info = 'تعذّر تحميل فهرس البحث. أعد المحاولة.');
      return;
    }
    if (!mounted || _box.text.trim() != query) return;
    // An ayah asked by its surah and number: its place, then the ayah itself (each opens its page with the ayah shaded).
    final refs = ayat.refs(widget.meta, query), places = ayat.places(widget.meta, query);
    final found = refs.isNotEmpty
        ? Found([
            for (final p in places)
              if (p.ayah != null && ayat.row(p.ayah!) != null) AyahHit(ayat.row(p.ayah!)!, const [], asked: true),
          ], false)
        : ayat.search(query);
    final n = found.hits.length, miss = refs.where((t) => !t.ok).firstOrNull;
    String surah(int s) => widget.meta.surahs[s]!.name;
    setState(() {
      _asked = query;
      _places = places;
      _hits = n > FindPanel.most ? found.hits.sublist(0, FindPanel.most) : found.hits;
      _fuzzy = found.fuzzy;
      _run++;
      _info = refs.isNotEmpty
          ? (refs.length == 1
                ? (miss != null ? 'سورة ${surah(miss.surah)} آياتها من ١ إلى ${ar(widget.meta.surahs[miss.surah]!.ayahs)}.' : 'الآية ${ar(refs[0].ayah)} من سورة ${surah(refs[0].surah)}')
                : 'مواضع توافق ما كتبت:')
          : n == 0
          ? (places.isNotEmpty ? 'مواضع توافق ما كتبت:' : 'لا توجد نتائج. جرّب كلمة أقل أو تهجئة أخرى.')
          : 'عدد الآيات: ${ar(n)}${found.fuzzy ? '، بتهجئة قريبة مما كتبت' : ''}${n > FindPanel.most ? '، المعروض أول ${ar(FindPanel.most)}' : ''}';
    });
  }

  /// A result was chosen: what was looked for joins the earlier searches, and the box is emptied for the next one.
  void _chosen() {
    _keep(_asked);
    _wait?.cancel();
    _box.clear();
    setState(() {
      _places = const [];
      _hits = const [];
      _info = FindPanel.help;
    });
  }

  // ---------- the slider ----------
  // The number runs with the finger and the page follows it, a breath behind so the dragging stays smooth.
  void _slid(int p) {
    if (p == (_knob ?? widget.page)) return;
    setState(() => _knob = p);
    _next = p;
    if (_cool == null) _followNow();
  }

  void _followNow() {
    final p = _next;
    _next = null;
    if (p == null || !mounted) return;
    widget.onPage(p, last: false);
    _cool = Timer(const Duration(milliseconds: 90), () {
      _cool = null;
      _followNow();
    });
  }

  void _slidEnd() {
    final p = _knob;
    _next = null;
    if (p == null) return;
    widget.onPage(p, last: true);
    setState(() => _knob = null);
  }

  @override
  Widget build(BuildContext context) {
    final text = _box.text, list = text.trim().isEmpty ? recent : const <String>[];
    final at = _knob ?? widget.page, small = _ui.copyWith(fontSize: 13, height: 19 / 13);
    Widget chip(String label, VoidCallback onTap) => Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: 25,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: c.paper,
            border: Border.all(color: c.line),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Center(widthFactor: 1, child: Text(label, style: small)),
        ),
      ),
    );
    return Transform.translate(
      offset: Offset(0, _pull),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _focus.unfocus, // a touch on the panel's own ground puts the keyboard away
        child: CustomPaint(
          foregroundPainter: _TopLine(c.line),
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 7, 14, 12),
            decoration: BoxDecoration(
              color: c.panel,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
              boxShadow: const [BoxShadow(color: Color.fromRGBO(0, 0, 0, .2), offset: Offset(0, -10), blurRadius: 19.92)],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // the handle (a tap, or a pull downwards, puts the panel away) and the ×
                SizedBox(
                  height: 34,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Center(
                        child: Listener(
                          key: const ValueKey('find-grab'),
                          behavior: HitTestBehavior.opaque,
                          onPointerDown: (e) => _pullFrom = e.position.dy,
                          onPointerMove: (e) {
                            if (_pullFrom != null) setState(() => _pull = math.max(0, e.position.dy - _pullFrom!));
                          },
                          onPointerUp: (e) {
                            final from = _pullFrom;
                            if (from == null) return;
                            final dy = e.position.dy - from;
                            _pullFrom = null;
                            setState(() => _pull = 0);
                            if (dy > 50 || dy.abs() < 6) widget.onClose();
                          },
                          onPointerCancel: (_) {
                            _pullFrom = null;
                            setState(() => _pull = 0);
                          },
                          child: SizedBox(
                            width: 104,
                            height: 33,
                            child: Center(
                              child: Container(
                                width: 44,
                                height: 5,
                                decoration: BoxDecoration(color: c.line, borderRadius: BorderRadius.circular(5)),
                              ),
                            ),
                          ),
                        ),
                      ),
                      PositionedDirectional(
                        end: 0,
                        top: 0,
                        child: Semantics(
                          button: true,
                          label: 'إغلاق البحث',
                          child: GestureDetector(
                            key: const ValueKey('find-close'),
                            behavior: HitTestBehavior.opaque,
                            onTap: widget.onClose,
                            child: Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                border: Border.all(color: c.line),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Center(
                                child: ExcludeSemantics(child: Text('×', style: _ui.copyWith(fontSize: 18, height: 1))),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                // the box
                CustomPaint(
                  foregroundPainter: _focus.hasFocus ? _Ring(c.accent) : null,
                  child: Container(
                    height: 44,
                    decoration: BoxDecoration(
                      color: c.panel,
                      border: Border.all(color: c.line),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsetsDirectional.only(start: 14),
                            child: Semantics(
                              label: 'نص البحث',
                              child: TextField(
                                key: const ValueKey('find-box'),
                                controller: _box,
                                focusNode: _focus,
                                onChanged: _typed,
                                onSubmitted: (_) => search(),
                                textInputAction: TextInputAction.search,
                                cursorColor: c.ink,
                                style: _ui.copyWith(fontSize: 16, height: 1.5),
                                decoration: InputDecoration.collapsed(
                                  // (the full hint does not fit the box on a phone: there it takes a shorter one)
                                  hintText: MediaQuery.sizeOf(context).width > 600
                                      ? 'كلمة أو جزء من آية، أو سورة وآية مثل: البقرة ٢٥٥، أو رقم جزء أو حزب أو صفحة'
                                      : 'كلمة، أو سورة وآية مثل: البقرة ٢٥٥',
                                  hintStyle: _ui.copyWith(fontSize: 16, height: 1.5, color: const Color(0xFF757575)),
                                ),
                              ),
                            ),
                          ),
                        ),
                        // while something is written and the box is being written in: a little × that empties it
                        if (text.isNotEmpty && _focus.hasFocus)
                          TextFieldTapRegion(
                            child: Semantics(
                              button: true,
                              label: 'مسح النص',
                              child: GestureDetector(
                                key: const ValueKey('find-empty'),
                                behavior: HitTestBehavior.opaque,
                                onTap: () {
                                  _box.clear();
                                  _typed('');
                                },
                                child: SizedBox(width: 46, height: 42, child: CustomPaint(painter: _Cross(c.dark ? const Color(0xFF9DB6E6) : const Color(0xFF2F5290)))),
                              ),
                            ),
                          )
                        else
                          const SizedBox(width: 13),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                // while the box is empty: what can be written and examples to try, then what was looked for before
                if (text.trim().isEmpty)
                  Wrap(
                    key: const ValueKey('find-recent'),
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      SizedBox(
                        width: double.infinity,
                        child: Text(FindPanel.lead, style: small),
                      ),
                      for (final q in FindPanel.examples) chip(q, () => _try(q)),
                      if (list.isNotEmpty) ...[
                        SizedBox(
                          width: double.infinity,
                          child: Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text('بحثت عنه من قبل:', style: small.copyWith(color: c.muted)),
                          ),
                        ),
                        for (final q in list) chip(q, () => _try(q)),
                        chip('مسح السابق ×', () {
                          widget.store.set('recentq', '[]');
                          setState(() {});
                        }),
                      ],
                    ],
                  ),
                // (a row with nothing in it still keeps its gap, as the web app's grid does: here and under the note)
                const SizedBox(height: 10),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _info,
                    key: const ValueKey('find-info'),
                    style: _ui.copyWith(fontSize: 12, height: 1.5, color: c.muted),
                  ),
                ),
                const SizedBox(height: 10),
                // What was found takes the room, and the slider and the index step aside until the box is cleared.
                if (_listed) ...[
                  Flexible(
                    child: ListView.separated(
                      key: ValueKey(_run),
                      shrinkWrap: true,
                      padding: EdgeInsets.zero,
                      itemCount: _places.length + _hits.length,
                      separatorBuilder: (context, i) => const SizedBox(height: 8),
                      itemBuilder: (context, i) => i < _places.length ? _place(_places[i]) : _ayah(_hits[i - _places.length]),
                    ),
                  ),
                  const SizedBox(height: 20),
                ] else ...[
                  const SizedBox(height: 10),
                  _PageSlider(
                    colors: c,
                    page: at,
                    first: widget.meta.first,
                    last: widget.meta.last,
                    label: '${ar(at)} من ${ar(widget.meta.last)} · ${widget.meta.pageSurah(at)}',
                    style: _ui.copyWith(fontSize: 12.5, height: 19 / 12.5, color: c.paper),
                    onChanged: _slid,
                    onEnd: _slidEnd,
                  ),
                  const SizedBox(height: 10),
                  Semantics(
                    button: true,
                    label: 'الفهرس',
                    excludeSemantics: true,
                    child: Material(
                      type: MaterialType.transparency,
                      child: InkWell(
                        key: const ValueKey('find-index'),
                        onTap: widget.onIndex,
                        borderRadius: BorderRadius.circular(12),
                        splashFactory: NoSplash.splashFactory,
                        child: Ink(
                          height: 55,
                          decoration: BoxDecoration(color: c.accent, borderRadius: BorderRadius.circular(12)),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              MobinIcon.index.draw(24, c.panel),
                              const SizedBox(width: 10),
                              Text(
                                'الفهرس',
                                style: _ui.copyWith(fontSize: 17, height: 25 / 17, fontWeight: FontWeight.w600, color: c.panel),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _card({required VoidCallback onTap, required Widget child, bool place = false}) => Semantics(
    button: true,
    child: Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        splashFactory: NoSplash.splashFactory,
        highlightColor: c.tint,
        child: CustomPaint(
          painter: _CardFrame(c.panel, c.line, place ? c.accent : null, Directionality.of(context)),
          child: Padding(padding: EdgeInsetsDirectional.fromSTEB(place ? 17 : 15, 11, 15, 11), child: child),
        ),
      ),
    ),
  );

  TextStyle get _where => _ui.copyWith(fontSize: 12, height: 1.5, color: c.muted);

  /// A place: its name as the ayat are written, and where it is under it; a line of the accent colour at its start.
  Widget _place(PlaceHit p) => _card(
    place: true,
    onTap: () {
      _chosen();
      widget.onPlace(p);
    },
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          p.title,
          style: TextStyle(fontFamily: 'Amiri', fontSize: 18, height: 2, leadingDistribution: TextLeadingDistribution.even, color: c.ink),
        ),
        // (a page has no line under its name)
        if (p.sub.isNotEmpty)
          SizedBox(
            height: 18,
            child: Text(p.sub, style: _where, maxLines: 1, overflow: TextOverflow.clip, softWrap: false),
          ),
        const SizedBox(height: 2),
      ],
    ),
  );

  /// An ayah found: where it is, and its words with the ones that answer the search marked.
  Widget _ayah(AyahHit h) {
    final r = h.row;
    return _card(
      onTap: () {
        _chosen();
        widget.onAyah(h);
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 18,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${widget.meta.surahName(r.surah)} · الآية ${ar(r.ayah)} · الصفحة ${ar(r.page)}', style: _where),
                if (_fuzzy) ...[
                  const SizedBox(width: 6),
                  // (a line taller than the line it sits on, as the web app's is)
                  OverflowBox(
                    fit: OverflowBoxFit.deferToChild,
                    alignment: Alignment.topCenter,
                    minHeight: 19,
                    maxHeight: 19,
                    child: Container(
                      height: 19,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      decoration: BoxDecoration(
                        border: Border.all(color: c.mark),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Center(
                        widthFactor: 1,
                        child: Text(
                          'تهجئة قريبة',
                          style: _ui.copyWith(fontSize: 11, height: 17 / 11, color: c.mark),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 2),
          MarkedAyah(words: r.words, marked: h.words.toSet(), colors: c),
        ],
      ),
    );
  }
}

/// The words of an ayah on lines 36 apart, the marked ones in the accent colour on a soft band with round corners
/// (the web app's <mark>: a point of room on each side of the word, the band as high as the writing's own line).
class MarkedAyah extends StatefulWidget {
  const MarkedAyah({super.key, required this.words, required this.marked, required this.colors});
  final List<String> words;
  final Set<int> marked;
  final MobinColors colors;

  @override
  State<MarkedAyah> createState() => _MarkedAyahState();
}

/// A sign of pausing, drawn over the space kept for it at [at] in the text.
class _Sign {
  const _Sign(this.at, this.sign, this.marked);
  final int at;
  final String sign;
  final bool marked;
}

class _MarkedAyahState extends State<MarkedAyah> {
  static final _pause = RegExp(r'( [\u06D6-\u06DC])+$'), _sign = RegExp(r'[\u06D6-\u06DC]');
  TextPainter? _painter;

  @override
  void dispose() {
    _painter?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.colors, words = widget.words, scaler = MediaQuery.textScalerOf(context);
    final style = TextStyle(fontFamily: 'Amiri', fontSize: 18, height: 2, leadingDistribution: TextLeadingDistribution.even, color: c.ink);
    const strut = StrutStyle(fontFamily: 'Amiri', fontSize: 18, height: 2, leadingDistribution: TextLeadingDistribution.even, forceStrutHeight: true);
    // Each marked word stands between two points of room; [ranges] are their places in the text, the room included.
    // A word may end with a space and a sign of pausing («سَمْعِهِمْ ۖ»). Set in the line, the sign is thrown far above
    // it, into the line before; so the line keeps only the sign's space, and the painter sets the sign over that
    // space at the height of the writing's own marks, as the web app shows it.
    final spans = <InlineSpan>[], ranges = <TextRange>[], signs = <_Sign>[];
    var at = 0;
    for (var i = 0; i < words.length; i++) {
      final marked = widget.marked.contains(i), m = _pause.firstMatch(words[i]);
      var w = words[i];
      if (m != null) {
        w = w.substring(0, m.start);
        for (final s in _sign.allMatches(words[i], m.start)) {
          signs.add(_Sign(at + (marked ? 1 : 0) + w.length, s[0]!, marked));
          w += ' ';
        }
      }
      if (marked) {
        spans
          ..add(const WidgetSpan(child: SizedBox(width: 1)))
          ..add(
            TextSpan(
              text: w,
              style: TextStyle(color: c.accent),
            ),
          )
          ..add(const WidgetSpan(child: SizedBox(width: 1)));
        ranges.add(TextRange(start: at, end: at + w.length + 2));
        at += w.length + 2;
      } else {
        spans.add(TextSpan(text: w));
        at += w.length;
      }
      if (i < words.length - 1) {
        spans.add(const TextSpan(text: ' '));
        at++;
      }
    }
    return LayoutBuilder(
      builder: (context, box) {
        _painter?.dispose();
        final p = _painter =
            TextPainter(
                text: TextSpan(style: style, children: spans),
                textDirection: TextDirection.rtl,
                textScaler: scaler,
                strutStyle: strut,
              )
              ..setPlaceholderDimensions([
                for (var i = 0; i < ranges.length * 2; i++)
                  const PlaceholderDimensions(size: Size(1, 1), alignment: PlaceholderAlignment.baseline, baseline: TextBaseline.alphabetic, baselineOffset: 1),
              ])
              ..layout(maxWidth: box.maxWidth);
        return Semantics(
          label: words.join(' '),
          child: CustomPaint(size: Size(box.maxWidth, p.height), painter: _AyahPainter(p, ranges, signs, style, strut, c, scaler)),
        );
      },
    );
  }
}

class _AyahPainter extends CustomPainter {
  _AyahPainter(this.text, this.ranges, this.signs, this.style, this.strut, this.colors, this.scaler);
  final TextPainter text;
  final List<TextRange> ranges;
  final List<_Sign> signs;
  final TextStyle style;
  final StrutStyle strut;
  final MobinColors colors;
  final TextScaler scaler;

  @override
  void paint(Canvas canvas, Size size) {
    final lines = text.computeLineMetrics(), band = Paint()..color = colors.tintStrong, scale = scaler.scale(18) / 18;
    final dx = size.width - text.width; // the writing begins at the right
    // the top of the line a box is on
    double lineTop(TextBox b) {
      final mid = (b.top + b.bottom) / 2;
      var top = 0.0;
      for (final l in lines) {
        if (mid < top + l.height) break;
        if (!identical(l, lines.last)) top += l.height;
      }
      return top;
    }

    for (final r in ranges) {
      final boxes = text.getBoxesForSelection(TextSelection(baseOffset: r.start, extentOffset: r.end));
      if (boxes.isEmpty) continue;
      var left = boxes.first.left, right = boxes.first.right;
      for (final b in boxes) {
        left = math.min(left, b.left);
        right = math.max(right, b.right);
      }
      // As high as the writing's own line (what it rises above its base and falls under it: 31 of the 36 between
      // one line and the next), whatever room the lines keep between them.
      final top = lineTop(boxes.first);
      canvas.drawRRect(RRect.fromLTRBR(left + dx, top + 2 * scale, right + dx, top + 33 * scale, const Radius.circular(3)), band);
    }
    text.paint(canvas, Offset(dx, 0));
    // The signs of pausing: each is set over a short stroke of the line (as a mark is set over a letter), in the
    // middle of its space, and only what is above the stroke is drawn.
    for (final s in signs) {
      final boxes = text.getBoxesForSelection(TextSelection(baseOffset: s.at, extentOffset: s.at + 1));
      if (boxes.isEmpty) continue;
      final top = lineTop(boxes.first), mid = (boxes.first.left + boxes.first.right) / 2 + dx;
      final p = TextPainter(
        text: TextSpan(
          text: 'ـ${s.sign}',
          style: style.copyWith(color: s.marked ? colors.accent : colors.ink),
        ),
        textDirection: TextDirection.rtl,
        textScaler: scaler,
        strutStyle: strut,
      )..layout();
      final base = top + p.computeDistanceToActualBaseline(TextBaseline.alphabetic);
      canvas.save();
      canvas.clipRect(Rect.fromLTRB(mid - 14 * scale, top - 8 * scale, mid + 14 * scale, base - 4 * scale));
      p.paint(canvas, Offset(mid - p.width / 2, top));
      canvas.restore();
      p.dispose();
    }
  }

  @override
  bool shouldRepaint(_AyahPainter old) => old.text != text || old.colors != colors;
}

/// The slider through the pages, the first page at the right; and above its knob the page and its surah.
/// Drawn as the browser draws the web app's (a track 8 high, a knob of 15, the read part in the accent colour).
class _PageSlider extends StatelessWidget {
  const _PageSlider({required this.colors, required this.page, required this.first, required this.last, required this.label, required this.style, required this.onChanged, required this.onEnd});
  final MobinColors colors;
  final int page, first, last;
  final String label;
  final TextStyle style;
  final ValueChanged<int> onChanged;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) {
    final pos = last > first ? (page - first) / (last - first) : 0.0;
    return LayoutBuilder(
      builder: (context, box) {
        // (the knob's middle runs from 8 inside the right end to 8 inside the left one)
        int at(Offset p) => (first + ((box.maxWidth - 8 - p.dx) / (box.maxWidth - 16)).clamp(0.0, 1.0) * (last - first)).round();
        return SizedBox(
          height: 66,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: 23,
                child: Align(
                  alignment: Alignment(1 - 2 * pos, 0),
                  child: Container(
                    key: const ValueKey('find-where'),
                    height: 23,
                    padding: const EdgeInsets.symmetric(horizontal: 9),
                    decoration: BoxDecoration(color: colors.ink, borderRadius: BorderRadius.circular(8)),
                    child: Center(widthFactor: 1, child: Text(label, style: style, maxLines: 1, softWrap: false)),
                  ),
                ),
              ),
              Positioned(
                top: 34,
                left: -2,
                right: 2,
                height: 30,
                child: Semantics(
                  slider: true,
                  label: 'رقم الصفحة',
                  value: ar(page),
                  increasedValue: ar(math.min(last, page + 1)),
                  decreasedValue: ar(math.max(first, page - 1)),
                  onIncrease: page < last
                      ? () {
                          onChanged(page + 1);
                          onEnd();
                        }
                      : null,
                  onDecrease: page > first
                      ? () {
                          onChanged(page - 1);
                          onEnd();
                        }
                      : null,
                  child: Listener(
                    key: const ValueKey('find-slider'),
                    behavior: HitTestBehavior.opaque,
                    onPointerDown: (e) => onChanged(at(e.localPosition)),
                    onPointerMove: (e) => onChanged(at(e.localPosition)),
                    onPointerUp: (_) => onEnd(),
                    onPointerCancel: (_) => onEnd(),
                    child: CustomPaint(painter: _SliderPainter(colors, pos)),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SliderPainter extends CustomPainter {
  _SliderPainter(this.colors, this.pos);
  final MobinColors colors;
  final double pos;

  @override
  void paint(Canvas canvas, Size size) {
    final dark = colors.dark, mid = size.height / 2, knob = size.width - 8 - pos * (size.width - 16);
    final track = RRect.fromLTRBR(1, mid - 4, size.width - 1, mid + 4, const Radius.circular(4));
    canvas.drawRRect(track, Paint()..color = dark ? const Color(0xFF858585) : const Color(0xFFB2B2B2));
    canvas.drawRRect(track.deflate(1), Paint()..color = dark ? const Color(0xFF3B3B3B) : const Color(0xFFEFEFEF));
    // the part read: from the knob to the first page
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(knob, 0, size.width, size.height));
    canvas.drawRRect(track, Paint()..color = dark ? const Color(0xFF858585) : const Color(0xFF416F67));
    canvas.drawRRect(track.deflate(1), Paint()..color = colors.accent);
    canvas.restore();
    canvas.drawCircle(Offset(knob, mid), 7.5, Paint()..color = colors.accent);
  }

  @override
  bool shouldRepaint(_SliderPainter old) => old.pos != pos || old.colors != colors;
}

/// The line along the panel's top, following its round corners (the web app's border-top under a radius).
class _TopLine extends CustomPainter {
  _TopLine(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final outer = RRect.fromRectAndCorners(Offset.zero & size, topLeft: const Radius.circular(18), topRight: const Radius.circular(18));
    final inner = RRect.fromRectAndCorners(Rect.fromLTRB(0, 1, size.width, size.height + 1), topLeft: const Radius.elliptical(18, 17), topRight: const Radius.elliptical(18, 17));
    canvas.drawPath(Path.combine(PathOperation.difference, Path()..addRRect(outer), Path()..addRRect(inner)), Paint()..color = color);
  }

  @override
  bool shouldRepaint(_TopLine old) => old.color != color;
}

/// The ring round the box while it is being written in: 2 thick, 2 away from the box.
class _Ring extends CustomPainter {
  _Ring(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRRect(
      RRect.fromRectAndRadius((Offset.zero & size).inflate(3), const Radius.circular(13)),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_Ring old) => old.color != color;
}

/// The little × that empties the box.
class _Cross extends CustomPainter {
  _Cross(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final m = Offset(size.width / 2, size.height / 2 + .2),
        p = Paint()
          ..color = color
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round;
    canvas.drawLine(m + const Offset(-4.2, -4.2), m + const Offset(4.2, 4.2), p);
    canvas.drawLine(m + const Offset(4.2, -4.2), m + const Offset(-4.2, 4.2), p);
  }

  @override
  bool shouldRepaint(_Cross old) => old.color != color;
}

/// A result's card: a line all round it, and for a place a thicker one of the accent colour at its start, the two
/// meeting at the corners as a browser joins them.
class _CardFrame extends CustomPainter {
  _CardFrame(this.fill, this.line, this.start, this.direction);
  final Color fill, line;
  final Color? start;
  final TextDirection direction;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size, outer = RRect.fromRectAndRadius(rect, const Radius.circular(10));
    final wide = start == null ? 1.0 : 3.0, rtl = direction == TextDirection.rtl;
    final near = Radius.elliptical(10 - wide, 9), far = const Radius.circular(9);
    final inner = RRect.fromRectAndCorners(
      Rect.fromLTRB(rtl ? 1 : wide, 1, size.width - (rtl ? wide : 1), size.height - 1),
      topLeft: rtl ? far : near,
      bottomLeft: rtl ? far : near,
      topRight: rtl ? near : far,
      bottomRight: rtl ? near : far,
    );
    canvas.drawRRect(inner, Paint()..color = fill);
    canvas.drawDRRect(outer, inner, Paint()..color = line);
    if (start != null) {
      // the start's side: from the card's outer corners to the corners of what is inside it
      final x = rtl ? size.width : 0.0, ix = rtl ? size.width - wide : wide;
      canvas.save();
      canvas.clipPath(
        Path()
          ..moveTo(x, 0)
          ..lineTo(ix, 1)
          ..lineTo(ix, size.height - 1)
          ..lineTo(x, size.height)
          ..close(),
      );
      canvas.drawDRRect(outer, inner, Paint()..color = start!);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_CardFrame old) => old.fill != fill || old.line != line || old.start != start || old.direction != direction;
}
