// «الأحكام الملوّنة»: the hukums of tajweed coloured on the page, chosen by topic, by category or one by one
// (the web app's #opt-tjrules and tjPaintTree()). It stands under the switch of tajweed while that one works, folded to a row that says
// what is chosen («المقترح», «كل الأحكام», «لا شيء» or «اختيارك»). Measures are the
// web app's after its card was set right on a phone (18 Dec 2026: the title on a line of its own, the three buttons
// and the list under it at the card's full width, the explanation under the title).
part of 'settings_sheet.dart';

class _TajweedRules extends StatelessWidget {
  const _TajweedRules({
    required this.rules,
    required this.colors,
    required this.chosen,
    required this.openTopics,
    required this.openKinds,
    required this.title,
    required this.info,
    required this.onChosen,
    required this.onOpen,
    required this.open,
    required this.onFold,
  });

  /// The hukums as the site names them; nothing while they are being read, and an error when they could not be.
  final AsyncSnapshot<TajweedRules> rules;
  final MobinColors colors;
  final Set<String> chosen;

  /// The topics whose categories are shown, and the categories whose kinds are.
  final Set<String> openTopics, openKinds;

  /// The card's name with its «i», and its explanation when that is open.
  final Widget title;
  final String? info;
  final ValueChanged<Set<String>> onChosen;

  /// The list is shown, or folded to its row; and a press on the row.
  final bool open;
  final VoidCallback onFold;

  /// What is chosen, in a word.
  String get _now {
    final m = rules.data;
    if (m == null) return '';
    if (chosen.isEmpty) return 'لا شيء';
    if (chosen.length == m.hukums.length) return 'كل الأحكام';
    final def = m.suggested;
    return chosen.length == def.length && chosen.containsAll(def) ? 'المقترح' : 'اختيارك';
  }

  /// A topic ("t:madd") or a category's kinds ("c:madd-tabee") was opened or closed.
  final ValueChanged<String> onOpen;

  static const explanation = 'اختر ما يُلوَّن من الأحكام، أو حكمًا واحدًا كالقلقلة لتتدرّب على تتبّعه. وأسماء الألوان في نافذة الآية ← تبويب «التجويد» ← «ألوان التجويد».';

  TextStyle get _ui => TextStyle(fontFamily: 'IBM Plex Sans Arabic', color: colors.ink, fontWeight: FontWeight.w400);

  /// 0 none, 1 some, 2 all of [ids] are chosen.
  int _state(Iterable<String> ids) {
    var n = 0, of = 0;
    for (final id in ids) {
      of++;
      if (chosen.contains(id)) n++;
    }
    return n == 0 ? 0 : (n == of ? 2 : 1);
  }

  /// A press on a box: one that was not full becomes full, a full one empty (a browser's own checkbox).
  void _turn(Iterable<String> ids, int state) => onChosen(state == 2 ? chosen.difference({...ids}) : {...chosen, ...ids});

