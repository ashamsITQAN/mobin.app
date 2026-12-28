// The index window: the surahs (each juz a section whose title stays in view, with a card for each surah that begins in
// it), the thirty juz, and the sixty hizb with their quarters; and «صفحة | آية»: a box to go to a page by its number, or
// to an ayah by its surah and number (Ahmad's choice, 20 Dec 2026).
// The sizes, colours and words are the web app's (#index, paintIndex in public/index.html).
import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../audio/span.dart';
import '../data/ayat.dart';
import '../data/meta.dart';
import '../data/store.dart';
import '../ui/colors.dart';
import '../ui/exact_text.dart';
import '../ui/icons.dart';
import '../ui/window.dart' show ChoiceBox;

enum IndexTab { surah, juz, hizb }

class IndexSheet extends StatefulWidget {
  const IndexSheet({
    super.key,
    required this.meta,
    required this.ayat,
    required this.colors,
    required this.page,
    required this.tab,
    required this.onTab,
    required this.onJump,
    required this.onClose,
    this.store,
    this.onChoices,
    this.onListen,
  });
  final Meta meta;
  final AyatSource ayat;
  final MobinColors colors;

  /// The page being read: its surah, juz and hizb are the ones marked and brought to the middle.
  final int page;
  final IndexTab tab;
  final ValueChanged<IndexTab> onTab;

  /// Go to a page; and the ayah a juz, a hizb or a quarter begins with, where there is one.
  final void Function(int page, [String? ayah]) onJump;
  final VoidCallback onClose;

  /// Where «صفحة | آية» keeps its choice (the web app's idxgo).
  final Store? store;

  /// Opens a list of choices (the surahs) over the window.
  final void Function(String title, List<(String, String)> choices, String chosen, ValueChanged<String> onPick)? onChoices;

  /// The listening button at the end of a line: a surah, or a stretch of the mushaf.
  final void Function(int? surah, Span? span)? onListen;

  @override
  State<IndexSheet> createState() => _IndexSheetState();
}

class _IndexSheetState extends State<IndexSheet> {
  late final _number = TextEditingController(text: '${widget.page}');
  final _ayahNo = TextEditingController();
  late bool _byAyah = widget.store?.get('idxgo', 'page') == 'ayah';

  /// The surah offered: the one the page being read begins with.
  late int _sura = meta.pages.where((p) => p.page == widget.page).firstOrNull?.surahs.first ?? 1;
  bool _bad = false; // an ayah number the surah has not
  final _here = GlobalKey();
  final _scroll = ScrollController();

  MobinColors get c => widget.colors;
  Meta get meta => widget.meta;

  @override
  void initState() {
    super.initState();
    _settle();
  }

  @override
  void didUpdateWidget(IndexSheet old) {
    super.didUpdateWidget(old);
    if (old.tab != widget.tab) _settle();
  }

