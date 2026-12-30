// «المحتوى» (Ahmad, 30 Dec 2026: «بحيث تكون مثل طريقة عرض المحتوى… وكلها فوق بعضها مع زر تفعيل أو إيقاف والمختصر عالجه
// بطريقة ذكية»): the subjects of the content window one above the other, each with its switch; opened, a subject shows
// its books, each with its own switch and its download. The Mukhtasar has no place of its own: its tafsir is the first
// of the tafsirs, its rare words are in the language, its aims and benefits with the surah and the page. Held to the web
// app's paintContent(), cxSections() and paintOffline().
part of 'settings_sheet.dart';

/// One book of a subject: the services it shows or hides together ([books]: those of the rare words, of which one marks
/// the page; [parts]: each of them shown or not by itself; [fixed]: no switch, only what is brought to the phone).
typedef _CxItem = ({String key, String name, String sub, List<Project> ps, bool books, bool parts, bool fixed});
typedef _CxSec = ({String k, String name, String sub, List<_CxItem> items, bool plain, bool count});

const _cxNames = {
  'al-mokhtasar': ('المختصر', 'دار المختصر'),
  'word-meanings': ('معاني المفردات', ''),
  'irab-word': ('إعراب الكلمات', ''),
  'irab-nahj': ('النهج القويم في الإعراب', ''),
  'sarf-word': ('صرف الكلمات', ''),
  'tajweed': ('أحكام التجويد', 'أحمد الطويل'),
  'mufassal-tajweed': ('المفصّل في التجويد', ''),
  'surah-objectives': ('مقاصد السورة', 'من المختصر'),
  'surah-sciences': ('علوم السورة', 'من الجامع الوجيز'),
  'page-topics': ('موضوعات الصفحة', 'التفصيل الموضوعي'),
  'page-benefits': ('فوائد الصفحة', 'من المختصر'),
};

const _cxIcons = {
  'mushaf': '<path d="M12 6c-2-1.6-5-2-8-1.6V18c3-.4 6 0 8 1.6 2-1.6 5-2 8-1.6V4.4C17 4 14 4.4 12 6zM12 6v13.6"/>',
  'tafsir': '<path d="M5 4h11a3 3 0 0 1 3 3v13H8a3 3 0 0 1-3-3zM5 17a3 3 0 0 1 3-3h11M9 8h6"/>',
  'lugha': '<path d="M4 9c0 5 3 7 8 7s8-2 8-7M12 20h.01"/>',
  'tajweed': '<path d="M4 10v4M8 7v10M12 4v16M16 8v8M20 10v4"/>',
  'qiraat': '<path d="M12 4v6M12 10c0 4-6 3-6 9M12 10c0 4 6 3 6 9M12 10v9"/>',
  'mut': '<rect x="4" y="4" width="11" height="11" rx="2"/><path d="M9 19h9a2 2 0 0 0 2-2V8"/>',
  'surah': '<rect x="5" y="3.5" width="14" height="17" rx="2"/><path d="M8 7.5h8M8 12h8M8 16h5"/>',
  'note': '<path d="M5 19l1-4L16 5l3 3L9 18zM14 7l3 3"/>',
  'rec': '<path d="M4 14v-2a8 8 0 0 1 16 0v2"/><rect x="3" y="14" width="4" height="6" rx="1.5"/><rect x="17" y="14" width="4" height="6" rx="1.5"/>',
  'more': '<path d="M5 12h.01M12 12h.01M19 12h.01"/>',
};

/// What the list of «دون اتصال» shows: each row, how many of its files are behind (null: not kept), and whether any
/// of its files is on the phone.
typedef _OffRows = ({Map<String, dynamic> list, List<(OfflineUnit, int?, bool)> rows, int used});

