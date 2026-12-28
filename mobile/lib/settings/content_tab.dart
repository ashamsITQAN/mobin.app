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
  GlobalKey get _booksKey;
  Widget _tile(String id, String name, {required bool on, required ValueChanged<bool> onTurn, required List<String> info});
  Widget _note(String text, {double above = 0, double below = 0, Key? key});
  void _change(VoidCallback write);

  /// The kind shown (the web app's setTab: the Mukhtasar first, kept while the app is open).
  String _kind = 'mokhtasar';

  /// The list of «دون اتصال» once read (null with [_offRead] done: no connection).
  _OffRows? _off;
  bool _offRead = false, _offLoading = false;
  String _offSay = '';

  // «التلاوات»: the reciters to choose from (none: not read, or no connection), the surahs each has words' moments
  // for, the recitations on the phone, the one chosen here with its surahs as Fanar has them now, whether the list of
  // surahs is open, the download asked about, and the last word on a download.
  List<Reciter>? _recList;
  Map<String, List<int>> _recFine = const {};
  List<KeptRec> _recHave = const [];
  String _recId = '', _recSay = '';
  List<FanarTrack>? _recTracks;
  bool _recRead = false, _recNoList = false, _recFailed = false, _recOpen = false;
  final _recAskAt = GlobalKey();
  // (the list of surahs begins at its head: it does not take the place the settings were scrolled to)
  final _recScroll = ScrollController(keepScrollOffset: false);
  ({List<FanarTrack> tracks, String words})? _recAsk;

  @override
  void initState() {
    super.initState();
    widget.offline?.addListener(_offMoved);
    widget.kept?.addListener(_recMoved);
  }

  @override
  void didUpdateWidget(SettingsSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.offline != widget.offline) {
      oldWidget.offline?.removeListener(_offMoved);
      widget.offline?.addListener(_offMoved);
    }
    if (oldWidget.kept != widget.kept) {
      oldWidget.kept?.removeListener(_recMoved);
      widget.kept?.addListener(_recMoved);
    }
  }

  @override
  void dispose() {
    widget.offline?.removeListener(_offMoved);
    widget.kept?.removeListener(_recMoved);
    _recScroll.dispose();
    super.dispose();
  }

  void _recMoved() {
    if (mounted) setState(() {});
  }

  /// What is on the phone, and the reciters to choose from.
  Future<void> _recLoad() async {
    final k = widget.kept, r = widget.recitations;
    if (k == null || r == null) return;
    _recRead = true;
    final have = await k.all();
    if (mounted) setState(() => _recHave = have);
    try {
      final list = await r.reciters(), fine = await r.fineSurahs();
      if (mounted) {
        setState(() {
          _recList = list;
          _recFine = fine;
        });
      }
    } catch (_) {
      // (no connection and no list kept: what is on the phone is still shown, and can be taken off it)
      if (mounted) setState(() => _recNoList = true);
    }
  }

  String _recTimed(Reciter r) => timedDownTo(r, _recFine[r.id] ?? const [], (s) => widget.meta.surahs[s]!.name);

  Future<void> _recPick(String id) async {
    setState(() {
      _recId = id;
      _recTracks = null;
      _recFailed = false;
      _recAsk = null;
      _recSay = '';
    });
    try {
      final list = await widget.kept!.tracks(id);
      if (mounted && _recId == id) setState(() => _recTracks = list);
    } catch (_) {
      if (mounted && _recId == id) setState(() => _recFailed = true);
    }
  }

  Future<void> _recGet(Reciter r, List<FanarTrack> list) async {
    final k = widget.kept!, rec = widget.recitations!;
    if (k.busy != null) return;
    setState(() {
      _recAsk = null;
      _recSay = '';
    });
    // (the words' moments of a surah are kept as they are read; its ayat's own moments stand in where Fanar has none)
    final job = await k.pull(r.id, r.short, r.source, list, moments: (s) async => (await rec.fine(r.id, s))?.at);
    final have = await k.all();
    if (!mounted) return;
    setState(() {
      _recHave = have;
      _recSay = job.full
          ? 'امتلأت مساحة التخزين في جهازك، فتوقف التنزيل. ما نُزّل قبل ذلك باقٍ.'
          : job.stopped
          ? 'أُوقف التنزيل. ما اكتمل تنزيله قبل الإيقاف باقٍ على الجهاز.'
          : job.failed > 0
          ? 'تعذّر تنزيل ${_ar(job.failed)} من ${_ar(job.count)}. اضغط التنزيل مرة أخرى لإكمالها.'
          : (job.count == 1 ? 'تم تنزيل السورة ✓' : 'تم التنزيل: ${surahsCount(job.count)} ✓');
    });
    unawaited(_offLoad()); // (the storage the app uses is said anew)
  }

  Future<void> _recDrop(String id, [List<int>? surahs]) async {
    await widget.kept!.drop(id, surahs);
    final have = await widget.kept!.all();
    if (mounted) setState(() => _recHave = have);
    unawaited(_offLoad());
  }

  // What a download costs, said before it starts: its size on the phone, and the data plan.
  void _recAskFor(List<FanarTrack> list, String what) {
    setState(() {
      final need = list.fold(0, (x, t) => x + t.size);
      _recSay = '';
      _recAsk = (
        tracks: list,
        words: '$what: حجم التنزيل نحو ${soundSize(need)}. يأخذ هذا المقدار من تخزين جهازك. وإن كنت على باقة بيانات الجوال فسيُحسب من باقتك، والأفضل أن تنزّل وأنت على واي فاي.',
      );
    });
    // (asked from a surah's row far down the list: the question is brought into sight)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final at = _recAskAt.currentContext;
      if (at == null) return;
      Scrollable.ensureVisible(at, alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd);
      Scrollable.ensureVisible(at, alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart);
    });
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
      if (p.marksWords && p.file != null) {
        // (every book of the ghareeb under one switch, first of the list: they are shown or hidden together)
        final at = units.indexWhere((u) => u.$1 == 'gharib');
        at < 0 ? units.insert(0, ('gharib', 'الغريب', [p])) : units[at].$3.add(p);
        continue;
      }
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
        for (final (n, (key, name, items)) in units.indexed) ...[
          if (n > 0) const SizedBox(height: 6),
          if (key == 'gharib') _books(items, on: items.any((p) => !hidden.contains(p.id))) else _show(key, name, on: items.any((p) => !hidden.contains(p.id)), items: items),
        ],
      ],
    );
  }

  /// The books of the ghareeb in one card: their switch, and which of them marks the page (the web app's #gh-books). The
  /// chosen one has a heavier line round it and «المختار ✓» beside it: not a colour alone.
  Widget _books(List<Project> books, {required bool on}) {
    final mine = widget.projects?.gharib(store.gharibBook);
    return KeyedSubtree(
      key: _booksKey,
      child: _card(
        key: const ValueKey('gh-books'),
        c,
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _show('gharib', 'الغريب', on: on, items: books, bare: true),
            ExactText(
              'اختر الكتاب الذي تُميَّز كلماته في المصحف. وهو الذي يظهر أولًا في نافذة الآية، وبقية الكتب تحته.',
              style: _ui.copyWith(fontSize: 12.5, color: c.muted),
              lineHeight: 21.25,
              onPoint: true,
            ),
            const SizedBox(height: 2),
            for (final p in books) _book(p, identical(p, mine)),
          ],
        ),
      ),
    );
  }

  Widget _book(Project p, bool chosen) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Semantics(
      inMutuallyExclusiveGroup: true,
      checked: chosen,
      label: '${p.bookName}، ${p.by ?? ''}',
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey('gb-${p.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: chosen ? null : () => _change(() => store.set('gharibbook', p.id)),
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: chosen ? 9 : 10, vertical: chosen ? 7 : 8),
          decoration: BoxDecoration(
            color: chosen ? Color.alphaBlend(c.accent.withValues(alpha: .08), c.panel) : c.paper,
            border: Border.all(color: chosen ? c.accent : c.line, width: chosen ? 2 : 1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              CustomPaint(size: const Size(20, 20), painter: _RadioDot(chosen, c)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ExactText(p.bookName, style: _ui.copyWith(fontSize: 14), lineHeight: 21, onPoint: true),
                    if (p.by != null) ExactText(p.by!, style: _ui.copyWith(fontSize: 12, color: c.muted), lineHeight: 18, onPoint: true),
                  ],
                ),
              ),
              if (chosen) ...[const SizedBox(width: 10), ExactText('المختار ✓', style: _ui.copyWith(fontSize: 12, fontWeight: FontWeight.w600), lineHeight: 18, hug: true)],
            ],
          ),
        ),
      ),
    ),
  );

  Widget _show(String key, String name, {required bool on, required List<Project> items, bool bare = false}) => Semantics(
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
      child: _framed(
        bare,
        Row(
          children: [
            Expanded(
              child: ExactText(name, style: _ui.copyWith(fontSize: 14, fontWeight: bare ? FontWeight.w600 : FontWeight.w400), lineHeight: 21),
            ),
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

  /// A switch's row in a card of its own, or ([bare]) in the card it heads.
  Widget _framed(bool bare, Widget row) => bare
      ? ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: row),
        )
      : _card(c, minHeight: 52, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6), child: row);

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
        if (widget.kept != null && widget.recitations != null) _recs(),
        _note(
          '${widget.kept != null && widget.recitations != null ? 'التسميع' : 'ما لا يُنزَّل بعد: التلاوات الصوتية. والتسميع'} يحتاج اتصالًا في أول تشغيل لتنزيل النموذج. مشاريع موقع سورة (الإعراب، الصرف، القراءات) تُجلب من مصدرها على مراحل، وما لم يكتمل منها يُقرأ مباشرة عند الاتصال.',
        ),
      ],
    );
  }

  /// «التلاوات»: a recitation's sound kept on the phone, whole or surah by surah (the web app's #offr).
  Widget _recs() {
    final k = widget.kept!, busy = k.busy;
    if (!_recRead) scheduleMicrotask(_recLoad);
    final small = _ui.copyWith(fontSize: 12, color: c.muted), body = _ui.copyWith(fontSize: 13.5);
    Reciter? rec;
    for (final r in _recList ?? const <Reciter>[]) {
      if (r.id == _recId) rec = r;
    }
    final tracks = rec == null ? null : _recTracks;
    KeptRec? st;
    for (final r in _recHave) {
      if (r.id == _recId) st = r;
    }
    Widget box({Key? key, required Widget child, EdgeInsets padding = const EdgeInsets.fromLTRB(12, 8, 12, 8), Color? line, double width = 1}) => Container(
      key: key,
      padding: padding,
      decoration: BoxDecoration(
        color: c.paper,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: line ?? c.line, width: width),
      ),
      child: child,
    );
    return Column(
      key: const ValueKey('offr'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(height: 1, color: c.line),
        const SizedBox(height: 10),
        Semantics(
          header: true,
          child: ExactText('التلاوات', style: _ui.copyWith(fontSize: 15, fontWeight: FontWeight.w700), lineHeight: 22),
        ),
        const SizedBox(height: 6),
        ExactText.pieces(
          const [
            (false, 'نزّل تلاوة قارئ لتستمع إليها وتحفظ بها بلا إنترنت: المصحف كاملًا أو سورًا تختارها. '),
            (true, 'تنبيه:'),
            (false, ' ملفات التلاوة كبيرة. كل ما تنزّله يأخذ مساحته من تخزين جهازك، وإن كنت على باقة بيانات الجوال لا على واي فاي فسيُحسب حجمه من باقتك.'),
          ],
          key: const ValueKey('offr-warn'),
          style: small,
          lineHeight: 18,
        ),
        const SizedBox(height: 8),
        if (!k.can) _note('لا يمكن حفظ التلاوات على هذا الجهاز.', below: 8),
        // what is on the phone, whatever the connection
        for (final r in _recHave) ...[
          box(
            key: ValueKey('offr-have-${r.id}'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: ExactText(r.name, style: _ui.copyWith(fontSize: 14, fontWeight: FontWeight.w600), lineHeight: 21),
                    ),
                    const SizedBox(width: 8),
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: ExactText(soundSize(r.bytes), style: small, lineHeight: 18, hug: true),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 3, bottom: 1),
                  child: ExactText(r.surahs.length >= 114 ? 'منزَّلة: المصحف كاملًا ✓' : 'منزَّلة: ${surahsCount(r.surahs.length)} من ١١٤', style: small, lineHeight: 18),
                ),
                const SizedBox(height: 6),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: PlainButton(
                    'حذف من الجهاز',
                    key: ValueKey('offr-del-${r.id}'),
                    colors: c,
                    off: busy != null && busy.id == r.id,
                    onTap: () async {
                      if (!await askYesNo(context, c, 'حذف تلاوة «${r.name}» المنزَّلة (${surahsCount(r.surahs.length)}) من هذا الجهاز؟', 'حذف')) return;
                      await _recDrop(r.id);
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
        ],
        // the recitation to bring
        if (k.can) ...[
          const SizedBox(height: 2),
          ExactText('القارئ الذي تنزّل تلاوته', style: _ui.copyWith(fontSize: 14, fontWeight: FontWeight.w600), lineHeight: 21),
          const SizedBox(height: 4),
          if (_recList == null)
            _note(_recNoList ? 'قائمة القرّاء تحتاج اتصالًا. ما نزّلته سابقًا يعمل.' : '', key: const ValueKey('offr-nolist'))
          else if (rec == null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: PlainButton('اختر تلاوة…', key: const ValueKey('offr-rec'), colors: c, onTap: () => widget.onReciters?.call(_recList!, '', _recTimed, (id) => unawaited(_recPick(id)))),
            )
          else
            ReciterButton(
              key: const ValueKey('offr-rec'),
              reciter: rec,
              timed: _recTimed(rec),
              colors: c,
              onTap: () => widget.onReciters?.call(_recList!, rec!.id, _recTimed, (id) => unawaited(_recPick(id))),
            ),
        ],
        if (rec != null && _recFailed) _note('تعذّر جلب قائمة سور هذه التلاوة من فنار. تحقق من الاتصال.', above: 8, key: const ValueKey('offr-sum')),
        if (rec != null && tracks != null)
          ...() {
            final got = [
              for (final t in tracks)
                if (KeptRecitations.got(st, t) == 2) t,
            ];
            final todo = [
              for (final t in tracks)
                if (KeptRecitations.got(st, t) != 2) t,
            ];
            int size(List<FanarTrack> l) => l.fold(0, (x, t) => x + t.size);
            final total = size(tracks), mine = busy != null && busy.id == rec!.id, who = rec!;
            final status = busy != null && mine ? 'جارٍ التنزيل… السورة ${_ar(math.min(busy.n + 1, busy.count))} من ${_ar(busy.count)}، ${soundSize(busy.got)} من ${soundSize(busy.need)}.' : _recSay;
            return [
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 6),
                child: ExactText(
                  'في هذه التلاوة ${surahsCount(tracks.length)}، وحجمها كاملةً نحو ${soundSize(total)}. ${got.isNotEmpty ? 'المنزَّل منها على هذا الجهاز: ${got.length == tracks.length ? 'كلها ✓' : surahsCount(got.length)} (${soundSize(size(got))}).' : 'لم يُنزَّل منها شيء على هذا الجهاز.'}',
                  key: const ValueKey('offr-sum'),
                  style: body,
                  lineHeight: 21,
                ),
              ),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  if (todo.isNotEmpty)
                    PlainButton(
                      got.isNotEmpty ? 'تنزيل الباقي (${soundSize(size(todo))})' : 'تنزيل المصحف كاملًا (${soundSize(total)})',
                      key: const ValueKey('offr-all'),
                      colors: c,
                      main: true,
                      off: busy != null,
                      onTap: () => _recAskFor(todo, got.isNotEmpty ? 'باقي المصحف بتلاوة ${who.short} (${surahsCount(todo.length)})' : 'المصحف كاملًا بتلاوة ${who.short}'),
                    ),
                  PlainButton(_recOpen ? 'إخفاء السور' : 'اختيار سور', key: const ValueKey('offr-some'), colors: c, onTap: () => setState(() => _recOpen = !_recOpen)),
                ],
              ),
              if (_recAsk case final ask?)
                Padding(
                  key: _recAskAt,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Semantics(
                    container: true,
                    liveRegion: true,
                    child: box(
                      key: const ValueKey('offr-ask'),
                      padding: const EdgeInsets.fromLTRB(11, 9, 11, 9),
                      line: c.accent,
                      width: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ExactText(ask.words, key: const ValueKey('offr-ask-t'), style: body, lineHeight: 24),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              PlainButton('نزّل الآن', key: const ValueKey('offr-yes'), colors: c, main: true, off: busy != null, onTap: () => unawaited(_recGet(who, ask.tracks))),
                              PlainButton('إلغاء', key: const ValueKey('offr-no'), colors: c, onTap: () => setState(() => _recAsk = null)),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              if (status.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Semantics(
                        liveRegion: true,
                        child: ExactText(status, key: const ValueKey('offr-status'), style: small, lineHeight: 18, hug: true),
                      ),
                      if (busy != null && mine) PlainButton('إيقاف التنزيل', key: const ValueKey('offr-stop'), colors: c, off: busy.stopped, onTap: k.stop),
                    ],
                  ),
                ),
              // the surahs, in a frame of their own that scrolls (the web app's #offr-surahs: 330 high at most)
              if (_recOpen)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Container(
                    key: const ValueKey('offr-surahs'),
                    constraints: const BoxConstraints(maxHeight: 330),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: c.line),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: ListView.separated(
                      controller: _recScroll,
                      shrinkWrap: true,
                      padding: const EdgeInsets.all(6),
                      itemCount: tracks.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 4),
                      itemBuilder: (_, i) => _recRow(who, st, tracks[i], busy),
                    ),
                  ),
                ),
            ];
          }(),
        const SizedBox(height: 12),
      ],
    );
  }

  // A surah of the recitation chosen: its size, whether it is on the phone, and what brings it or takes it off.
  Widget _recRow(Reciter rec, KeptRec? st, FanarTrack t, KeptJob? busy) {
    final g = KeptRecitations.got(st, t), name = widget.meta.surahs[t.surah]?.name ?? _ar(t.surah);
    final queued = busy != null && busy.id == rec.id && g == 0 && busy.surahs.contains(t.surah);
    final act = g == 2 ? 'حذف' : (g == 1 ? 'تحديث' : 'تنزيل');
    return Container(
      key: ValueKey('offr-s-${t.surah}'),
      padding: const EdgeInsets.fromLTRB(10, 5, 10, 5),
      decoration: BoxDecoration(
        color: c.paper,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: c.line),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ExactText('سورة $name', style: _ui.copyWith(fontSize: 14, fontWeight: FontWeight.w600), lineHeight: 21),
                ExactText(
                  '${soundSize(t.size)} · ${g == 2 ? 'منزَّلة ✓' : (g == 1 ? 'منزَّلة، وتغيّر ملفها في فنار' : (queued ? 'في قائمة التنزيل…' : 'غير منزَّلة'))}',
                  key: ValueKey('offr-info-${t.surah}'),
                  style: _ui.copyWith(fontSize: 12, color: c.muted),
                  lineHeight: 18,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Semantics(
            label: '$act سورة $name',
            button: true,
            excludeSemantics: true,
            child: PlainButton(
              act,
              key: ValueKey('offr-act-${t.surah}'),
              colors: c,
              off: busy != null,
              onTap: () {
                if (g == 2) {
                  unawaited(_recDrop(rec.id, [t.surah]));
                  return;
                }
                // (a small file: the standing warning above is its warning)
                t.size >= 25 * 1048576 ? _recAskFor([t], 'سورة $name بتلاوة ${rec.short}') : unawaited(_recGet(rec, [t]));
              },
            ),
          ),
        ],
      ),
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
