// «المحتوى»: which services each window shows, chosen by the kind of place (the web app's #set-content and the
// content part of paintSettings()), and «دون اتصال» as its last kind: what is kept on the phone for use without a
// connection (the web app's paintOffline()). Measures are the web app's at 390 wide: the section's parts 10 apart,
// the kinds in a frame that wraps to a second row with thin lines between, a switch for each service.
part of 'settings_sheet.dart';

/// The kinds of the section, in the web app's order: the Mukhtasar's services, those of each kind of place, and
/// «دون اتصال».
const contentKinds = [('mokhtasar', 'المختصر'), ('word', 'الكلمة'), ('ayah', 'الآية'), ('page', 'الصفحة'), ('surah', 'السورة'), ('offline', 'دون اتصال')];

const _kindTouch = {'word': 'كلمة', 'ayah': 'رأس آية', 'page': 'رقم صفحة', 'surah': 'ترويسة سورة'};
const _levelName = {Level.word: 'الكلمة', Level.ayah: 'الآية', Level.surah: 'السورة', Level.page: 'الصفحة'};

/// What the list of «دون اتصال» shows: each row, how many of its files are behind (null: not kept), and whether any
/// of its files is on the phone.
typedef _OffRows = ({Map<String, dynamic> list, List<(OfflineUnit, int?, bool)> rows, int used});