  @override
  void dispose() {
    _number.dispose();
    _ayahNo.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// The list opens with the place being read in its middle; a juz and a hizb are named by words read once from a file.
  void _settle() {
    if (widget.tab != IndexTab.surah && widget.ayat.ready == null) {
      widget.ayat.load().then((_) {
        if (mounted) setState(_centre);
      }, onError: (_) {});
    }
    _centre();
  }

  /// Brings the marked card to the middle of the list, as far as the list's ends allow (the web's scrollIntoView with
  /// block: "center"). Flutter reckons a card under a title that stays at the top as beginning below that title, by the
  /// title's height: in the list of surahs that height is given back, so the card's own middle is the one in the middle.
  void _centre() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!_scroll.hasClients) return;
    final at = _here.currentContext?.findRenderObject(), p = _scroll.position;
    if (at == null) return _scroll.jumpTo(0);
    final reveal = RenderAbstractViewport.of(at).getOffsetToReveal(at, .5).offset + (widget.tab == IndexTab.surah ? _JuzHead.height : 0);
    _scroll.jumpTo(reveal.clamp(p.minScrollExtent, p.maxScrollExtent));
  });

  void _submit() {
    final n = int.tryParse(westernDigits(_number.text));
    if (n != null && n >= meta.first && n <= meta.last) widget.onJump(n);
  }

  void _mode(bool ayah) {
    widget.store?.set('idxgo', ayah ? 'ayah' : 'page');
    setState(() => _byAyah = ayah);
  }

  /// The ayah asked: its page opens with the ayah shaded; a number the surah has not says so under the row.
  Future<void> _submitAyah() async {
    final a = int.tryParse(westernDigits(_ayahNo.text)) ?? 0;
    if (a < 1 || a > meta.surahs[_sura]!.ayahs) return setState(() => _bad = true);
    final Ayat ayat;
    try {
      ayat = await widget.ayat.load();
    } catch (_) {
      return;
    }
    final at = ayat.place(meta, _sura, a);
    if (at != null && mounted) widget.onJump(at.page, at.key);
  }

  // ---------- the pieces ----------

  TextStyle get _ui => TextStyle(fontFamily: 'IBM Plex Sans Arabic', color: c.ink);
  TextStyle get _naskh => TextStyle(fontFamily: 'Amiri', color: c.ink);

  Widget _tap({required VoidCallback onTap, required Widget child, double radius = 12, String? label, Key? key}) => Semantics(
    key: key,
    button: true,
    label: label,
    child: Material(
      type: MaterialType.transparency,
      child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(radius), splashFactory: NoSplash.splashFactory, highlightColor: c.tint, child: child),
    ),
  );

  /// «صفحة | آية»: the web app's .seg, the one chosen in the accent.
  Widget _seg() => Container(
    height: 31,
    decoration: BoxDecoration(
      border: Border.all(color: c.line),
      borderRadius: BorderRadius.circular(8),
    ),
    clipBehavior: Clip.antiAlias,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, (ayah, name)) in [(false, 'صفحة'), (true, 'آية')].indexed)
          Semantics(
            button: true,
            selected: ayah == _byAyah,
            label: name,
            excludeSemantics: true,
            child: GestureDetector(
              key: ValueKey('idx-mode-${ayah ? 'ayah' : 'page'}'),
              behavior: HitTestBehavior.opaque,
              onTap: () => _mode(ayah),
              child: Container(
                height: 29,
                padding: const EdgeInsets.symmetric(horizontal: 7),
                decoration: BoxDecoration(
                  color: ayah == _byAyah ? c.accent : c.paper,
                  border: i == 0 ? null : BorderDirectional(start: BorderSide(color: c.line)),
                ),
                child: Center(
                  widthFactor: 1,
                  child: Text(
                    name,
                    style: _ui.copyWith(fontSize: 13, height: 19 / 13, color: ayah == _byAyah ? c.panel : c.ink),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );

  /// «سورة [٢ البقرة] آية [ ] انتقال», and under it the surah's ayat (or that it has no ayah of the number written).
  Widget _ayahRow(TextStyle small) {
    final x = meta.surahs[_sura]!, choices = [for (final k in meta.surahs.keys.toList()..sort()) ('$k', '${ar(k)} ${meta.surahs[k]!.name}')];
    final hint = '${_bad ? 'لا توجد في سورة ${x.name} آية بهذا الرقم. ' : ''}آيات سورة ${x.name}: من ١ إلى ${ar(x.ayahs)}. ويمكنك أن تكتب في البحث: ${x.name} ${ar(x.ayahs < 5 ? x.ayahs : 5)}';
    return Padding(
      key: const ValueKey('idx-ayah'),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 37,
            child: Row(
              children: [
                Text('سورة', style: small),
                const SizedBox(width: 8),
                Expanded(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 300),
                    child: ChoiceBox(
                      key: const ValueKey('idx-sura'),
                      shown: '${ar(_sura)} ${x.name}',
                      label: 'السورة',
                      colors: c,
                      height: 37,
                      size: 14,
                      line: 21,
                      onTap: () => widget.onChoices?.call(
                        'السورة',
                        choices,
                        '$_sura',
                        (v) => setState(() {
                          _sura = int.parse(v);
                          _bad = false;
                        }),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text('آية', style: small),
                const SizedBox(width: 8),
                Container(
                  width: 56,
                  height: 33,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: c.paper,
                    border: Border.all(color: c.line),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Semantics(
                    label: 'رقم الآية',
                    child: TextField(
                      key: const ValueKey('idx-ayn'),
                      controller: _ayahNo,
                      textDirection: TextDirection.ltr,
                      textAlign: TextAlign.center,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.go,
                      inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[0-9٠-٩۰-۹]')), LengthLimitingTextInputFormatter(3)],
                      onSubmitted: (_) => _submitAyah(),
                      cursorColor: c.accent,
                      style: small,
                      decoration: const InputDecoration.collapsed(hintText: null),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _tap(
                  key: const ValueKey('idx-ayah-go'),
                  onTap: _submitAyah,
                  radius: 8,
                  child: Ink(
                    height: 33,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: c.paper,
                      border: Border.all(color: c.line),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Center(widthFactor: 1, child: Text('انتقال', style: small)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Semantics(
            liveRegion: true,
            child: Text(
              hint,
              key: const ValueKey('idx-ayh'),
              style: _ui.copyWith(fontSize: 12.5, height: 19 / 12.5, color: _bad ? c.ink : c.muted, fontWeight: _bad ? FontWeight.w600 : FontWeight.w400),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pageBox(int page, {bool boxed = true}) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
    decoration: boxed
        ? BoxDecoration(
            color: c.panel,
            border: Border.all(color: c.line),
            borderRadius: BorderRadius.circular(6),
          )
        : null,
    child: Text('ص ${ar(page)}', style: _ui.copyWith(fontSize: 12, height: 1.5, color: c.muted)),
  );

  Widget _pill(String text, {bool now = false}) => Container(
    height: 20,
    padding: const EdgeInsets.symmetric(horizontal: 8),
    decoration: BoxDecoration(
      border: Border.all(color: now ? c.accent : c.line, width: now ? 1.5 : 1),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Center(
      widthFactor: 1,
      child: Text(
        text,
        style: _ui.copyWith(fontSize: 12, height: 1, color: now ? c.accent : c.muted, fontWeight: now ? FontWeight.w600 : FontWeight.w400),
      ),
    ),
  );

  /// A card: its number in a ring, its name with a line under it, and its page.
  Widget _card({Key? key, required int n, required String title, required Widget under, required int page, bool marked = false, required VoidCallback onTap}) => _tap(
    key: key,
    onTap: onTap,
    child: Ink(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: marked ? c.tint : c.paper,
        border: Border.all(color: marked ? c.accent : c.line, width: marked ? 2 : 1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: c.banner,
              shape: BoxShape.circle,
              border: Border.all(color: c.mark, width: 1.5),
            ),
            child: Text(ar(n), style: _naskh.copyWith(fontSize: 15, color: c.mark)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ExactText(title, style: _naskh.copyWith(fontSize: 19), lineHeight: 19 * 1.45),
                under,
              ],
            ),
          ),
          const SizedBox(width: 10),
          _pageBox(page),
        ],
      ),
    ),
  );

  /// A line of the index with the listening button at its end (Ahmad, 28 Dec 2026).
  Widget _heard(Widget line, String key, String name, {int? surah, Span Function()? span}) => Row(
    children: [
      Expanded(child: line),
      const SizedBox(width: 7),
      Semantics(
        button: true,
        label: 'استمع إلى $name',
        excludeSemantics: true,
        child: GestureDetector(
          key: ValueKey('hear-$key'),
          behavior: HitTestBehavior.opaque,
          onTap: () => widget.onListen?.call(surah, span?.call()),
          child: Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: c.panel,
              border: Border.all(color: c.accent, width: 1.5),
              borderRadius: BorderRadius.circular(11),
            ),
            child: MobinIcon.listen.draw(22, c.accent, stroke: 2 * 22 / 24),
          ),
        ),
      ),
    ],
  );

  Widget _opener(String key, {int words = 5, Color? color, double height = 1.45}) => ExactText(
    Ayat.opener(meta, widget.ayat.ready, key, words),
    style: _naskh.copyWith(fontSize: 13.5, color: color ?? c.muted),
    lineHeight: 13.5 * height,
  );

  // ---------- the three lists ----------

  /// The juz a surah begins in: the last juz that begins at or before the surah's first ayah.
  int _juzOf(int surah) {
    var j = meta.juz.first.n;
    for (final d in meta.juz) {
      if (d.surah < surah || (d.surah == surah && d.verse <= 1)) j = d.n;
    }
    return j;
  }

  List<Widget> _surahs() {
    final here = meta.page(widget.page).surahs;
    var first = true; // (the first of the marked ones is the one brought to the middle)
    final slivers = <Widget>[const SliverToBoxAdapter(child: SizedBox(height: 8))];
    for (final d in meta.juz) {
      void go() => widget.onJump(d.page, d.ayah);
      final under = <Widget>[
        if (d.verse > 1)
          _tap(
            onTap: go,
            radius: 8,
            child: Container(
              height: 19,
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(
                'يبدأ في أثناء ${meta.surahName(d.surah)} من الآية ${ar(d.verse)}',
                style: _ui.copyWith(fontSize: 12.5, height: 19 / 12.5, color: c.muted, decoration: TextDecoration.underline, decorationStyle: TextDecorationStyle.dotted, decorationColor: c.muted),
              ),
            ),
          ),
        for (final s in meta.surahs.values.where((s) => _juzOf(s.number) == d.n))
          () {
            final marked = here.contains(s.number), key = marked && first ? _here : null;
            if (marked) first = false;
            return _heard(
              _card(
                key: key,
                n: s.number,
                title: 'سورة ${s.name}',
                page: s.page,
                marked: marked,
                onTap: () => widget.onJump(s.page),
                under: Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Wrap(spacing: 4, runSpacing: 4, children: [_pill(s.place), _pill('${ar(s.ayahs)} آية'), if (marked) _pill('أنت هنا', now: true)]),
                ),
              ),
              'surah-${s.number}',
              'سورة ${s.name}',
              surah: s.number,
            );
          }(),
      ];
      slivers.add(
        SliverMainAxisGroup(
          slivers: [
            SliverPersistentHeader(pinned: true, delegate: _JuzHead(d, c, go)),
            SliverToBoxAdapter(
              child: Column(
                children: [for (final w in under) Padding(padding: const EdgeInsets.only(top: 8), child: w)],
              ),
            ),
          ],
        ),
      );
      slivers.add(SliverToBoxAdapter(child: SizedBox(height: d == meta.juz.last ? 14 : 8)));
    }
    return slivers;
  }

  List<Widget> _parts(IndexTab tab) {
    final at = meta.page(widget.page), list = tab == IndexTab.juz ? meta.juz : meta.hizb, hereN = tab == IndexTab.juz ? at.juz : at.hizb;
    final hereRub = meta.rub.lastWhere((r) => r.page <= widget.page, orElse: () => meta.rub.first);
    const names = ['', 'الربع الأول', 'ربع الحزب', 'نصف الحزب', 'ثلاثة أرباع الحزب'], places = ['', 'الأول', 'الثاني', 'الثالث', 'الرابع'];
    final rubs = [...meta.rub]..sort((a, b) => a.hizb != b.hizb ? a.hizb - b.hizb : a.n - b.n);
    final rows = <Widget>[];
    for (final (i, d) in list.indexed) {
      final name = '${tab == IndexTab.juz ? 'الجزء' : 'الحزب'} ${ar(d.n)}';
      rows.add(
        Padding(
          padding: EdgeInsets.only(top: d == list.first ? 8 : 8),
          child: _heard(
            _card(key: d.n == hereN ? _here : null, n: d.n, title: name, page: d.page, onTap: () => widget.onJump(d.page, d.ayah), under: _opener(d.ayah)),
            '${tab.name}-${d.n}',
            name,
            span: () => Span.part(meta, name, list, i),
          ),
        ),
      );
      if (tab != IndexTab.hizb) continue;
      // the quarters of this hizb, each with its opening and its place in the hizb (the first opens as the hizb does, said
      // above: its line is there to be heard by itself)
      final quarters = rubs.where((r) => r.hizb == d.n).toList();
      if (quarters.isEmpty) continue;
      rows.add(
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 36, bottom: 6),
          child: Column(
            children: [
              for (final r in quarters)
                Padding(
                  padding: EdgeInsets.only(top: r == quarters.first ? 0 : 2),
                  child: _heard(
                    _tap(
                      onTap: () => widget.onJump(r.page, r.ayah),
                      radius: 8,
                      child: Ink(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                        decoration: BoxDecoration(color: hereRub.hizb == r.hizb && hereRub.n == r.n ? c.tint : null, borderRadius: BorderRadius.circular(8)),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 24,
                              child: Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: CustomPaint(size: const Size(16, 16), painter: _Pie(r.n, c.mark)),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  ExactText(names[r.n.clamp(0, 4)], style: _ui.copyWith(fontSize: 13, color: c.muted), lineHeight: 19.5),
                                  if (r.n == 1) ExactText('من مطلع الحزب', style: _naskh.copyWith(fontSize: 13.5), lineHeight: 13.5 * 1.5) else _opener(r.ayah, words: 4, color: c.ink, height: 1.5),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            _pageBox(r.page, boxed: false),
                          ],
                        ),
                      ),
                    ),
                    'rub-${d.n}-${r.n}',
                    'الربع ${places[r.n.clamp(0, 4)]} من الحزب ${ar(d.n)}',
                    span: () => Span.part(meta, 'الربع ${ar(r.n)} من الحزب ${ar(d.n)}', rubs, rubs.indexOf(r)),
                  ),
                ),
            ],
          ),
        ),
      );
    }
    return [SliverToBoxAdapter(child: Column(children: rows)), const SliverToBoxAdapter(child: SizedBox(height: 14))];
  }

  // ---------- the window ----------

  @override
  Widget build(BuildContext context) {
    Widget tab(IndexTab t, String name) {
      final on = widget.tab == t;
      return Semantics(
        button: true,
        selected: on,
        label: name,
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => widget.onTab(t),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            margin: const EdgeInsets.symmetric(horizontal: 1),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: on ? c.accent : const Color(0x00000000), width: 2)),
            ),
            child: Text(
              name,
              style: _ui.copyWith(fontSize: 13.5, height: 21 / 13.5, color: on ? c.accent : c.muted, fontWeight: on ? FontWeight.w600 : FontWeight.w400),
            ),
          ),
        ),
      );
    }

    final small = _ui.copyWith(fontSize: 13, color: c.muted);
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      label: 'الفهرس',
      explicitChildNodes: true,
      child: Container(
        decoration: BoxDecoration(
          color: c.panel,
          border: Border.all(color: c.line),
          borderRadius: BorderRadius.circular(14),
          boxShadow: const [BoxShadow(color: Color.fromRGBO(0, 0, 0, .28), offset: Offset(0, 12), blurRadius: 33.77)],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text('الفهرس', style: _ui.copyWith(fontSize: 18, height: 1.5, fontWeight: FontWeight.w600)),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    height: _byAyah ? 31 : 33,
                    child: Row(
                      children: [
                        _seg(),
                        if (!_byAyah) ...[
                          const SizedBox(width: 6),
                          Container(
                            width: 46, // (narrower than before «صفحة | آية», so the title keeps its room on a phone)
                            height: 33,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: c.paper,
                              border: Border.all(color: c.line),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Semantics(
                              label: 'صفحة',
                              child: TextField(
                                controller: _number,
                                textDirection: TextDirection.ltr,
                                textAlign: TextAlign.center,
                                keyboardType: TextInputType.number,
                                textInputAction: TextInputAction.go,
                                inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[0-9٠-٩۰-۹]')), LengthLimitingTextInputFormatter(4)],
                                onSubmitted: (_) => _submit(),
                                cursorColor: c.accent,
                                style: small,
                                decoration: const InputDecoration.collapsed(hintText: null),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          _tap(
                            onTap: _submit,
                            radius: 8,
                            child: Ink(
                              height: 33,
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              decoration: BoxDecoration(
                                color: c.paper,
                                border: Border.all(color: c.line),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Center(widthFactor: 1, child: Text('انتقال', style: small)),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  _tap(
                    onTap: widget.onClose,
                    radius: 8,
                    label: 'إغلاق الفهرس',
                    child: Ink(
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
                ],
              ),
            ),
            if (_byAyah) _ayahRow(small),
            Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 11),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: c.line)),
              ),
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [tab(IndexTab.surah, 'السور'), tab(IndexTab.juz, 'الأجزاء'), tab(IndexTab.hizb, 'الأحزاب')]),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: CustomScrollView(
                  controller: _scroll,
                  scrollCacheExtent: const ScrollCacheExtent.pixels(40000), // the whole list is measured at once, so the place being read can be brought to the middle
                  slivers: widget.tab == IndexTab.surah ? _surahs() : _parts(widget.tab),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// «الجزء ٣ … من ص ٤٢»: the title of a juz, which stays at the top while its surahs pass under it.
class _JuzHead extends SliverPersistentHeaderDelegate {
  _JuzHead(this.juz, this.colors, this.onTap);
  final Division juz;
  final MobinColors colors;
  final VoidCallback onTap;

  static const height = 36.0;

  @override
  double get minExtent => height;
  @override
  double get maxExtent => height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    final c = colors;
    return Semantics(
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: height,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: Color.lerp(c.panel, c.mark, .12),
            border: Border.all(color: Color.lerp(c.line, c.mark, .45)!),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                'الجزء ${ar(juz.n)}',
                style: TextStyle(fontFamily: 'IBM Plex Sans Arabic', fontSize: 14.5, fontWeight: FontWeight.w600, color: c.mark),
              ),
              Text(
                'من ص ${ar(juz.page)}',
                style: TextStyle(fontFamily: 'IBM Plex Sans Arabic', fontSize: 12, color: c.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(_JuzHead old) => old.juz != juz || old.colors != colors;
}

/// A ring with a quarter, a half or three quarters of it filled: how far into the hizb this quarter falls.
class _Pie extends CustomPainter {
  _Pie(this.quarter, this.color);
  final int quarter;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 16, centre = Offset(8 * k, 8 * k);
    canvas.drawCircle(
      centre,
      6 * k,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4 * k,
    );
    if (quarter < 2) return;
    final sweep = (quarter - 1) * 1.5707963267948966; // from the top, clockwise
    canvas.drawPath(
      Path()
        ..moveTo(centre.dx, centre.dy)
        ..arcTo(Rect.fromCircle(center: centre, radius: 6 * k), -1.5707963267948966, sweep, false)
        ..close(),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_Pie old) => old.quarter != quarter || old.color != color;
}