mixin _ContentTab on State<SettingsSheet> {
  MobinColors get c;
  Store get store;
  TextStyle get _ui;
  GlobalKey get _booksKey;
  Widget _note(String text, {double above = 0, double below = 0, Key? key});
  void _change(VoidCallback write);

  /// The subject that is open ('' for none; one at a time), and the book on the phone whose «حذف من الجهاز» is shown.
  String _cxOpen = '', _cxDel = '';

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
    if (r == null) return;
    _recRead = true;
    if (k != null) {
      final have = await k.all();
      if (mounted) setState(() => _recHave = have);
    }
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
      for (final u in o.units(list, projects, have: (s) => have[s])) {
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
    if (mounted && r.failed > 0) setState(() => _offSay = 'تعذّر تنزيل بعض الملفات. اضغط «أكمل» لإكمالها.');
  }

  // Every book switched on in a subject and not on the phone, one after another.
  Future<void> _offAll(List<String> ids) async {
    for (final id in ids) {
      final r = _off?.rows.where((x) => x.$1.id == id).firstOrNull;
      if (r == null || widget.offline!.busy.containsKey(id)) continue;
      await _offGet(r.$1);
      if (!mounted || _offSay.isNotEmpty) return;
    }
  }

  Future<void> _offDrop(OfflineUnit u) async {
    await widget.offline!.remove(u);
    await _offLoad();
  }

  List<_CxSec> _cxSections(List<Project> all) {
    final left = [...all];
    List<Project> take(bool Function(Project p) f) {
      final got = left.where(f).toList();
      left.removeWhere(f);
      return [for (final (_, p) in got.indexed.toList()..sort((a, b) => a.$2.ord != b.$2.ord ? a.$2.ord - b.$2.ord : a.$1 - b.$1)) p];
    }

    _CxItem one(Project p) {
      final n = _cxNames[p.id] ?? (p.short ?? p.name, '');
      return (key: p.id, name: n.$1, sub: n.$2, ps: [p], books: false, parts: false, fixed: false);
    }

    List<_CxItem> joint(String key, String name, String sub, List<Project> ps, {bool books = false, bool parts = false, bool fixed = false}) => [
      if (ps.isNotEmpty) (key: key, name: name, sub: sub, ps: ps, books: books, parts: parts, fixed: fixed),
    ];
    take((p) => p.player || p.act); // («استماع» has its place with the recitations; the activity has none here)
    final books = take((p) => p.marksWords && p.file != null), moc = take((p) => p.group == 'mokhtasar'), tj = take((p) => p.tj), intro = take((p) => p.group == 'surah-intro');
    final qir = take((p) => p.qiraat), mut = take((p) => p.mut), notes = take((p) => p.notes);
    final tafsir = take((p) => p.group == 'tafsir'), lugha = take((p) => p.group == 'lugha'), tajweed = take((p) => p.group == 'tajweed');
    final surah = take((p) => p.level == Level.surah), page = take((p) => p.level == Level.page), more = take((p) => true);
    return <_CxSec>[
      (k: 'tafsir', name: 'التفاسير', sub: '', items: [...moc.map(one), ...tafsir.map(one)], plain: false, count: true),
      (
        k: 'lugha',
        name: 'اللغة',
        sub: 'الغريب والمعاني والإعراب والصرف',
        items: [...joint('gharib', 'الغريب', 'كلماته تُميَّز في المصحف', books, books: true), ...lugha.map(one)],
        plain: false,
        count: false,
      ),
      // (the colours are turned on in «المظهر والتلوين»: here they are only brought to the phone)
      (
        k: 'tajweed',
        name: 'التجويد',
        sub: 'الأحكام والمفصّل والألوان',
        items: [...tajweed.map(one), ...joint('tajweed-colors', 'ألوان التجويد', 'في صفحة المصحف', tj, fixed: true)],
        plain: false,
        count: false,
      ),
      (k: 'qiraat', name: 'القراءات', sub: 'على مستوى الكلمة', items: joint('qiraat-word', 'القراءات', '', qir), plain: true, count: false),
      (k: 'mut', name: 'المتشابهات', sub: 'العبارات المتكررة', items: joint('mutashabihat', 'المتشابهات', '', mut), plain: true, count: false),
      (
        k: 'surah',
        name: 'السورة والصفحة',
        sub: 'المقدمة والمقاصد والموضوعات والفوائد',
        items: [...joint('surah-intro', 'مقدمة السورة', 'من موسوعة التفسير', intro, parts: true), ...surah.map(one), ...page.map(one)],
        plain: false,
        count: false,
      ),
      (k: 'more', name: 'محتوى آخر', sub: '', items: more.map(one).toList(), plain: false, count: false), // (a service added later and not placed yet)
      (k: 'note', name: 'تعليقاتي وتدبراتي', sub: 'ما تكتبه على الآيات والصفحات', items: joint('my-notes', 'تعليقاتي وتدبراتي', '', notes), plain: true, count: false),
    ].where((x) => x.items.isNotEmpty).toList();
  }

  bool _cxOn(Iterable<Project> ps) => ps.any((p) => !_hidden.contains(p.id));

  void _cxSet(Iterable<Project> ps, bool on) => _change(() {
    final h = _hidden;
    for (final p in ps) {
      on ? h.remove(p.id) : h.add(p.id);
    }
    store.set('hidden', jsonEncode([...h]));
  });

  // a whole subject: turned on again, it comes back as it was
  void _cxTurn(_CxSec sec, bool on) {
    final ps = [
      for (final x in sec.items)
        if (!x.fixed) ...x.ps,
    ];
    final key = 'cxwas-${sec.k}', h = _hidden;
    if (!on) {
      store.set(
        key,
        jsonEncode([
          for (final p in ps)
            if (h.contains(p.id)) p.id,
        ]),
      );
      return _cxSet(ps, false);
    }
    var was = <String>[];
    try {
      was = (jsonDecode(store.get(key, '[]')) as List).cast<String>();
    } catch (_) {}
    if (ps.every((p) => was.contains(p.id))) was = [];
    _cxSet(ps.where((p) => !was.contains(p.id)), true);
  }

  void _cxShow(String k) {
    setState(() {
      _cxOpen = _cxOpen == k ? '' : k;
      _cxDel = '';
    });
    if (_cxOpen.isEmpty) return;
    // (the subject opened stands with its head in sight)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final at = _cxAt.currentContext;
      if (at == null) return;
      Scrollable.ensureVisible(at, alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd);
      Scrollable.ensureVisible(at, alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart);
    });
  }

  final _cxAt = GlobalKey();

  List<Widget> _content() {
    final o = widget.offline, all = widget.projects?.all ?? const <Project>[], listen = all.where((p) => p.player).toList();
    if (o != null && o.can && !_offRead) scheduleMicrotask(_offLoad);
    final status = _offSay.isNotEmpty
        ? _offSay
        : o == null || !o.can
        ? 'لا يمكن الحفظ للعمل دون اتصال على هذا الجهاز.'
        : !_offRead
        ? ''
        : _off == null
        ? 'لا يوجد اتصال الآن. ما نزّلته سابقًا يعمل، وأزرار التنزيل تظهر عند عودة الاتصال.'
        : 'المستعمل من تخزين التطبيق على هذا الجهاز: ${offSize(_off!.used)}.';
    final old = widget.content.edition != null;
    return [
      _note('افتح القسم لتختار ما يظهر منه، ولتنزّله إلى جهازك فيعمل بلا إنترنت.', key: const ValueKey('cx-intro')),
      Column(
        key: const ValueKey('cx'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _cxCard('mushaf', 'المصحف', 'طبعتان: ١٤٣٩ و١٤٠٥', [
            _cxRow('طبعة ١٤٣٩', 'داخل التطبيق، تعمل بلا إنترنت', now: !old, first: true),
            ..._cxKept('print-1405', _cxRow('طبعة ١٤٠٥', _cxHas('print-1405') ? 'تعمل بلا إنترنت' : 'غير منزَّلة، تحتاج إنترنت', now: old, unit: 'print-1405')),
            ..._cxKept('mushaf', _cxRow('الفهارس والبحث', 'للطبعتين', unit: 'mushaf')),
            const SizedBox(height: 4),
            _note('والطبعة المعروضة تختارها من «عرض المصحف».'),
          ]),
          for (final sec in _cxSections(all)) _cxSection(sec),
          if ((widget.kept != null && widget.recitations != null) || listen.isNotEmpty)
            _cxCard('rec', 'التلاوات', 'نزّل قارئًا لتسمعه بلا إنترنت', [
              if (listen.isNotEmpty) _cxRow('زر «استماع» في نافذة الآية والسورة', '', first: true, show: 'player', on: _cxOn(listen), onTurn: (v) => _cxSet(listen, v)),
              if (widget.kept != null && widget.recitations != null) _recs(),
            ]),
        ],
      ),
      Semantics(liveRegion: true, child: _note(status, key: const ValueKey('off-status'))),
      _note('ما تنزّله يُحدَّث وحده عند الاتصال كلما تغيّر في مصدره، ولا يُعاد تنزيل إلا ما تغيّر. والتسميع يحتاج اتصالًا في أول تشغيل لتنزيل النموذج.'),
    ];
  }

  Widget _cxSection(_CxSec sec) {
    final ps = [
      for (final x in sec.items)
        if (!x.fixed) ...x.ps,
    ];
    final on = _cxOn(ps), n = sec.items.where((x) => _cxOn(x.ps)).length;
    final sub = !on ? 'موقوف: لا يظهر في النافذة' : (sec.count ? '${_ar(n)} من ${_ar(sec.items.length)} مفعّلة' : sec.sub);
    final turn = _cxSwitch('sec-${sec.k}', sec.name, on, (v) => _cxTurn(sec, v));
    if (sec.plain) return _cxCard(sec.k, sec.name, sub, null, turn: turn, unit: Offline.dirOf(ps.first), onTap: () => _cxTurn(sec, !on));
    // what is switched on here and not on the phone
    final left = <OfflineUnit>[
      for (final d in {
        for (final x in sec.items)
          if (x.fixed || _cxOn(x.ps))
            for (final p in x.ps) ?Offline.dirOf(p),
      })
        for (final r in _off?.rows ?? const <(OfflineUnit, int?, bool)>[])
          if (r.$1.id == d && r.$2 != 0) r.$1,
    ];
    final run = left.any((u) => widget.offline!.busy.containsKey(u.id));
    return _cxCard(sec.k, sec.name, sub, turn: turn, [
      for (final (i, x) in sec.items.indexed) ..._cxItem(x, first: i == 0),
      if (left.length > 1 || run)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: _cxPill(
            run ? 'جارٍ التنزيل…' : 'تنزيل المفعّل كله · ${offSize(left.fold(0, (t, u) => t + u.bytes))}',
            key: ValueKey('cx-all-${sec.k}'),
            wide: true,
            down: !run,
            onTap: run ? null : () => unawaited(_offAll([for (final u in left) u.id])),
          ),
        ),
    ]);
  }

  List<Widget> _cxItem(_CxItem x, {required bool first}) {
    final on = x.fixed || _cxOn(x.ps), dir = x.books ? null : Offline.dirOf(x.ps.first), part = _off?.rows.where((r) => r.$1.id == dir).firstOrNull?.$1.part ?? 100;
    final sub = [if (x.sub.isNotEmpty) x.sub, if (part < 100) 'اكتمل جلبه من المصدر بنسبة ${_ar(part)}٪'].join(' · ');
    final row = _cxRow(x.name, sub, first: first, unit: dir, show: x.fixed ? null : x.key, on: on, onTurn: (v) => _cxSet(x.ps, v));
    return [
      ..._cxKept(dir, row),
      if (on && x.books) KeyedSubtree(key: _booksKey, child: _books(x.ps)),
      if (on && x.parts)
        _cxSub(
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final p in x.ps)
                () {
                  final has = !_hidden.contains(p.id);
                  return Semantics(
                    button: true,
                    toggled: has,
                    label: p.short,
                    excludeSemantics: true,
                    child: _cxPill('${p.short}${has ? ' ✓' : ''}', key: ValueKey('show-${p.id}'), chosen: has, onTap: () => _cxSet([p], !has)),
                  );
                }(),
            ],
          ),
        ),
    ];
  }

  // a subject's card: its icon, its name and state, its switch; [body] when it opens
  Widget _cxCard(String k, String name, String sub, List<Widget>? body, {Widget? turn, String? unit, VoidCallback? onTap}) {
    final open = body != null && _cxOpen == k;
    return Padding(
      key: ValueKey('cx-$k'),
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        key: open ? _cxAt : null,
        decoration: BoxDecoration(
          color: c.panel,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: open ? c.accent : c.line, width: open ? 2 : 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GestureDetector(
              key: ValueKey('cxh-$k'),
              behavior: HitTestBehavior.opaque,
              onTap: body == null ? onTap : () => _cxShow(k),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 58),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: open ? 10 : 11, vertical: open ? 6 : 7),
                  child: Row(
                    children: [
                      Expanded(
                        child: MergeSemantics(
                          child: Semantics(
                            button: body != null,
                            expanded: body == null ? null : open,
                            child: Row(
                              children: [
                                ExcludeSemantics(child: MobinIcon('0 0 24 24', _cxIcons[k]!).draw(24, c.accent)),
                                const SizedBox(width: 9),
                                Expanded(child: _cxName(name, sub, 15, FontWeight.w600)),
                              ],
                            ),
                          ),
                        ),
                      ),
                      ..._cxDl(unit),
                      if (turn != null) ...[const SizedBox(width: 9), turn],
                      if (body != null) ...[
                        const SizedBox(width: 9),
                        AnimatedRotation(
                          turns: open ? .5 : 0,
                          duration: const Duration(milliseconds: 150),
                          child: DownMark(size: 15, line: 22, color: c.muted),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            if (body == null && unit != null) ...[for (final w in _cxKept(unit, null)) Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: w)],
            if (open) ...[
              Container(height: 1, color: c.line),
              Padding(
                padding: const EdgeInsets.fromLTRB(11, 4, 11, 11),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: body),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _cxName(String name, String sub, double size, FontWeight weight, {bool off = false}) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        name,
        style: _ui.copyWith(fontSize: size, height: 1.45, fontWeight: weight, color: off ? c.muted : c.ink),
      ),
      if (sub.isNotEmpty) Text(sub, style: _ui.copyWith(fontSize: 12, height: 1.5, color: c.muted)),
    ],
  );

  Widget _cxRow(String name, String sub, {bool first = false, bool now = false, String? unit, String? show, bool on = true, ValueChanged<bool>? onTurn}) => Container(
    constraints: const BoxConstraints(minHeight: 50),
    padding: const EdgeInsets.symmetric(vertical: 5),
    decoration: BoxDecoration(
      border: first ? null : Border(top: BorderSide(color: c.line)),
    ),
    child: Row(
      children: [
        Expanded(child: _cxName(name, sub, 14, FontWeight.w500, off: !on)),
        if (now) ...[
          const SizedBox(width: 9),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              border: Border.all(color: c.line),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text('المعروض الآن ✓', style: _ui.copyWith(fontSize: 12, height: 1.4, fontWeight: FontWeight.w600)),
          ),
        ],
        ..._cxDl(unit),
        if (show != null) ...[const SizedBox(width: 9), _cxSwitch('show-$show', name, on, onTurn!)],
      ],
    ),
  );

  /// A switch with its state in a word under it.
  Widget _cxSwitch(String key, String name, bool on, ValueChanged<bool> onTurn) => Semantics(
    container: true,
    toggled: on,
    label: name,
    excludeSemantics: true,
    child: GestureDetector(
      key: ValueKey(key),
      behavior: HitTestBehavior.opaque,
      onTap: () => onTurn(!on),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 50, minHeight: 46),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _Switch(on: on, colors: c),
            const SizedBox(height: 2),
            SwitchWord(on: on, colors: c, minWidth: 0),
          ],
        ),
      ),
    ),
  );

  Widget _cxPill(String words, {Key? key, bool wide = false, bool plain = false, bool down = false, bool chosen = false, VoidCallback? onTap, String? said}) => Semantics(
    button: true,
    enabled: onTap != null,
    label: said,
    excludeSemantics: said != null,
    child: GestureDetector(
      key: key,
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        constraints: BoxConstraints(minHeight: wide ? 44 : 36),
        padding: EdgeInsets.symmetric(horizontal: plain ? 2 : 10),
        decoration: plain
            ? null
            : BoxDecoration(
                border: Border.all(color: wide || chosen ? c.accent : c.line),
                borderRadius: BorderRadius.circular(wide ? 10 : 999),
              ),
        child: Row(
          mainAxisSize: wide ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (down) ...[
              ExcludeSemantics(child: const MobinIcon('0 0 24 24', '<path d="M12 4v15M5.5 12.5 12 19l6.5-6.5"/>').draw(wide ? 16 : 14, wide ? c.accent : c.ink, stroke: 1.8)),
              const SizedBox(width: 5),
            ],
            Text(
              words,
              style: _ui.copyWith(
                fontSize: wide ? 13 : (chosen ? 12.5 : 12),
                height: 1.4,
                fontWeight: wide || plain || chosen ? FontWeight.w600 : FontWeight.w400,
                color: wide || plain ? c.accent : c.ink,
              ),
            ),
          ],
        ),
      ),
    ),
  );

  (OfflineUnit, int?, bool)? _cxUnit(String? id) => id == null ? null : _off?.rows.where((r) => r.$1.id == id).firstOrNull;
  bool _cxHas(String id) => _cxUnit(id)?.$2 == 0;

  // the download of a book: its size, how far it has come (pressed: stopped), or that it is on the phone
  List<Widget> _cxDl(String? id) {
    final r = _cxUnit(id), o = widget.offline;
    if (r == null || o == null) return const [];
    final u = r.$1, busy = o.busy[u.id], key = ValueKey('off-get-${u.id}');
    final Widget pill;
    if (busy != null) {
      pill = _cxPill('إيقاف ${_ar(busy.$1 * 100 ~/ (busy.$2 < 1 ? 1 : busy.$2))}٪', key: key, said: 'إيقاف تنزيل ${u.name}', onTap: () => o.stop(u.id));
    } else if (r.$2 == 0) {
      pill = _cxPill('على جهازك ✓', key: key, plain: true, said: '${u.name}: على جهازك. التفاصيل والحذف', onTap: () => setState(() => _cxDel = _cxDel == u.id ? '' : u.id));
    } else {
      pill = _cxPill(down: true, r.$3 ? 'أكمل' : offSize(u.bytes), key: key, said: 'تنزيل ${u.name}، نحو ${offSize(u.bytes)}', onTap: () => unawaited(_offGet(u)));
    }
    return [const SizedBox(width: 9), pill];
  }

  // a book's row, and under it, when it was asked for, what takes the book off the phone
  List<Widget> _cxKept(String? id, Widget? row) => [
    ?row,
    if (id != null && _cxDel == id && _cxHas(id))
      Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: c.paper,
          border: Border.all(color: c.line),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text('نحو ${offSize(_cxUnit(id)!.$1.bytes)}، ومحدَّث ✓', style: _ui.copyWith(fontSize: 12.5, height: 1.5, color: c.muted)),
            ),
            const SizedBox(width: 10),
            PlainButton('حذف من الجهاز', key: ValueKey('off-del-$id'), colors: c, onTap: () => unawaited(_offDrop(_cxUnit(id)!.$1))),
          ],
        ),
      ),
  ];

  // what stands under a book's row, a line at its start
  Widget _cxSub(Widget child) => Container(
    margin: const EdgeInsets.only(bottom: 6),
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(color: Color.alphaBlend(c.ink.withValues(alpha: .05), c.panel), borderRadius: BorderRadius.circular(10)),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        border: BorderDirectional(start: BorderSide(color: c.accent, width: 3)),
      ),
      child: child,
    ),
  );

  /// The books of the ghareeb under their switch: which of them marks the page (the web app's #gh-books). The chosen
  /// one says «المختار ✓» too: not a sign's colour alone.
  Widget _books(List<Project> books) {
    final mine = widget.projects?.gharib(store.gharibBook);
    return KeyedSubtree(
      key: const ValueKey('gh-books'),
      child: _cxSub(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('الكتاب الذي تُميَّز كلماته في المصحف. وهو الذي يظهر أولًا في نافذة الآية، وبقية الكتب تحته.', style: _ui.copyWith(fontSize: 12, height: 1.7, color: c.muted)),
            for (final p in books) ..._cxKept(Offline.dirOf(p), _book(p, identical(p, mine))),
          ],
        ),
      ),
    );
  }

  Widget _book(Project p, bool chosen) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 46),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            inMutuallyExclusiveGroup: true,
            checked: chosen,
            label: '${p.bookName}، ${p.by ?? ''}',
            excludeSemantics: true,
            child: GestureDetector(
              key: ValueKey('gb-${p.id}'),
              behavior: HitTestBehavior.opaque,
              onTap: chosen ? null : () => _change(() => store.set('gharibbook', p.id)),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    CustomPaint(size: const Size(20, 20), painter: _RadioDot(chosen, c)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _cxName(p.bookName, p.by ?? '', 13.5, FontWeight.w400),
                          if (chosen)
                            Text(
                              'المختار ✓',
                              style: _ui.copyWith(fontSize: 12, height: 1.5, fontWeight: FontWeight.w600, color: c.accent),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        ..._cxDl(Offline.dirOf(p)),
      ],
    ),
  );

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
}

String _ar(Object n) => '$n'.replaceAllMapped(RegExp(r'\d'), (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)]);