mixin _ContentTab on State<SettingsSheet> {
  MobinColors get c;
  Store get store;
  TextStyle get _ui;
  Widget _tile(String id, String name, {required bool on, required ValueChanged<bool> onTurn, required List<String> info});
  Widget _note(String text, {double above = 0, double below = 0, Key? key});
  void _change(VoidCallback write);

  /// The kind shown (the web app's setTab: the Mukhtasar first, kept while the app is open).
  String _kind = 'mokhtasar';

  /// The list of «دون اتصال» once read (null with [_offRead] done: no connection).
  _OffRows? _off;
  bool _offRead = false, _offLoading = false;
  String _offSay = '';

  @override
  void initState() {
    super.initState();
    widget.offline?.addListener(_offMoved);
  }

  @override
  void didUpdateWidget(SettingsSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.offline != widget.offline) {
      oldWidget.offline?.removeListener(_offMoved);
      widget.offline?.addListener(_offMoved);
    }
  }

  @override
  void dispose() {
    widget.offline?.removeListener(_offMoved);
    super.dispose();
  }

  void _offMoved() {
    if (mounted) setState(() {});
  }

  Set<String> get _hidden {
    try {
      return {...(jsonDecode(store.get('hidden', '[]')) as List).cast<String>()};
    } catch (_) {
      return {};
    }
  }

  Future<void> _offLoad() async {
    final o = widget.offline, projects = widget.projects;
    if (o == null || !o.can || projects == null || _offLoading) return;
    _offLoading = true;
    _OffRows? got;
    try {
      final list = await o.list(), have = await widget.content.surahHave(), rows = <(OfflineUnit, int?, bool)>[];
      for (final u in o.units(list, projects, old: widget.content.edition != null, have: (s) => have[s])) {
        rows.add((u, await o.stale(list, u), await o.some(u)));
      }
      got = (list: list, rows: rows, used: await o.used());
    } catch (_) {
      got = null;
    }
    _offLoading = false;
    if (mounted) {
      setState(() {
        _off = got;
        _offRead = true;
      });
    }
  }

  Future<void> _offGet(OfflineUnit u) async {
    final o = widget.offline!, list = _off!.list;
    setState(() => _offSay = '');
    final r = await o.pull(list, u).catchError((Object _) => (total: 0, failed: 1));
    await _offLoad();
    if (mounted && r.failed > 0) setState(() => _offSay = 'تعذّر تنزيل بعض الملفات. اضغط «تنزيل» مرة أخرى لإكمالها.');
  }

  Future<void> _offDrop(OfflineUnit u) async {
    await widget.offline!.remove(u);
    await _offLoad();
  }

  List<Widget> _content() {
    final off = _kind == 'offline', tip = !off && store.get('offtip', '1') == '1';
    return [
      if (tip) Padding(padding: const EdgeInsets.only(bottom: 10), child: _offTip()),
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: _Kinds(
          key: const ValueKey('set-sub'),
          colors: c,
          names: [for (final k in contentKinds) k.$2],
          pressed: contentKinds.indexWhere((k) => k.$1 == _kind),
          onPress: (n) => setState(() {
            _kind = contentKinds[n].$1;
            _offSay = '';
          }),
        ),
      ),
      if (!off)
        _note(
          _kind == 'mokhtasar' ? 'مشروعات المختصر في تفسير القرآن الكريم: اللغة وما يظهر منها.' : 'اختر ما يظهر في النافذة عند لمس ${_kindTouch[_kind]}.',
          above: 4,
          key: const ValueKey('set-hint'),
        ),
      if (_kind == 'mokhtasar')
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: _tile(
            'set-rabt-row',
            'إظهار الربط بين الآيات',
            on: store.get('rabt', '1') == '1',
            onTurn: (v) => _change(() => store.set('rabt', v ? '1' : '0')),
            info: const ['يُظهر مع المختصر بيان الربط بين الآية وما قبلها.'],
          ),
        ),
      if (off) const SizedBox(key: ValueKey('set-projects')) else _projects(),
      if (off) _offline(),
    ];
  }

  /// The hint that what the app shows can be kept for use without a connection, until the reader puts it away.
  Widget _offTip() => CustomPaint(
    key: const ValueKey('off-tip'),
    painter: _TipEdge(c.paper, c.line, c.accent, Directionality.of(context)),
    child: Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 9, 11, 9), // (inside its lines: 4 at the start, 1 elsewhere)
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CustomPaint(size: const Size(15.09, 25.2), painter: _DownArrow(c.ink)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ExactText.pieces(
                  const [(true, 'تلميح:'), (false, ' تستطيع تنزيل محتوى التطبيق (التفاسير والمعاني وغيرها) ليعمل دون إنترنت. اضغط «دون اتصال» في الأزرار أدناه، ثم «تنزيل» بجانب ما تريد.')],
                  style: _ui.copyWith(fontSize: 13.5),
                  lineHeight: 21,
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    PlainButton('اذهب إلى «دون اتصال»', key: const ValueKey('off-tip-go'), colors: c, main: true, onTap: () => setState(() => _kind = 'offline')),
                    PlainButton(
                      'لا تُظهر هذا التلميح',
                      key: const ValueKey('off-tip-x'),
                      colors: c,
                      onTap: () => setState(() {
                        store.set('offtip', '0');
                      }),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  /// A switch for each service of the kind shown; a service offered in several languages has one for all of them.
  Widget _projects() {
    final fam = _kind == 'mokhtasar', hidden = _hidden;
    final list = [
      for (final p in widget.projects?.all ?? const <Project>[])
        if (fam ? p.family == 'mokhtasar' : p.level.name == _kind) p,
    ];
    if (list.isEmpty) return _note('لا توجد مشروعات لهذا المستوى.', key: const ValueKey('set-projects'));
    final units = <(String, String, List<Project>)>[];
    for (final p in list) {
      if (p.lang == null) {
        units.add((p.id, p.name + (p.linked ? '' : ' (لم يُربط بعد)'), [p]));
        continue;
      }
      final at = units.indexWhere((u) => u.$1 == 'g-${p.group}');
      final items = at < 0 ? [p] : [...units[at].$3, p], u = ('g-${p.group}', '${p.groupName} (${_ar(items.length)} لغة)', items);
      at < 0 ? units.add(u) : units[at] = u;
    }
    if (fam) {
      for (final (n, u) in units.indexed) {
        final p = u.$3.first;
        units[n] = (u.$1, '${const {'mokhtasar': 'تفسير المختصر', 'objectives': 'مقاصد السور'}[p.group] ?? 'فوائد الصفحات'} · في نافذة ${_levelName[p.level]}', u.$3);
      }
    }
    return Column(
      key: const ValueKey('set-projects'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (n, (key, name, items)) in units.indexed) ...[if (n > 0) const SizedBox(height: 6), _show(key, name, on: items.any((p) => !hidden.contains(p.id)), items: items)],
      ],
    );
  }

  Widget _show(String key, String name, {required bool on, required List<Project> items}) => Semantics(
    container: true,
    toggled: on,
    label: name,
    excludeSemantics: true,
    child: GestureDetector(
      key: ValueKey('show-$key'),
      behavior: HitTestBehavior.opaque,
      onTap: () => _change(() {
        final h = _hidden;
        for (final p in items) {
          on ? h.add(p.id) : h.remove(p.id);
        }
        store.set('hidden', jsonEncode([...h]));
      }),
      child: _card(
        c,
        minHeight: 52,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          children: [
            Expanded(child: ExactText(name, style: _ui.copyWith(fontSize: 14), lineHeight: 21)),
            const SizedBox(width: 10),
            SwitchWord(on: on, colors: c),
            const SizedBox(width: 11),
            _Switch(on: on, colors: c),
            const SizedBox(width: 4),
          ],
        ),
      ),
    ),
  );

  /// «دون اتصال»: each part of the app that can be kept on the phone, with what of it is kept now.
  Widget _offline() {
    final o = widget.offline;
    if (o != null && o.can && !_offRead) scheduleMicrotask(_offLoad);
    final d = _off;
    final status = _offSay.isNotEmpty
        ? _offSay
        : o == null || !o.can
        ? 'لا يمكن الحفظ للعمل دون اتصال على هذا الجهاز.'
        : !_offRead
        ? ''
        : d == null
        ? 'لا يوجد اتصال الآن. ما نزّلته سابقًا يعمل، والقائمة تظهر عند عودة الاتصال.'
        : 'المستعمل من تخزين التطبيق على هذا الجهاز: ${offSize(d.used)}.';
    return Column(
      key: const ValueKey('set-offline'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _note('نزّل ما تريد ليعمل بلا إنترنت. ما تنزّله يُحدَّث وحده عند الاتصال كلما تغيّر في مصدره، ولا يُعاد تنزيل إلا ما تغيّر.', below: 8),
        Semantics(liveRegion: true, child: _note(status, below: 8, key: const ValueKey('off-status'))),
        if (d != null)
          for (final (n, (u, stale, some)) in d.rows.indexed) ...[if (n > 0) const SizedBox(height: 6), _offRow(u, stale, some)],
        const SizedBox(height: 12),
        _note(
          'ما لا يُنزَّل بعد: التلاوات الصوتية. والتسميع يحتاج اتصالًا في أول تشغيل لتنزيل النموذج. مشاريع موقع سورة (الإعراب، الصرف، القراءات) تُجلب من مصدرها على مراحل، وما لم يكتمل منها يُقرأ مباشرة عند الاتصال.',
        ),
      ],
    );
  }

  Widget _offRow(OfflineUnit u, int? stale, bool some) {
    final busy = widget.offline!.busy[u.id], have = stale != null;
    final info = busy != null
        ? 'جارٍ التنزيل… ${_ar(busy.$1)} من ${_ar(busy.$2)} ملف'
        : !have
        ? 'غير منزَّل'
        : stale > 0
        ? 'منزَّل، وفيه ${_ar(stale)} ملف يحتاج تحديثًا'
        : 'منزَّل ومحدَّث ✓';
    final small = _ui.copyWith(fontSize: 12, color: c.muted);
    return Container(
      key: ValueKey('off-${u.id}'),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: BoxDecoration(
        color: c.paper,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: c.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: ExactText(u.name, style: _ui.copyWith(fontSize: 14, fontWeight: FontWeight.w600), lineHeight: 21),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: ExactText('نحو ${offSize(u.bytes)}', style: small, lineHeight: 18, hug: true),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(top: 3, bottom: 1),
            child: Semantics(
              liveRegion: busy != null,
              child: ExactText(info, key: ValueKey('off-info-${u.id}'), style: small, lineHeight: 18),
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              PlainButton(
                have ? (stale > 0 ? 'حدّث الآن' : 'تحقق من التحديث') : 'تنزيل',
                key: ValueKey('off-get-${u.id}'),
                colors: c,
                main: !have,
                off: busy != null,
                onTap: () => unawaited(_offGet(u)),
              ),
              if (have || some) PlainButton('حذف من الجهاز', key: ValueKey('off-del-${u.id}'), colors: c, off: busy != null, onTap: () => unawaited(_offDrop(u))),
            ],
          ),
        ],
      ),
    );
  }
}