  Widget _quick(String key, String name, Set<String> Function(TajweedRules m) what) => Semantics(
    button: true,
    label: name,
    excludeSemantics: true,
    child: GestureDetector(
      key: ValueKey('tj-$key'),
      behavior: HitTestBehavior.opaque,
      onTap: rules.data == null ? null : () => onChosen(what(rules.data!)),
      child: Container(
        height: 33,
        padding: const EdgeInsets.symmetric(horizontal: 11),
        decoration: BoxDecoration(
          color: colors.paper,
          border: Border.all(color: colors.line),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Center(widthFactor: 1, child: ExactText(name, style: _ui.copyWith(fontSize: 13.5), lineHeight: 21, hug: true)),
      ),
    ),
  );

  /// A box and what it chooses: a press anywhere on them turns the box.
  Widget _label(String key, String name, int state, Iterable<String> ids, {required double size, required double line, String? swatch, FontWeight weight = FontWeight.w400, bool wide = true}) {
    final text = ExactText(
      name,
      style: _ui.copyWith(fontSize: size, fontWeight: weight),
      lineHeight: line,
      hug: true,
      onPoint: true,
    );
    return Semantics(
      checked: state == 2,
      mixed: state == 1,
      label: name,
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey('tj-$key'),
        behavior: HitTestBehavior.opaque,
        onTap: () => _turn(ids, state),
        child: Row(
          mainAxisSize: wide ? MainAxisSize.max : MainAxisSize.min,
          children: [
            // (a browser sets the box, the sample and the line of writing each on a whole point by itself)
            OnPoint(
              child: CustomPaint(size: const Size(20, 20), painter: _CheckBox(state, colors)),
            ),
            SizedBox(width: swatch == null && !wide ? 10 : 8),
            if (swatch != null) ...[
              // (the web app's sample sits a little under the middle of its line: a third of the letter's size)
              Padding(
                padding: const EdgeInsets.only(top: 4.35),
                child: OnPoint(
                  child: Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: tjColor(swatch, dark: colors.dark),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ],
            if (wide) Flexible(child: text) else text,
          ],
        ),
      ),
    );
  }

  Widget _dashed(Widget child) => CustomPaint(
    painter: _Dashes(colors.line),
    child: Padding(padding: const EdgeInsets.only(top: 1), child: child),
  );

  Widget _topic(TajweedRules m, ({String id, String name}) t) {
    final cats = [
      for (final c in m.cats)
        if (c.topic == t.id) c,
    ];
    if (cats.isEmpty) return const SizedBox();
    final open = openTopics.contains(t.id), ids = [for (final h in m.ofTopic(t.id)) h.id];
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Container(
        decoration: BoxDecoration(
          color: colors.paper,
          border: Border.all(color: colors.line),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // the topic: its box chooses all of it, the rest of its row opens and closes it
            Semantics(
              button: true,
              expanded: open,
              label: t.name,
              child: GestureDetector(
                key: ValueKey('tj-topic-${t.id}'),
                behavior: HitTestBehavior.opaque,
                onTap: () => onOpen('t:${t.id}'),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  child: SizedBox(
                    height: 22,
                    child: Row(
                      children: [
                        _label('t-${t.id}', t.name, _state(ids), ids, size: 15, line: 22, weight: FontWeight.w700, wide: false),
                        const Spacer(),
                        ExcludeSemantics(
                          child: CustomPaint(size: const Size(7.53, 22), painter: _Arrow(open, colors.muted)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (open)
              for (final c in cats) ..._category(m, c),
          ],
        ),
      ),
    );
  }

  List<Widget> _category(TajweedRules m, TjCat c) {
    final kinds = m.of(c), ids = [for (final h in kinds) h.id], more = kinds.length > 1, shown = more && openKinds.contains(c.id);
    return [
      _dashed(
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            children: [
              Expanded(child: _label('c-${c.id}', c.name, _state(ids), ids, size: 14.5, line: 22, swatch: c.id)),
              if (more) ...[
                const SizedBox(width: 8),
                Semantics(
                  button: true,
                  expanded: shown,
                  label: '${shown ? 'إخفاء الأنواع' : 'أنواعه'}: ${c.name}',
                  excludeSemantics: true,
                  child: GestureDetector(
                    key: ValueKey('tj-more-${c.id}'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onOpen('c:${c.id}'),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(4, 10, 4, 4),
                      child: ExactText(shown ? 'إخفاء الأنواع' : 'أنواعه', style: _ui.copyWith(fontSize: 12.5, color: colors.accent), lineHeight: 19, hug: true),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      if (shown)
        for (final h in kinds)
          _dashed(Padding(padding: const EdgeInsetsDirectional.fromSTEB(40, 6, 12, 6), child: _label('h-${h.id}', h.name, chosen.contains(h.id) ? 2 : 0, [h.id], size: 14, line: 21))),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final m = rules.data;
    return _card(
      key: const ValueKey('opt-tjrules'),
      colors,
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Folded(key: const ValueKey('tj-open'), title: title, now: _now, open: open, colors: colors, label: 'الأحكام الملوّنة', onTap: onFold),
          if (info != null) ...[
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: ExactText(info!, style: _ui.copyWith(fontSize: 12.5, color: colors.muted), lineHeight: 21.25, onPoint: true),
            ),
          ],
          if (open) ...[
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _quick('def', 'المقترح', (m) => m.suggested),
                  _quick('all', 'كل الأحكام', (m) => {for (final h in m.hukums) h.id}),
                  _quick('none', 'لا شيء', (m) => {}),
                ],
              ),
            ),
            const SizedBox(height: 4),
            if (m == null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: ExactText(rules.hasError ? 'تعذّر تحميل الأحكام.' : 'جارٍ تحميل الأحكام…', style: _ui.copyWith(fontSize: 12.5, color: colors.muted), lineHeight: 21.25),
              )
            else
              for (final t in m.topics) _topic(m, t),
          ],
        ],
      ),
    );
  }
}

/// «طريقة التلوين»: the app's own colours («ألوان مبين»: a colour to each hukum chosen) or the way a printed
/// tajweed mushaf colours, with that mushaf's legend under the choice: each of its colours beside its name, so that a
/// colour is never the only sign (the web app's #opt-tjscheme and tjPaintScheme()). The web app's choice is a
/// browser's own list; here the ways stand one under another, the one chosen with a full circle.
class _TajweedScheme extends StatelessWidget {
  const _TajweedScheme({
    super.key,
    required this.schemes,
    required this.colors,
    required this.chosen,
    required this.title,
    required this.info,
    required this.onChosen,
    required this.open,
    required this.onOpen,
    this.off = const {},
    this.onOff,
  });

  /// The ways as the site names them; nothing while they are being read, and an error when they could not be.
  final AsyncSnapshot<List<TjScheme>> schemes;
  final MobinColors colors;

  /// The way chosen, by its id: "" for the app's own colours.
  final String chosen;
  final Widget title;
  final String? info;
  final ValueChanged<String> onChosen;

  /// The ways are shown, or folded to the row that names the chosen one; and a press on the row.
  final bool open;
  final VoidCallback onOpen;

  /// The names of the chosen way's legend lines that are switched off, and what is told when the reader turns one
  /// (or all of them): the page then wears only the colours left on.
  final Set<String> off;
  final ValueChanged<Set<String>>? onOff;

  static const explanation =
      '«ألوان مبين» تلوّن الأحكام التي تختارها أنت، لكل حكم لون. والطرق الأخرى تلوّن كما يلوّن مصحف مطبوع معروف، بألوانه ودليله، كما أعدّها موقع quran.ws وراجعها على نسخ من تلك المصاحف. وفي كل طريقة تختار من ألوانها ما يظهر في الصفحة.';
  static const how = 'اختر ما يُلوَّن من ألوان هذه الطريقة، أو لونًا واحدًا كالقلقلة لتتدرّب على تتبّعه.';

  Widget _quick(String key, String name, Set<String> what) => Semantics(
    button: true,
    label: name,
    excludeSemantics: true,
    child: GestureDetector(
      key: ValueKey('tjs-$key'),
      behavior: HitTestBehavior.opaque,
      onTap: () => onOff?.call(what),
      child: Container(
        height: 33,
        padding: const EdgeInsets.symmetric(horizontal: 11),
        decoration: BoxDecoration(
          color: colors.paper,
          border: Border.all(color: colors.line),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Center(widthFactor: 1, child: ExactText(name, style: _ui.copyWith(fontSize: 13.5), lineHeight: 21, hug: true)),
      ),
    ),
  );

  TextStyle get _ui => TextStyle(fontFamily: 'IBM Plex Sans Arabic', color: colors.ink, fontWeight: FontWeight.w400);

  Widget _way(String id, String name, bool on) => Semantics(
    inMutuallyExclusiveGroup: true,
    checked: on,
    label: name,
    excludeSemantics: true,
    child: GestureDetector(
      key: ValueKey('tjs-$id'),
      behavior: HitTestBehavior.opaque,
      onTap: on ? onOpen : () => onChosen(id),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            OnPoint(
              child: CustomPaint(size: const Size(20, 20), painter: _RadioDot(on, colors)),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: ExactText(name, style: _ui.copyWith(fontSize: 14, fontWeight: on ? FontWeight.w600 : FontWeight.w400), lineHeight: 21, hug: true, onPoint: true),
            ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final list = schemes.data, sc = list?.where((x) => x.id == chosen).firstOrNull;
    return _card(
      key: const ValueKey('opt-tjscheme'),
      colors,
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Folded(key: const ValueKey('tjs-open'), title: title, now: sc?.short ?? 'ألوان مبين', open: open, colors: colors, label: 'طريقة التلوين', onTap: onOpen),
          if (info != null) ...[
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: ExactText(info!, style: _ui.copyWith(fontSize: 12.5, color: colors.muted), lineHeight: 21.25, onPoint: true),
            ),
          ],
          if (open) ...[
            const SizedBox(height: 4),
            _way('', 'ألوان مبين', sc == null),
            if (list == null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: ExactText(schemes.hasError ? 'تعذّر تحميل طرق التلوين الأخرى.' : 'جارٍ تحميل طرق التلوين…', style: _ui.copyWith(fontSize: 12.5, color: colors.muted), lineHeight: 21.25),
              )
            else
              for (final x in list) _way(x.id, x.short, x.id == sc?.id),
          ],
          if (sc != null) ...[
            const SizedBox(height: 6),
            CustomPaint(
              painter: _Dashes(colors.line),
              child: Padding(
                padding: const EdgeInsets.only(top: 9),
                child: Column(
                  key: const ValueKey('tjs-legend'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ExactText(sc.name, style: _ui.copyWith(fontSize: 14.5, fontWeight: FontWeight.w600), lineHeight: 22, onPoint: true),
                    const SizedBox(height: 2),
                    ExactText(how, style: _ui.copyWith(fontSize: 13.5, color: colors.muted), lineHeight: 22, onPoint: true),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _quick('all', 'كل الألوان', const {}),
                        _quick('none', 'لا شيء', {for (final l in sc.legend) l.label}),
                      ],
                    ),
                    const SizedBox(height: 4),
                    // a line of the legend: whether the page wears its colour now (a box to press), the colour's sample
                    // (left empty, with a broken line round it, when it is off) and its name
                    for (final (n, l) in sc.legend.indexed)
                      Semantics(
                        checked: !off.contains(l.label),
                        label: l.label,
                        excludeSemantics: true,
                        child: GestureDetector(
                          key: ValueKey('tjs-l-$n'),
                          behavior: HitTestBehavior.opaque,
                          onTap: () => onOff?.call(off.contains(l.label) ? off.difference({l.label}) : {...off, l.label}),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 5),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                OnPoint(
                                  child: CustomPaint(size: const Size(20, 20), painter: _CheckBox(off.contains(l.label) ? 0 : 2, colors)),
                                ),
                                const SizedBox(width: 8),
                                Padding(
                                  padding: const EdgeInsets.only(top: 3),
                                  child: OnPoint(
                                    child: CustomPaint(
                                      size: const Size(14, 14),
                                      painter: TjSample(tjColor(sc.classes[l.classes.first], dark: colors.dark) ?? colors.ink, !off.contains(l.label), MediaQuery.devicePixelRatioOf(context)),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: ExactText(l.label, style: _ui.copyWith(fontSize: 14, fontWeight: FontWeight.w600), lineHeight: 21, hug: true, onPoint: true),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 6),
                    ExactText(sc.note, style: _ui.copyWith(fontSize: 12.5, color: colors.muted), lineHeight: 21.25, onPoint: true),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A choice of one among several, 20 points: a ring, with a full dot inside it when it is the one chosen.
class _RadioDot extends CustomPainter {
  const _RadioDot(this.on, this.colors);
  final bool on;
  final MobinColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final mid = size.center(Offset.zero);
    canvas.drawCircle(
      mid,
      9,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = on ? 2 : 1.5
        ..color = on ? colors.accent : (colors.dark ? const Color(0xFF858585) : const Color(0xFF767676)),
    );
    if (on) canvas.drawCircle(mid, 5, Paint()..color = colors.accent);
  }

  @override
  bool shouldRepaint(_RadioDot old) => old.on != on || old.colors != colors;
}

/// A browser's own checkbox, 20 points: empty (a grey line round a white ground), full (the accent colour with a
/// tick) or partly full (the accent colour with a dash), by day and by night as Chrome draws them.
class _CheckBox extends CustomPainter {
  const _CheckBox(this.state, this.colors);
  final int state;
  final MobinColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final box = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(2));
    final ground = colors.dark ? const Color(0xFF3B3B3B) : const Color(0xFFFFFFFF);
    if (state == 0) {
      canvas.drawRRect(box, Paint()..color = colors.dark ? const Color(0xFF858585) : const Color(0xFF767676));
      canvas.drawRRect(box.deflate(1), Paint()..color = ground);
      return;
    }
    canvas.drawRRect(box, Paint()..color = colors.accent);
    final sign = Paint()..color = ground;
    if (state == 1) {
      canvas.drawRRect(RRect.fromLTRBR(3.5, 8.5, 16.5, 11.5, const Radius.circular(1)), sign);
      return;
    }
    final w = size.width, h = size.height;
    canvas.drawPath(
      Path()
        ..moveTo(w * .2, h / 2)
        ..relativeLineTo(w * .2, h * .2)
        ..lineTo(w * .8, h * .2),
      sign
        ..style = PaintingStyle.stroke
        ..strokeWidth = h * .16,
    );
  }

  @override
  bool shouldRepaint(_CheckBox old) => old.state != state || old.colors != colors;
}

/// The small arrow at the end of a topic's row: down while it is closed, up while it is open (the web app's ▾ and ▴,
/// drawn so that it is the same on every device).
class _Arrow extends CustomPainter {
  const _Arrow(this.up, this.color);
  final bool up;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final mid = size.width / 2;
    final path = up
        ? (Path()
            ..moveTo(mid, 8.2)
            ..lineTo(mid + 3.65, 15.72)
            ..lineTo(mid - 3.65, 15.72))
        : (Path()
            ..moveTo(mid - 3.6, 8.37)
            ..lineTo(mid + 3.6, 8.37)
            ..lineTo(mid, 15.65));
    canvas.drawPath(path..close(), Paint()..color = color);
  }

  @override
  bool shouldRepaint(_Arrow old) => old.up != up || old.color != color;
}