String _ar(Object n) => '$n'.replaceAllMapped(RegExp(r'\d'), (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)]);

/// The kinds of the section side by side, each as wide as its word with an equal share of what is left of its row;
/// those that do not fit go to the next row (the web app's #set-sub: flex-wrap, thin lines between).
class _Kinds extends StatelessWidget {
  const _Kinds({super.key, required this.colors, required this.names, required this.pressed, required this.onPress});
  final MobinColors colors;
  final List<String> names;
  final int pressed;
  final ValueChanged<int> onPress;

  @override
  Widget build(BuildContext context) {
    final c = colors, scaler = MediaQuery.textScalerOf(context);
    TextStyle style(bool on) => TextStyle(fontFamily: 'IBM Plex Sans Arabic', fontSize: 13, color: on ? c.panel : c.ink);
    final measured = DefaultTextStyle.of(context).style.merge(style(false));
    return LayoutBuilder(
      builder: (context, box) {
        final room = box.maxWidth - 2;
        final own = [
          for (final name in names)
            () {
              final p = TextPainter(
                text: TextSpan(text: name, style: measured),
                textDirection: TextDirection.rtl,
                textScaler: scaler,
              )..layout();
              final w = p.width + 28;
              p.dispose();
              return w;
            }(),
        ];
        // (rows as a browser wraps them: each takes what fits with a point between, then shares what is left)
        final rows = <List<int>>[];
        var used = 0.0;
        for (var k = 0; k < names.length; k++) {
          if (rows.isEmpty || used + 1 + own[k] > room) {
            rows.add([k]);
            used = own[k];
          } else {
            rows.last.add(k);
            used += 1 + own[k];
          }
        }
        Widget button(int k, double w) => Semantics(
          button: true,
          selected: k == pressed,
          label: names[k],
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onPress(k),
            child: Container(
              width: w,
              height: 33,
              color: k == pressed ? c.accent : c.paper,
              alignment: Alignment.center,
              child: ExactText(names[k], style: style(k == pressed), lineHeight: 19, align: TextAlign.center, onPoint: true, oneLine: true),
            ),
          ),
        );
        return Container(
          decoration: BoxDecoration(
            color: c.line,
            border: Border.all(color: c.line),
            borderRadius: BorderRadius.circular(8),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (n, row) in rows.indexed) ...[
                if (n > 0) const SizedBox(height: 1),
                Row(
                  children: [
                    for (final (i, k) in row.indexed) ...[
                      if (i > 0) const SizedBox(width: 1),
                      if (i == row.length - 1) Expanded(child: button(k, double.infinity)) else button(k, own[k] + (room - (row.length - 1) - row.fold(0.0, (t, j) => t + own[j])) / row.length),
                    ],
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// The hint's frame: a line round it, and at its start a band 4 wide in the accent, its ends cut aslant into the
/// line as a browser joins two borders of different colours at a rounded corner.
class _TipEdge extends CustomPainter {
  const _TipEdge(this.ground, this.line, this.accent, this.dir);
  final Color ground, line, accent;
  final TextDirection dir;

  @override
  void paint(Canvas canvas, Size size) {
    final rtl = dir == TextDirection.rtl, w = size.width, h = size.height;
    final outer = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(8));
    const thin = Radius.elliptical(4, 7), round = Radius.circular(7);
    final inner = RRect.fromLTRBAndCorners(
      rtl ? 1 : 4,
      1,
      rtl ? w - 4 : w - 1,
      h - 1,
      topLeft: rtl ? round : thin,
      bottomLeft: rtl ? round : thin,
      topRight: rtl ? thin : round,
      bottomRight: rtl ? thin : round,
    );
    canvas.drawRRect(outer, Paint()..color = ground);
    final ring = Path()
      ..fillType = PathFillType.evenOdd
      ..addRRect(outer)
      ..addRRect(inner);
    canvas.drawPath(ring, Paint()..color = line);
    final x0 = rtl ? w : 0.0, x1 = rtl ? w - 4 : 4.0;
    canvas.save();
    canvas.clipPath(ring);
    canvas.drawPath(
      Path()
        ..moveTo(x0, 0)
        ..lineTo(x1, 1)
        ..lineTo(x1, h - 1)
        ..lineTo(x0, h)
        ..close(),
      Paint()..color = accent,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TipEdge old) => old.ground != ground || old.line != line || old.accent != accent || old.dir != dir;
}

/// «⬇» as the web app's phone shows it (drawn, so it is the same on every device): a shaft and a head under it.
class _DownArrow extends CustomPainter {
  const _DownArrow(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    canvas.drawRect(const Rect.fromLTRB(5.35, 5.5, 9.6, 15.2), paint);
    canvas.drawPath(
      Path()
        ..moveTo(3.1, 15)
        ..lineTo(11.85, 15)
        ..lineTo(7.47, 19.2)
        ..close(),
      paint,
    );
  }

  @override
  bool shouldRepaint(_DownArrow old) => old.color != color;
}
