// The app's one screen: the slim bar, and the printed page filling the rest. Later pages lie to the left.
//
// The page answers the finger as it does in the web app (public/index.html, "Turning by touch" and what follows it):
//  - the finger takes hold of the page and moves it; let go past a quarter of the way (or with a quick flick) and the
//    page leaves and the next one comes in from the other side, otherwise it settles back;
//  - a quick swipe up enters full screen and a swipe down leaves it;
//  - a short tap brings the floating search (and, in full screen, the bar) and puts them away; they step aside again
//    on their own after nine seconds;
//  - two fingers enlarge the page, as the browser's own pinch does for the web app.
// Over the page stand the windows: the index, the place touched, and the panel «بحث وتنقّل» rising from the foot.
import 'dart:async';
import 'dart:convert';
import 'dart:io' show File;
import 'dart:math' as math;
import 'dart:ui' show DisplayFeatureType;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../data/stats.dart';
import '../audio/hifz_window.dart';
import '../audio/kept.dart';
import '../audio/listen_now.dart';
import '../audio/listen_window.dart';
import '../audio/player.dart';
import '../media/sounds.dart';
import '../audio/player_bar.dart';
import '../audio/recitations.dart';
import '../audio/reciter_list.dart';
import '../audio/span.dart';
import '../data/ayat.dart';
import '../ui/window.dart';
import '../data/content.dart';
import '../data/plans.dart';
import '../data/projects.dart';
import '../data/reminders.dart';
import '../sync/drive.dart';
import '../sync/files.dart';
import '../sync/quran_id.dart';
import '../sync/sync_intro.dart';
import '../share/app_share.dart';
import '../share/share_card.dart';
import '../share/share_doc.dart';
import '../share/share_video.dart';
import '../share/share_window.dart';
import '../data/meta.dart';
import '../data/mine.dart';
import '../data/offline.dart';
import '../space/space_window.dart';
import '../index/index_sheet.dart';
import 'page_turn.dart';
import 'margin_tabs.dart';
import '../recite/ear.dart';
import '../recite/engine.dart' show EngineResult;
import '../recite/recite_bar.dart';
import '../recite/recite_windows.dart';
import '../recite/tasmee.dart';
import '../data/store.dart';
import '../data/update.dart';
import '../data/topics.dart';
import '../data/waqf.dart';
import '../find/find_panel.dart';
import '../ui/exact_text.dart';
import '../ui/colors.dart';
import '../ui/icons.dart';
import '../sheet/name_window.dart';
import '../sheet/place_sheet.dart';
import '../sheet/report_window.dart';
import '../ui/bar_order.dart';
import '../ui/top_bar.dart';
import '../ui/themes.dart';
import '../ui/tips.dart';
import '../ui/tour.dart';
import '../ui/about_window.dart';
import '../ui/news_window.dart';
import '../ui/update_window.dart';
import '../ui/welcome.dart';
import 'page_hits.dart';
import 'page_layout.dart';
import 'word_pop.dart';
import '../settings/settings_sheet.dart';
import 'page_painter.dart';
import 'page_shell.dart';
import 'page_source.dart';
import 'tafsir_view.dart';

class ReaderScreen extends StatefulWidget {
  const ReaderScreen({
    super.key,
    required this.meta,
    required this.source,
    required this.ayat,
    required this.projects,
    required this.content,
    required this.store,
    required this.colors,
    required this.onTheme,
    this.theme = 'auto',
    this.onThemeChoice,
    this.keepAwake,
    this.audio,
    this.clock,
    this.ticking = true,
    this.ear,
    this.mic,
    this.sounds,
    this.soundFiles,
    this.offline,
    this.kept,
    this.reciteSample = false,
    this.engine,
    this.reminders,
    this.files,
    this.sender,
    this.signIn,
    this.google,
    this.web,
    this.onRestart,
    this.greet = false,
    this.openLink,
    this.version,
    this.update,
  });
  final Meta meta;
  final PageSource source;
  final AyatSource ayat;

  /// The services of the place window, and where their entries are read from.
  final Projects projects;
  final ContentSource content;
  final Store store;
  final MobinColors colors;
  final VoidCallback onTheme;

  /// «المظهر» as the settings show and change it: "auto", "light" or "dark".
  final String theme;
  final ValueChanged<String>? onThemeChoice;

  /// Keeps the device's screen lit, or lets it go dark as the device is set to (none: nothing is asked of the device).
  final Future<void> Function(bool on)? keepAwake;

  /// What plays the recitations (none: nothing can be played), and, for the tests, the session's clock and whether
  /// it keeps its own time.
  final AudioOut? audio;
  final int Function()? clock;
  final bool ticking;

  /// The model that hears a recitation and the microphone (none: the recitation says it is not set up in this
  /// build); a sample recitation of the model's own in place of the microphone (checks only); and, for the tests,
  /// the engine that looks a take over.
  final Ear? ear;
  final Mic? mic;
  final Sounds? sounds;
  final SoundFiles? soundFiles;

  /// What is kept on the phone for use without a connection («دون اتصال» in the settings).
  final Offline? offline;

  /// The recitations kept on the phone to be heard with no connection («دون اتصال» ← «التلاوات»).
  final KeptRecitations? kept;
  final bool reciteSample;
  final Future<EngineResult> Function(EngineJob job)? engine;

  /// Where the plans' reminders go (the phone's notifications; none in a test).
  final Reminders? reminders;

  /// «بياناتي»: where a backup file goes and comes from, the sign-in to Quran.com in the phone's browser, the Google
  /// account of the Drive copy, and the way to their servers (each none: its part waits).
  final Files? files;
  final OpenSignIn? signIn;

  /// «مشاركة»: the phone's sheet of sharing (none: nothing goes out).
  final Sender? sender;
  final GoogleAuth? google;
  final http.Client? web;

  /// The whole app starts again (a backup brought back settings).
  final VoidCallback? onRestart;

  /// Whether the app greets its reader: the welcome round on a first visit, what is new since the last one on a later
  /// one (none in the tests, as the web app's under a robot).
  final bool greet;

  /// Opens a page of the site in the phone's browser (none: nothing opens).
  final void Function(Uri)? openLink;

  /// The app's number for «حول التطبيق» in the settings.
  final String? version;

  /// Asks whether the phone's store has a newer app.
  final Future<AppUpdate?> Function()? update;

  @override
  State<ReaderScreen> createState() => ReaderScreenState();
}

class _Down {
  _Down(this.at, this.time);
  final Offset at;
  final Duration time; // the touch's own clock
  bool drag = false;

  /// The turn this finger began (asked once: none where the pages are not ready).
  bool asked = false;
  Turn? turn;

  /// Where a page that scrolls up and down stood as the finger came down: at its top, at its foot (or neither).
  bool atTop = true, atFoot = true;
}

/// The word whose small window is open: the word, its page, its box on the screen, and what it shows once fetched.
class _WordPopAt {
  _WordPopAt(this.hit, this.page, this.rect);
  final Hit hit;
  final int page;
  final Rect rect;
  List<WordPopPart>? parts;
}

/// A finger that came down on the writing: what is under it, and the two moments that follow if it stays.
class _Press {
  _Press(this.at, this.target, this.page);
  final Offset at;
  final Object target; // a Hit or a SurahBanner
  final int page; // the page it is on (of the two side by side)
  Timer? mark, open;
}

class ReaderScreenState extends State<ReaderScreen> with TickerProviderStateMixin, WidgetsBindingObserver {
  late int _page = (int.tryParse(widget.store.get('page', '1')) ?? 1).clamp(widget.meta.first, widget.meta.last);

  /// The page now shown, and whether only the mushaf is shown.
  int get page => _page;
  bool get full => _full;
  bool get dockOn => _dock;
  double get zoom => _zoom.value.getMaxScaleOnAxis();
  bool get indexOpen => _index;
  bool get findOpen => _find;
  bool get settingsOpen => _settings;
  String? get toastNow => _toast;

  /// The place open in the window (none: the window is closed), and at which level.
  Place? get place => _place;
  Level get level => _level;

  /// What is shaded on the page at this moment.
  PageLit get lit => _lit();
  PageLit litOf(int page) => _lit(page);

  /// Where on the screen the middle of a word ("2:7:3"), of an ayah's number ("2:7") or of a surah's banner (its
  /// number) is, on the page shown (or the other of the two pages shown).
  Offset? whereIs(Object what) {
    for (final n in [_page, ..._shown.where((n) => n != _page)]) {
      final face = _faceOf(n), hits = face.hits;
      if (hits == null) continue;
      Rect? r;
      if (what is int) {
        for (final b in hits.banners) {
          if (b.surah == what) r = b.rect;
        }
      } else {
        for (final h in '$what'.split(':').length == 3 ? hits.words : hits.marks) {
          if ((h.word ?? h.ayah) == what) r = h.rect;
        }
      }
      if (r != null) return face.onScreen(r.center);
    }
    return null;
  }

  /// Where on the screen the words of [test] are, on the pages shown (none: not on them).
  Rect? _screenRect(bool Function(Hit h) test) {
    Rect? out;
    for (final n in _shown) {
      final face = _faceOf(n), hits = face.hits;
      if (hits == null) continue;
      for (final h in hits.words) {
        if (!test(h)) continue;
        final a = face.onScreen(h.rect.topLeft), b = face.onScreen(h.rect.bottomRight);
        if (a == null || b == null) continue;
        final r = Rect.fromPoints(a, b);
        out = out == null ? r : out.expandToInclude(r);
      }
    }
    return out;
  }

  /// Where the page scrolls up and down (a phone held sideways), what is being read or heard is kept in sight: the
  /// ayah heard brought just into view (the web app's followAyah), the word recited brought to the middle once it comes
  /// within 20 of the top or 90 of the bottom, where the bar is (folPaint).
  void _keepInView(bool Function(Hit h) test, {required bool center}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_stageScroll.hasClients) return;
      final p = _stageScroll.position, view = p.context.notificationContext?.findRenderObject();
      final r = _screenRect(test);
      if (p.maxScrollExtent <= 4 || view is! RenderBox || r == null) return;
      final top = view.localToGlobal(Offset.zero).dy, bottom = top + view.size.height;
      double? to;
      if (center) {
        if (r.top < top + 20 || r.bottom > bottom - 90) to = p.pixels + r.center.dy - (top + bottom) / 2;
      } else if (r.top < top) {
        to = p.pixels + r.top - top;
      } else if (r.bottom > bottom) {
        to = p.pixels + math.min(r.bottom - bottom, r.top - top);
      }
      if (to == null) return;
      to = to.clamp(0.0, p.maxScrollExtent);
      if (MediaQuery.disableAnimationsOf(context)) {
        p.jumpTo(to);
      } else {
        unawaited(p.animateTo(to, duration: const Duration(milliseconds: 300), curve: Curves.easeInOut));
      }
    });
  }

  String _followed = '';
  void _followWord() {
    final now = tasmee.lit?.now ?? '';
    if (now.isEmpty || now == _followed) return;
    _followed = now;
    _keepInView((h) => h.word == now, center: true);
  }

  // turning
  final _dx = ValueNotifier<double>(0);

  /// A finger holds the page aside: the squares of its margin are seen in the strip that opens beside it (gapShow).
  final _gap = ValueNotifier<bool>(false);

  /// The rounds of tips.
  late final Tours tours = Tours(widget.store)
    ..addListener(() {
      if (mounted && tours.on != _tourOn) setState(() => _tourOn = tours.on);
    });
  bool _tourOn = false;

  /// Where the page stands in the stage on a phone held upright: its top and its foot (the web app's .page box).
  double _shellTop = 0, _shellBottom = 0;
  late final _slide = AnimationController(vsync: this);
  late final _leafRun = AnimationController(vsync: this);

  /// The turn going on under a finger or by itself, the pages kept drawn beside those shown for it, and where a page
  /// stands over the stage (by its side of the open mushaf).
  Turn? _turnNow;
  List<int> _beside = const [];
  Map<bool, Rect> _slots = const {};
  final _besideKeys = <int, GlobalKey>{};
  Turn? get turnNow => _turnNow;
  List<int> get beside => _beside;
  final _pageShots = <int, GlobalKey>{};
  GlobalKey _shotKey(int n) => _pageShots.putIfAbsent(n, GlobalKey.new);
  VoidCallback? _slideTick;
  _Down? _down;
  bool _busy = false, _onButton = false, _cue = false;
  int _pointers = 0;
  double _stageWidth = 0;

  // full screen and the floating tools
  bool _full = false, _dock = false;
  Timer? _dockTimer;
  double _roomFrom = 0; // the room the bar took above the page when the last change began
  double _liftFrom = 0; // and how far the bar stood above its place
  late final _refit = AnimationController(vsync: this, duration: const Duration(milliseconds: 240), value: 1);
  late final _refitEase = CurvedAnimation(parent: _refit, curve: const Cubic(.2, .7, .3, 1));

  // two fingers
  final _zoom = TransformationController();
  bool _zoomed = false;

  @override
  void initState() {
    super.initState();
    widget.projects.alignBooks(widget.store);
    WidgetsBinding.instance.addObserver(this);
    recital.addListener(_recitalMoved);
    tasmee.addListener(_tasmeeMoved);
    tasmee.addListener(_followWord);
    recital.wirdEnded = _wirdEnded;
    _reminders.opened.addListener(_reminderOpened);
    widget.kept?.addListener(_keptMoved);
    _warm();
    _wake();
    // the tools show themselves once at the start, so a reader knows where they are
    WidgetsBinding.instance.addPostFrameCallback((_) => setDock(true));
    // the reminders told the current wird (here, where the plans are in reach)
    if (mine.plans.any((pl) => pl['rem'] is Map && (pl['rem'] as Map)['on'] == true)) _remind();
    // the copies elsewhere are brought up to date a moment after the start
    if ((qid?.linked ?? false) || (drive?.linked ?? false)) {
      _syncFirst = Timer(const Duration(milliseconds: 1500), () {
        unawaited(drive?.sync());
        unawaited(qid?.sync());
      });
    }
    // what came from the reader's other copies shows on the page at once (their marks)
    qid?.addListener(_syncMoved);
    drive?.addListener(_syncMoved);
    // (a change of the reader's made in a window, a tag's colour say, shows on the page under it)
    mine.listeners.add(_mineMoved);
    drive?.onFirst = () {
      if (mounted) setState(() => _syncIntro = true);
    };
    if (widget.greet) _greet();
    unawaited(_askUpdate());
    if (stats != null) _statStart();
  }

  @override
  void dispose() {
    if (_statusPut) {
      _statusPut = false;
      _tellStatusBar();
    }
    WidgetsBinding.instance.removeObserver(this);
    _statTimer?.cancel();
    if (stats != null) GestureBinding.instance.pointerRouter.removeGlobalRoute(_statTouch);
    widget.kept?.removeListener(_keptMoved);
    recital.removeListener(_recitalMoved);
    recital.dispose();
    tasmee.removeListener(_tasmeeMoved);
    tasmee.removeListener(_followWord);
    tasmee.dispose();
    _footEase.dispose();
    _footFit.dispose();
    _dockTimer?.cancel();
    _toastTimer?.cancel();
    _wirdTimer?.cancel();
    _reminders.opened.removeListener(_reminderOpened);
    _syncFirst?.cancel();
    _greeting?.cancel();
    _updating?.cancel();
    mine.listeners.remove(_mineMoved);
    qid?.removeListener(_syncMoved);
    drive?.removeListener(_syncMoved);
    qid?.dispose();
    drive?.dispose();
    _press?.mark?.cancel();
    _press?.open?.cancel();
    _slide.dispose();
    _stageScroll.dispose();
    _refitEase.dispose();
    _refit.dispose();
    _zoom.dispose();
    _dx.dispose();
    _gap.dispose();
    _leafRun.dispose();
    tours.dispose();
    super.dispose();
  }

  bool _canGo(int dir) {
    final next = _start + dir * _cols;
    return !(next > widget.meta.last || next + _cols - 1 < widget.meta.first);
  }

  // ---------- the page's own mark: one only, like the ribbon sewn into a printed mushaf ----------
  bool _marked(int page) => mine.marks['page']?['page'] == page;

  /// Puts the page's mark on [page] (its button fills red and a ribbon comes down the page), or takes it off when it is
  /// there already; with no word said, the button and the ribbon say it (the web app's pageMark).
  void pageMark(int page) {
    final on = _marked(page);
    setState(() => mine.setMark('page', key: on ? null : (_placeOf(page).ayah ?? '${widget.meta.page(page).surahs.first}:1'), page: page));
  }

  // ---------- two pages side by side (a tablet, a wide screen: the web app's measure()) ----------
  int _cols = 1; // set as the stage is laid out
  double? _frame; // the width of the pages shown and 28 more, for the bar (set as the stage is laid out)

  /// The first page of the two shown (the right-hand one, odd), or the page shown.
  int get _start => _cols == 2 && _page.isEven ? _page - 1 : _page;

  /// The pages shown.
  List<int> get _shown => [
    for (var n = _start; n < _start + _cols; n++)
      if (n >= widget.meta.first && n <= widget.meta.last) n,
  ];
  bool _onSpread(int page) => page >= _start && page < _start + _cols;
  final _faceB = PageFace();
  PageFace _faceOf(int page) => _cols == 2 && page == _start + 1 ? _faceB : _face;

  /// The pages beside this one are read ahead, so a turn never waits.
  void _warm() {
    final s = _start;
    // (the pages shown first: those read ahead never push them out)
    for (final n in [..._shown, s - 1, s - 2, s + _cols, s + _cols + 1]) {
      if (n >= widget.meta.first && n <= widget.meta.last) widget.source.page(n).ignore();
    }
    for (final n in _shown) {
      _mark(n);
    }
    // (and what they wear, tajweed colours and the like: read with them, so the colours come with the page turned to)
    for (final n in [s + _cols, s - 1, s + _cols + 1, s - 2]) {
      if (n >= widget.meta.first && n <= widget.meta.last) _mark(n);
    }
    _reground();
  }

  // ---------- what the page wears whatever is touched: the subjects of the thematic division ----------
  // «التفصيل الموضوعي» (the web app's markTopics()): every subject shaded in one of two colours in turn, a bar
  // before its first word. The division is read the first time it is wanted.
  Topics? _topics;
  Waqf? _waqfGuide;
  bool _waqfAsked = false;
  PageGround _ground = PageGround.none;

  /// The reader's notes: what carries one is shaded on the page in the note's colour while «تمييز ما علّقت عليه» is
  /// on (the web app's paintNoted()).
  late final mine = Mine(widget.store);

  /// The copies of what the reader makes elsewhere: their Quran.com account, and Google Drive.
  late final QuranId? qid = widget.signIn == null ? null : QuranId(store: widget.store, mine: mine, meta: widget.meta, open: widget.signIn!, client: widget.web);
  late final DriveSync? drive = widget.google == null ? null : DriveSync(store: widget.store, mine: mine, google: widget.google!, client: widget.web);
  Timer? _syncFirst;
  void _syncMoved() {
    if (mounted) setState(() {});
  }

  void _mineMoved() => scheduleMicrotask(() {
    if (mounted) setState(() {});
  });

  /// What the page wears now (for the tests).
  PageGround get ground => _ground;

  bool get _topicsOn => widget.store.get('topics', '0') == '1';

  void _reground() {
    final on = _topicsOn;
    if (on && _topics == null) {
      widget.content
          .topics()
          .then((t) {
            if (!mounted || _topics != null) return;
            _topics = t;
            setState(_reground);
          })
          .catchError((_) {}); // (asked for again the next time a page is shown)
    }
    final strength = switch (widget.store.get('tpi', '2')) {
      '1' => .16,
      '3' => .52,
      _ => .32,
    };
    // «مرشد»: al-Husary's stops, read once (with every ayah's number of words)
    final wqOn = widget.store.get('waqf', '0') == '1';
    if (wqOn && _waqfGuide == null && !_waqfAsked) {
      _waqfAsked = true;
      () async {
        try {
          final all = await widget.ayat.load(), j = await widget.content.json('data/waqf.json');
          if (!mounted) return;
          _waqfGuide = Waqf.parse(j, (a) => all.row(a)?.words.length ?? 0);
          setState(_reground);
        } catch (_) {
          _waqfAsked = false; // (asked for again the next time a page is shown)
        }
      }();
    }
    final topics = on ? _topics : null, noted = widget.store.get('nhl', '1') == '1' ? mine.noted : const <String, Color>{}, waqf = wqOn ? _waqfGuide : null;
    if (!identical(topics, _ground.topics) || strength != _ground.strength || !mapEquals(noted, _ground.noted) || !identical(waqf, _ground.waqf)) {
      _ground = PageGround(topics: topics, strength: strength, noted: noted, waqf: waqf);
    }
  }

  /// The ayat of a subject chosen among the page's subjects: the window closes and they are shaded on the page.
  void showAyat(Set<String> ayat) {
    close();
    setState(() => _gone = ayat);
  }

  // ---------- the words and letters coloured on the page («تمييز الكلمات») ----------
  // One kind at a time (the web app's markGharib, markMut, markQir, markTajweed): the ghareeb's words in red, the
  // words of a phrase that recurs elsewhere in blue, the words the readers differ on in purple, or the letters of
  // the hukums of tajweed the reader chose, each in its category's colour.
  final _marks = <int, PageMarks>{};
  String _marksOf = '';

  /// What the marks kept are of: the kind, the services hidden and, for tajweed, the hukums chosen. Marks made for
  /// another choice are thrown away.
  String get _marksNow {
    final kind = widget.store.wordMark;
    return kind.isEmpty
        ? ''
        : '$kind|${widget.store.get('hidden', '[]')}|${switch (kind) {
            'tj' => '${widget.store.get('tjscheme', '')}|${widget.store.get('tjsoff', '{}')}|${widget.store.get('tjrules', 'null')}',
            'gharib' => widget.store.gharibBook,
            _ => '',
          }}';
  }

  /// The marks of the page shown.
  PageMarks get marks => _marksFor(_page);

  /// What [page] wears, when it was read already (the pages beside this one are read ahead).
  PageMarks marksOf(int page) => _marksFor(page);
  PageMarks _marksFor(int page) => _marksOf == _marksNow ? (_marks[page] ?? PageMarks.none) : PageMarks.none;

  Future<void> _mark(int page) async {
    final now = _marksNow, kind = widget.store.wordMark;
    if (now != _marksOf) {
      _marks.clear();
      _marksOf = now;
    }
    if (kind.isEmpty || _marks.containsKey(page)) return;
    final PageMarks? made;
    try {
      made = await switch (kind) {
        'gharib' => _gharibOf(page),
        'mut' => _mutOf(page),
        'qir' => _qirOf(page),
        'tj' => _tajweedOf(page),
        _ => Future<PageMarks?>.value(),
      };
    } catch (_) {
      return; // (asked for again the next time the page is shown)
    }
    if (made == null || now != _marksNow || now != _marksOf) return;
    _marks[page] = made;
    if (mounted && _onSpread(page) && !made.isEmpty) setState(() {});
  }

  /// The words of the ayat printed on [page], by their ayah.
  Future<Map<String, List<int>>> _wordsOn(int page) async {
    final out = <String, List<int>>{};
    for (final w in (await widget.source.page(page)).root.byClass('word')) {
      final k = w['data-word-key'], cut = k?.lastIndexOf(':') ?? -1;
      if (cut > 0) (out[k!.substring(0, cut)] ??= []).add(int.parse(k.substring(cut + 1)));
    }
    return out;
  }

  // The ghareeb's entries name, for each ayah, the words they explain («الكلمات»: one line for each entry, the place
  // of its word or words in the ayah, "3" or "3-5").
  Future<PageMarks?> _gharibOf(int page) async {
    final gp = widget.projects.gharib(widget.store.gharibBook);
    if (gp == null || _hiddenServices.contains(gp.id)) return null;
    // (of the 1405 print, the files of every page of the current print it spans)
    final data = <String, dynamic>{};
    for (final c in widget.content.edition?.filedPages(page) ?? [page]) {
      try {
        data.addAll((await widget.content.json(gp.file!.replaceAll('{page}', c.toString().padLeft(3, '0')))) as Map<String, dynamic>);
      } catch (_) {
        if (widget.content.edition?.old != true) rethrow;
      }
    }
    final words = <String>{};
    for (final e in data.entries) {
      final lines = e.value is Map ? '${e.value['الكلمات'] ?? ''}' : '';
      for (final line in lines.split(RegExp(r'\n+'))) {
        final range = RegExp(r'^\s*(\d+)\s*[-–]\s*(\d+)\s*$').firstMatch(line);
        final nums = range != null ? [for (var w = int.parse(range[1]!); w <= int.parse(range[2]!); w++) w] : [for (final m in RegExp(r'\d+').allMatches(line)) int.parse(m[0]!)];
        for (final w in nums) {
          words.add('${e.key}:$w');
        }
      }
    }
    return PageMarks(kind: 'gharib', words: words);
  }

  // Every word of the page that lies in a phrase which recurs elsewhere in the mushaf.
  Future<PageMarks?> _mutOf(int page) async {
    final d = await widget.content.mut(), words = <String>{};
    (await _wordsOn(page)).forEach((ayah, ns) {
      final ranges = d.by[ayah];
      if (ranges == null) return;
      for (final n in ns) {
        if (ranges.any((r) => n >= r.from && n <= r.to)) words.add('$ayah:$n');
      }
    });
    return PageMarks(kind: 'mut', words: words);
  }

  // The words the readers differ on: from the list made with the site; an ayah the list lacks is asked of the
  // service itself, and the words that have a reading there are taken.
  Future<PageMarks?> _qirOf(int page) async {
    Project? p;
    for (final x in widget.projects.all) {
      if (x.qiraat) {
        p = x;
        break;
      }
    }
    if (p == null || _hiddenServices.contains(p.id)) return null;
    final index = await widget.content.qiraatIndex(), words = <String>{};
    await Future.wait([
      for (final e in (await _wordsOn(page)).entries)
        () async {
          final ayah = e.key;
          if (index != null && !index.missing.contains(ayah)) {
            for (final n in index.words[ayah] ?? const <int>[]) {
              if (e.value.contains(n)) words.add('$ayah:$n');
            }
            return;
          }
          final Map<String, dynamic> data;
          try {
            data = await widget.content.entries(p!, Place(page: page, surah: int.parse(ayah.split(':')[0]), ayah: ayah));
          } catch (_) {
            return;
          }
          data.forEach((word, entry) {
            if (entry is Map && ContentSource.readings(entry['النص']).isNotEmpty) words.add(word);
          });
        }(),
    ]);
    return PageMarks(kind: 'qir', words: words);
  }

  // The letters of the hukums of tajweed the reader chose (the suggested ones until then); or, when the reader chose
  // a printed mushaf's way of colouring, the letters it colours.
  Future<PageMarks?> _tajweedOf(int page) async {
    final sc = await widget.content.tajweedScheme(widget.store.get('tjscheme', ''));
    if (sc != null) {
      final rows = await widget.content.tajweedSchemePage(page, sc.id), letters = <String, Map<int, String>>{};
      // (the colours of this way the reader switched off stay the ink's)
      final hidden = sc.hidden(sc.off(widget.store.get('tjsoff', '{}')));
      rows.forEach((word, draws) {
        final at = draws is List ? sc.letters(draws, hidden: hidden) : const <int, String>{};
        if (at.isNotEmpty) letters[word] = at;
      });
      return PageMarks(kind: 'tj', letters: letters);
    }
    final (rules, rows) = await (widget.content.tajweedRules(), widget.content.tajweedPage(page)).wait;
    final chosen = rules.chosen(widget.store.get('tjrules', 'null')), letters = <String, Map<int, String>>{};
    rows.forEach((word, chars) {
      final at = chars is List ? rules.letters(chars, chosen) : const <int, String>{};
      if (at.isNotEmpty) letters[word] = at;
    });
    return PageMarks(kind: 'tj', letters: letters);
  }

  Set<String> get _hiddenServices {
    try {
      return {...(jsonDecode(widget.store.get('hidden', '[]')) as List).cast<String>()};
    } catch (_) {
      return const {};
    }
  }

  // What the place window remembers while the app is open.
  final _sheetMemory = SheetMemory();

  /// Moves the page to [x] from where it stands, at once or over [ms] (ease-out), fading as it goes.
  Future<void> _slideTo(double x, int ms) async {
    _slide.stop();
    if (_slideTick != null) _slide.removeListener(_slideTick!);
    _slideTick = null;
    if (ms == 0 || MediaQuery.disableAnimationsOf(context)) {
      _dx.value = x;
      return;
    }
    final from = _dx.value;
    void tick() => _dx.value = from + (x - from) * Curves.easeOut.transform(_slide.value);
    _slide
      ..duration = Duration(milliseconds: ms)
      ..value = 0
      ..addListener(_slideTick = tick);
    try {
      await _slide.forward().orCancel;
    } on TickerCanceled {
      // another move took over
    }
  }

  /// Turns to the next page (1) or the one before (-1), as the buttons and the keys do: the facing page moves in, the
  /// leaf folds over by itself, or the new pages come in from their side.
  Future<void> go(int dir) async {
    if (_busy || !_canGo(dir) || _turnNow != null) return;
    if (dir > 0) stats?.read(); // turned on by the reader's own hand
    _busy = true;
    try {
      if (view != 'print') return await _turn(dir);
      // (the pages it turns to are read and drawn first: the turn then moves only what is drawn already)
      for (final n in _turnPages(dir).where(_inBook)) {
        try {
          await widget.source.page(n);
        } catch (_) {
          // the page says so itself
        }
      }
      if (!mounted) return;
      if (_besideWanted()) {
        setState(() {});
        await WidgetsBinding.instance.endOfFrame;
        if (!mounted) return;
      }
      final t = _turnOpen(dir, null);
      if (t == null) return await _turn(dir);
      if (t.kind == TurnKind.fold) {
        await WidgetsBinding.instance.endOfFrame;
        await _foldEnd(t, true);
      } else {
        await _slideEnd(t, dir);
      }
    } finally {
      _busy = false;
    }
  }

  /// The book's look joins two pages at the spine: on a tablet only (not a phone: the web app's bookOn()).
  bool get _bookOn => spine && _cols > 0 && (MediaQuery.sizeOf(context).shortestSide >= 600 || _phoneTwo) && _isBoxed;

  bool get _nextWord => widget.store.get('nextw', '0') == '1';

  /// «التقليب في شكل الكتاب»: the leaf folds under the finger («طيّ الورقة», as it comes) or the pages move over
  /// («انزلاق»). Ahmad, 28 Dec 2026: «واجعل خيار التقليب بالطي أحد الخيارات في طريقة محاكاة الكتاب».
  bool get _foldOn => spine && view == 'print' && widget.store.get('bookturn', 'fold') == 'fold' && !MediaQuery.disableAnimationsOf(context) && (_bookOn || (!_isBoxed && _cols == 1));

  /// How the pages turn to [dir] (the web app's turnKind): one page of the two that lie open only looks at the other.
  TurnKind _turnKind(int dir) {
    if (_cols == 1 && (dir > 0) == _page.isOdd) return TurnKind.side;
    return _foldOn ? TurnKind.fold : TurnKind.gap;
  }

  /// The pages a turn to [dir] needs beside those shown: with a leaf folded, the page on its back then the one under it.
  List<int> _turnPages(int dir) {
    final s = _start;
    if (_cols == 2) return dir > 0 ? [s + 2, s + 3] : [s - 1, s - 2];
    return _turnKind(dir) == TurnKind.fold ? [s + dir, s + 2 * dir] : [s + dir];
  }

  bool _inBook(int n) => n >= widget.meta.first && n <= widget.meta.last;

  /// Notes the pages to keep drawn beside those shown, and where each side's page stands; true when they changed.
  bool _besideWanted() {
    if (view != 'print') return false;
    final stage = _stageKey.currentContext?.findRenderObject();
    if (stage is! RenderBox || !stage.hasSize) return false;
    final slots = <bool, Rect>{};
    if (_isBoxed) {
      for (final n in _shown) {
        final box = _pageShots[n]?.currentContext?.findRenderObject();
        if (box is! RenderBox || !box.hasSize) return false;
        slots[n.isOdd] = stage.globalToLocal(box.localToGlobal(Offset.zero)) & box.size;
      }
    }
    final want = <int>{
      for (final dir in const [1, -1])
        if (_canGo(dir)) ..._turnPages(dir).where(_inBook),
    }.toList();
    final same = listEquals(want, _beside) && mapEquals(slots, _slots);
    _slots = slots;
    _beside = want;
    return !same;
  }

  /// Where page [n] stands over the stage when it is shown: the whole stage, or its side of the pages in their boxes.
  Rect _slot(int n, Size stage) => !_isBoxed ? Offset.zero & stage : (_cols == 2 ? _slots[n.isOdd] : _slots.values.firstOrNull) ?? Rect.zero;

  /// The leaf of page [n] inside its own box: a page that fills the screen keeps the table round its leaf.
  RRect _leafIn(int n, Size box) {
    if (_isBoxed) return RRect.fromRectAndRadius(Offset.zero & box, Radius.zero);
    const r = Radius.circular(15);
    final right = n.isOdd, rect = Rect.fromLTRB(right ? 0 : PageShell.leafOuter, _shellTop, box.width - (right ? PageShell.leafOuter : 0), box.height - _shellBottom);
    return right ? RRect.fromRectAndCorners(rect, topRight: r, bottomRight: r) : RRect.fromRectAndCorners(rect, topLeft: r, bottomLeft: r);
  }

  /// Begins a turn to [dir] (the web app's turnOpen), by the finger that came down [at] that point of the stage or by
  /// itself: none where the pages beside are not drawn yet (the page then turns plainly).
  Turn? _turnOpen(int dir, Offset? at) {
    final box = _stageKey.currentContext?.findRenderObject();
    if (view != 'print' || box is! RenderBox || !box.hasSize || (_isBoxed && _slots.isEmpty)) return null;
    bool ready(int d) => _canGo(d) && _turnPages(d).every((n) => !_inBook(n) || (_beside.contains(n) && widget.source.peek(n) != null));
    if (!ready(dir)) return null;
    final stage = box.size, kind = _turnKind(dir), pages = _turnPages(dir);
    Turn t;
    if (kind == TurnKind.fold && pages.every(_inBook)) {
      final lifted = _cols == 2 ? (dir > 0 ? _start + 1 : _start) : _page;
      final slot = _slot(lifted, stage), inBox = _leafIn(lifted, slot.size), leaf = inBox.outerRect.shift(slot.topLeft);
      final scroll = _stageScroll.hasClients ? _stageScroll.offset : 0.0;
      final y = at == null ? leaf.height * .7 : (at.dy - leaf.top).clamp(1.0, leaf.height - 1);
      final from = at == null ? 0.0 : math.max(0.0, dir > 0 ? at.dx - leaf.left : leaf.right - at.dx);
      final backSlot = _slot(pages[0], stage);
      t = Turn.fold(
        dir,
        leaf: leaf,
        backBox: _leafIn(pages[0], backSlot.size),
        backSlot: backSlot.topLeft,
        back: pages[0],
        under: pages[1],
        y: y,
        from: from,
        radius: _isBoxed ? 0 : 15,
        scroll: scroll,
      );
    } else {
      // (the pages that move over: with the book's edges between two pairs where a page stands alone on the screen, a
      // little of the table between two leaves, nothing between two pairs in their boxes)
      final screen = MediaQuery.sizeOf(context), bare = _isBoxed && screen.width > screen.height && screen.shortestSide < 600 && !_phoneTwo;
      TurnSide side(int d) {
        final k = _turnKind(d) == TurnKind.side ? TurnKind.side : TurnKind.gap;
        final framed = bare || (!spine && !_isBoxed);
        return TurnSide(
          d,
          k,
          _turnPages(d).take(_cols).where(_inBook).toList(),
          stage.width + (k == TurnKind.side ? 0 : (framed || (spine && !_isBoxed) ? BookGap.width : (spine ? 16 : 0))),
          framed: framed && k == TurnKind.gap,
        );
      }

      t = Turn.slide(dir, [side(dir), if (ready(-dir) && _turnKind(-dir) != TurnKind.fold) side(-dir)]);
    }
    setState(() => _turnNow = t);
    return t;
  }

  void _turnClose(Turn t, [int? page]) {
    if (!mounted) return;
    if (page != null && _stageScroll.hasClients && _stageScroll.offset != 0) _stageScroll.jumpTo(0);
    _dx.value = 0;
    setState(() {
      if (identical(_turnNow, t)) _turnNow = null;
      _beside = const [];
      if (page != null) {
        _page = page;
        _gone = const {};
        _found = const {};
      }
    });
    if (page != null) {
      widget.store.set('page', '$_page'); // the app opens next time where the reading was
      _warm();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => t.dispose());
  }

  /// The pages move over to those on [dir]'s side, or back where they stood (0).
  Future<void> _slideEnd(Turn t, int dir) async {
    final side = dir == 0 ? null : t.side(dir);
    t.ending = true;
    if (side == null) {
      await _slideTo(0, 160);
      return _turnClose(t);
    }
    final to = dir * side.off;
    await _slideTo(to, (140 + 160 * (to - _dx.value).abs() / side.off).round());
    _turnClose(t, math.max(widget.meta.first, _start + dir * _cols));
  }

  /// The leaf goes over, the screen moving to the page on its back (the web app's turnEnd), or lies down again.
  Future<void> _foldEnd(Turn t, bool over) async {
    t.ending = true;
    final w = t.leaf.width, p0 = t.px, lean0 = t.lean, self = p0 == 0 && over;
    final ms = over ? (320 + math.min(260.0, w / 3)) * (1 - p0 / (2 * w) / 2) + 60 : 120 + 200 * p0 / (2 * w);
    double both(double x) => x < .5 ? 2 * x * x : 1 - math.pow(-2 * x + 2, 2) / 2;
    _leafRun
      ..stop()
      ..duration = Duration(milliseconds: ms.round())
      ..value = 0;
    void tick() {
      final p = _leafRun.value;
      if (!over) {
        final e = 1 - math.pow(1 - p, 3).toDouble();
        t.fold(p0 * (1 - e), lean0 * (1 - e));
        return;
      }
      final e = both(math.min(1, p / (t.shift == 0 ? 1 : .72))), m = both(((p - .45) / .55).clamp(0.0, 1.0));
      if (t.scroll > 0 && _stageScroll.hasClients) _stageScroll.jumpTo(t.scroll * (1 - m));
      t.track = Offset(-t.dir * t.shift * m, t.scroll * m);
      // (by itself the leaf rises from its lower corner: it leans as it lifts and straightens as it lands)
      t.fold(p0 + (2 * w - p0) * e, self ? .3 * math.sin(math.pi * math.min(1, e * 1.6)) : lean0 * (1 - e));
    }

    _leafRun.addListener(tick);
    try {
      await _leafRun.forward().orCancel;
    } on TickerCanceled {
      // (the screen went away)
    } finally {
      _leafRun.removeListener(tick);
    }
    _turnClose(t, over ? math.max(widget.meta.first, _start + t.dir * _cols) : null);
  }

  /// A phone held sideways with «صفحتان»: the tablet's two pages and book (the web app's phoneTwo()).
  bool get _phoneTwo {
    final s = MediaQuery.sizeOf(context);
    return s.width > s.height && s.shortestSide < 600 && widget.store.get('mode', 'auto') == '2';
  }

  bool _isBoxed = false;

  /// A window stands over its veil (the index, the settings, a place's window, «مساحتي», the memorising session, the
  /// recitation's windows, «مشاركة», a list, the welcome round and the news).
  bool get _veiled =>
      _index ||
      _listenNow ||
      _settings ||
      _place != null ||
      _space ||
      _hifz ||
      _review ||
      _reciteGuide ||
      _syncIntro ||
      _sharing ||
      _over != null ||
      _about ||
      _appShare ||
      _welcome != null ||
      _news != null ||
      _updateShown;

  /// The colour of what the phone keeps for itself round the pages (its clock, its camera, its gestures' bar) in
  /// «شكل الكتاب»: the table, upright or sideways, and the book's paper round a phone's one page held sideways, which
  /// has no box; null without «شكل الكتاب». Ahmad, 26 Dec 2026, a video of two pages in full screen on a phone held
  /// sideways: «يبقى لون أبيض محيط بالصفحتين شكله مزعج جدا».
  Color? _round(MobinColors c) {
    if (!spine) return null;
    final screen = MediaQuery.sizeOf(context);
    return screen.width > screen.height && screen.shortestSide < 600 && !_phoneTwo ? c.leafPaper : c.table;
  }

  Future<void> _turn(int dir) async {
    final w = _stageWidth;
    await _slideTo(dir * w, 100);
    final next = math.max(widget.meta.first, _start + dir * _cols);
    try {
      await widget.source.page(next);
    } catch (_) {
      // the page says so itself
    }
    if (!mounted) return;
    setState(() {
      _page = next;
      _gone = const {};
      _found = const {};
    });
    widget.store.set('page', '$_page'); // the app opens next time where the reading was
    _warm();
    await _slideTo(-dir * w * 0.45, 0);
    await _slideTo(0, 150);
  }

  /// Goes straight to [page], from the index or from what a search found: the windows close and the page comes in
  /// with a short step from its side, a cue that the page has changed (the web app's turnNext and turnPrev). The
  /// [ayah] gone to is shaded; the words a search [found] are marked.
  Future<void> jumpTo(int page, [String? ayah, Set<String> found = const {}]) async {
    _slides++; // (a page the slider was still bringing is not waited for)
    if (_index || _place != null || _find || _gone.isNotEmpty || _found.isNotEmpty || found.isNotEmpty) {
      setState(() {
        _index = false;
        _place = null;
        _find = false;
        _gone = const {};
        _found = found;
      });
    }
    FocusManager.instance.primaryFocus?.unfocus();
    if (_onSpread(page) && page != _page && !_busy) {
      setState(() => _page = page); // the other of the two pages shown: nothing turns
      widget.store.set('page', '$_page');
    }
    if (page == _page && ayah != null && !_busy) setState(() => _gone = {ayah}); // already on its page: only shaded
    if (page == _page || page < widget.meta.first || page > widget.meta.last || _busy) return;
    _busy = true;
    try {
      final dir = page > _page ? 1 : -1;
      try {
        await widget.source.page(page);
      } catch (_) {
        // the page says so itself
      }
      if (!mounted) return;
      _zoom.value = Matrix4.identity();
      setState(() {
        _page = page;
        _zoomed = false;
      });
      widget.store.set('page', '$_page');
      _warm();
      if (ayah != null) setState(() => _gone = {ayah}); // the ayah gone to is shaded (the web app's jump())
      _cue = true;
      await _slideTo(-dir * 42, 0);
      await _slideTo(0, 320);
    } finally {
      _cue = false;
      _busy = false;
    }
  }

  // ---------- «بحث وتنقّل» ----------
  bool _find = false;
  final _findKey = GlobalKey<FindPanelState>();
  Set<String> _found = const {}; // the words a search found, on the ayah gone to from its results
  int _slides = 0;

  void setFind(bool on) {
    if (on == _find) return;
    if (!on) FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _find = on);
  }

  /// A touch anywhere outside the panel puts it away, so it never stands in the way of the page; the touch itself
  /// goes on to what is under it.
  void _touched(PointerDownEvent e) {
    if (_wpop != null) {
      final b = _wpopKey.currentContext?.findRenderObject();
      if (!(b is RenderBox && b.attached && (b.localToGlobal(Offset.zero) & b.size).contains(e.position))) wordPopClose();
    }
    if (!_find) return;
    final box = _findKey.currentContext?.findRenderObject();
    if (box is RenderBox && box.attached && (box.localToGlobal(Offset.zero) & box.size).contains(e.position)) return;
    setFind(false);
  }

  /// The slider's knob moved to [page]: the page follows it with the same short step, each one overtaking the one
  /// before it. The pages beside it are read ahead only once the finger lets go ([last]).
  Future<void> slideToPage(int page, {required bool last}) async {
    final step = ++_slides;
    if (page < widget.meta.first || page > widget.meta.last || _busy) return;
    if (_gone.isNotEmpty || _found.isNotEmpty) {
      setState(() {
        _gone = const {};
        _found = const {};
      });
    }
    if (page != _page) {
      try {
        await widget.source.page(page);
      } catch (_) {
        // the page says so itself
      }
      if (!mounted || step != _slides || _busy) return;
      final dir = page > _page ? 1 : -1;
      _zoom.value = Matrix4.identity();
      setState(() {
        _page = page;
        _zoomed = false;
      });
      widget.store.set('page', '$_page');
      _cue = true;
      await _slideTo(-dir * 42, 0);
      if (last) _warm();
      await _slideTo(0, 320);
      if (step == _slides && !_busy) _cue = false;
    } else if (last) {
      _warm();
    }
  }

  // ---------- touching the writing ----------
  // A finger opens a place on the page by a long press, so that resting or sliding a finger on the writing does
  // nothing: after 0.3 s what the press will open is shaded (the whole ayah, or the one word), after 0.45 s it opens.
  // A finger that moves 6 points before that is turning the page, not pressing.
  final _face = PageFace();
  _Press? _press;
  Object? _pressShown; // the target, once it is shaded
  Place? _place;
  Level _level = Level.ayah;
  Set<String> _gone = const {}; // the ayah gone to from the index, or the ayat of a subject chosen: shaded until the reader does something else
  bool _stepping = false;

  /// What one touch selects: the whole ayah (the web app's own default), or a single word.
  bool get _byAyah => widget.store.get('touch', 'ayah') == 'ayah';

  void _pressStart(Offset at) {
    _pressEnd();
    var page = _start, found = _face.at(at);
    if (found == null && _cols == 2) {
      page = _start + 1;
      found = _faceB.at(at);
    }
    if (found == null) return;
    final target = found;
    final p = _press = _Press(at, target, page);
    p.mark = Timer(const Duration(milliseconds: 300), () {
      if (mounted && identical(_press, p)) setState(() => _pressShown = target);
    });
    p.open = Timer(const Duration(milliseconds: 450), () {
      if (!mounted || !identical(_press, p)) return;
      _pressEnd();
      _giveUp(); // the lifting of this finger is nothing more: no tap, no turn
      HapticFeedback.lightImpact();
      if (p.page != _page) setState(() => _page = p.page); // the other of the two pages shown: it is the page now
      openAt(target);
    });
  }

  void _pressEnd() {
    final p = _press;
    _press = null;
    p?.mark?.cancel();
    p?.open?.cancel();
    if (_pressShown != null && mounted) setState(() => _pressShown = null);
  }

  /// The place of the first writing on the page shown (of [surah], when one is named).
  Place _placeOf(int page, [int? surah]) {
    final words = _onSpread(page) ? _faceOf(page).hits?.words : null;
    Hit? w;
    for (final h in words ?? const <Hit>[]) {
      if (surah == null || h.ayah.startsWith('$surah:')) {
        w = h;
        break;
      }
    }
    if (w == null) return Place(page: page, surah: surah ?? widget.meta.page(page).surahs.first, only: surah != null ? Level.surah : Level.page);
    return Place(page: page, surah: int.parse(w.ayah.split(':')[0]), ayah: w.ayah);
  }

  /// The kind of colour a word wears on the page now ("gharib", "mut", "qir"), if any.
  String? _coloured(Hit h) => !h.isMark && marks.words.contains(h.word) ? marks.kind : null;

  /// Whether a press on [h] opens the word by itself: touching by word, or a word the readers differ on while those
  /// are coloured; never a coloured word of the ghareeb or of a recurring phrase, which open their ayah.
  bool _opensWord(Hit h) {
    final kind = _coloured(h);
    return !h.isMark && (!_byAyah || kind == 'qir') && kind != 'gharib' && kind != 'mut';
  }

  /// The word of a recurring phrase last pressed while those were coloured: its phrases come first in its ayah's list.
  String mutFocus = '';

  /// Opens the window for what was pressed: an ayah's number or (touching by ayah) a word opens the ayah, a word
  /// (touching by word) opens the word, a surah's banner opens the surah. A coloured word opens what its colour
  /// stands for, whatever tab was open last: the readings of the word, the phrases of its ayah that recur, or the
  /// ghareeb of its ayah.
  void openAt(Object target) {
    if (target is SurahBanner) return open(_placeOf(_page, target.surah), Level.surah);
    if (target is! Hit) return;
    final surah = int.parse(target.ayah.split(':')[0]), ayah = Place(page: _page, surah: surah, ayah: target.ayah);
    final word = Place(page: _page, surah: surah, ayah: target.ayah, word: target.word, text: target.node['data-rasm-uthmani']);
    switch (_coloured(target)) {
      case 'qir':
        _sheetMemory.tab[Level.word] = 'qiraat-word';
        return open(word, Level.word);
      case 'mut':
        mutFocus = target.word!;
        _sheetMemory.tab[Level.ayah] = 'mutashabihat';
        return open(ayah, Level.ayah);
      case 'gharib':
        if (widget.projects.gharib(widget.store.gharibBook) case final gp?) {
          _sheetMemory.tab[Level.ayah] = gp.group ?? gp.id;
          if (gp.group != null) _sheetMemory.sub[gp.group!] = gp.id;
          return open(ayah, Level.ayah);
        }
    }
    if (target.isMark || _byAyah) return open(ayah, Level.ayah);
    open(word, Level.word);
  }

  // ---------- the quick tap on a word, and two quick taps on an ayah ----------
  // Touching by word, a quick tap on a word shows a small window of what the reader chose of its content (the web
  // app's wordPop): «المحتوى باللمسة السريعة» in the settings. Two quick taps on an ayah (by ayah anywhere on it, by
  // word on its number) put the reading mark (ق) on it (Ahmad, 20 Dec).
  _WordPopAt? _wpop;
  final _wpopKey = GlobalKey(), _stageKey = GlobalKey(), _barKey = GlobalKey(), _barFullKey = GlobalKey(), _searchKey = GlobalKey(), _playerKey = GlobalKey();
  ({String key, Duration at})? _dbl;

  static const _wtapAll = [('word-meanings', 'المعنى'), ('irab-word', 'الإعراب'), ('sarf-word', 'الصرف')];

  List<String> get _wordTap {
    try {
      final a = jsonDecode(widget.store.get('wtap', ''));
      if (a is List) return a.whereType<String>().toList();
    } catch (_) {}
    return const ['word-meanings'];
  }

  bool get _wtapOn => !_byAyah && widget.store.get('wtapon', '1') == '1' && _wordTap.isNotEmpty;

  /// What of the page is under a point of the screen, and the page it is on (of the two side by side).
  (Object, int, PageFace)? _hitAt(Offset at) {
    final a = _face.at(at);
    if (a != null) return (a, _start, _face);
    if (_cols == 2) {
      final b = _faceB.at(at);
      if (b != null) return (b, _start + 1, _faceB);
    }
    return null;
  }

  void wordPopClose() {
    if (_wpop != null) setState(() => _wpop = null);
  }

  void _wordPop(Hit h, int page, PageFace face) {
    final a = face.onScreen(h.rect.topLeft), b = face.onScreen(h.rect.bottomRight);
    if (a == null || b == null) return;
    final pop = _WordPopAt(h, page, Rect.fromPoints(a, b));
    setState(() => _wpop = pop);
    if (!_dock) setDock(true); // the search and the other floating tools come with the word's window (Ahmad)
    Timer(const Duration(milliseconds: 260), () {
      if (mounted && identical(_wpop, pop)) setState(() {}); // placed again once the tools have slid in
    });
    _wordPopLoad(pop);
  }

  Future<void> _wordPopLoad(_WordPopAt pop) async {
    final h = pop.hit, k = h.word!, a = h.ayah, hidden = _hiddenServices;
    final at = Place(page: pop.page, surah: int.parse(a.split(':')[0]), ayah: a, word: k, text: h.node['data-rasm-uthmani']);
    Project? proj(String id) {
      for (final p in widget.projects.all) {
        if (p.id == id && !hidden.contains(p.id)) return p;
      }
      return null;
    }

    final want = switch (_coloured(h)) {
      'qir' => const [('qiraat-word', 'القراءات')],
      'gharib' => const [('word-meanings', 'المعنى'), ('gharib', 'الغريب')],
      _ => [
        for (final x in _wtapAll)
          if (_wordTap.contains(x.$1)) x,
      ],
    };
    final parts = await Future.wait(
      want.map((x) async {
        final (id, label) = x;
        try {
          if (id == 'gharib') {
            final gp = widget.projects.gharib(widget.store.gharibBook);
            if (gp == null || hidden.contains(gp.id)) return null;
            final e = (await widget.content.entries(gp, at))[a];
            final t = e is Map ? '${e['النص'] ?? ''}'.trim() : '';
            if (t.isEmpty) return null;
            // the entry holds the ayah's rare words one line each, and «الكلمات» says which word each line is for: only this word's line
            final lines = t.split(RegExp(r'\n+')), of = '${(e as Map)['الكلمات'] ?? ''}'.split(RegExp(r'\n+')), wn = int.parse(k.split(':')[2]);
            bool hit(String line) {
              final r = RegExp(r'^\s*(\d+)\s*[-–]\s*(\d+)\s*$').firstMatch(line);
              if (r != null) return wn >= int.parse(r[1]!) && wn <= int.parse(r[2]!);
              return RegExp(r'\d+').allMatches(line).any((m) => int.parse(m[0]!) == wn);
            }

            final mine = lines.length == of.length
                ? [
                    for (final (i, l) in lines.indexed)
                      if (hit(of[i])) l,
                  ]
                : lines;
            return WordPopPart(label, (mine.isNotEmpty ? mine : lines).join('\n'));
          }
          final p = proj(id);
          if (p == null) return null;
          final e = (await widget.content.entries(p, at))[k];
          final t = e is Map ? e['النص'] : null;
          if (t == null || '$t'.trim().isEmpty) return null;
          if (p.qiraat) return ContentSource.readings(t).isNotEmpty ? WordPopPart(label, t, readings: true) : null;
          return WordPopPart(label, '$t'.trim());
        } catch (_) {
          return null;
        }
      }),
    );
    if (!mounted || !identical(_wpop, pop)) return; // closed, or another word, while it was fetched
    setState(() => pop.parts = parts.whereType<WordPopPart>().toList());
  }

  /// Where the word's window may stand, in the points of the screen's stage: the word, what it must not cover (the
  /// floating search, the player), and the highest it may go (under the top bar when it shows).
  ({Rect word, List<Rect> blocks, double top}) _popRoom(_WordPopAt pop) {
    final stage = _stageKey.currentContext?.findRenderObject();
    if (stage is! RenderBox || !stage.attached) return (word: pop.rect, blocks: const [], top: 10);
    Rect? rectOf(GlobalKey k) {
      final b = k.currentContext?.findRenderObject();
      if (b is! RenderBox || !b.attached || !b.hasSize) return null;
      return stage.globalToLocal(b.localToGlobal(Offset.zero)) & b.size;
    }

    final o = stage.globalToLocal(Offset.zero), wide = MediaQuery.sizeOf(context).width >= 700;
    final bar = _full ? (_barOverFull ? rectOf(_barFullKey) : null) : (_barLift < _barHeight ? rectOf(_barKey) : null);
    return (
      word: pop.rect.shift(o),
      blocks: [if (_barFoot) ?bar, if (_dock && !_reciting && (!wide || _full)) ?rectOf(_searchKey), if (_playing) ?rectOf(_playerKey)],
      top: !_barFoot && bar != null && bar.bottom > 0 ? bar.bottom + 6 : 10,
    );
  }

  void _dblTap(Object target, int page, Duration at) {
    final key = target is Hit && (target.isMark || _byAyah) ? target.ayah : '';
    final was = _dbl;
    _dbl = key.isEmpty ? null : (key: key, at: at);
    if (key.isEmpty || was == null || was.key != key || at - was.at > const Duration(milliseconds: 450)) return;
    _dbl = null;
    HapticFeedback.mediumImpact();
    final old = mine.marks['read'];
    if (old != null && old['key'] == key) return toast('علامة القراءة على هذه الآية من قبل.');
    setState(() => mine.setMark('read', key: key, page: page));
    toast(old != null ? 'نُقلت علامة القراءة إلى هذه الآية.' : 'وُضعت علامة القراءة على هذه الآية.');
  }

  void open(Place place, Level level) {
    setState(() {
      _index = false;
      _gone = const {};
      _place = place;
      _level = place.levels.contains(level) ? level : place.levels.first;
    });
  }

  // ---------- whose name signs the notes ----------
  bool _naming = false;
  VoidCallback? _afterName;

  bool get naming => _naming;

  /// Asks, once, whose name signs the reader's notes, when none is kept and it was not asked before; [then] is done
  /// once the question is answered or put off. Says whether it asked.
  bool askName([VoidCallback? then]) {
    if (_naming || mine.author.isNotEmpty || mine.authorAsked) return false;
    mine.askedAuthor();
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _naming = true;
      _afterName = then;
    });
    return true;
  }

  void _named(String? name) {
    if (name != null) {
      mine.author = name;
      toast(NameWindow.kept(name));
    }
    final then = _afterName;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _naming = false;
      _afterName = null;
    });
    then?.call();
  }

  /// A window in the middle of the screen; while the keyboard is up, in the middle of what the keyboard leaves and
  /// never taller than that less 10 (the web app's body.kb .modal). [window] is given the height it may take.
  Widget _overKeyboard(BuildContext context, double safeBottom, Widget Function(double room) window) {
    final under = math.max(0.0, MediaQuery.viewInsetsOf(context).bottom - safeBottom), up = under > 120;
    return LayoutBuilder(
      builder: (context, box) => Padding(
        padding: EdgeInsets.only(bottom: up ? under : 0),
        child: Center(child: window(up ? math.max(0, box.maxHeight - under - 10) : double.infinity)),
      ),
    );
  }

  void close() {
    if (_place == null &&
        _gone.isEmpty &&
        !_index &&
        !_settings &&
        _found.isEmpty &&
        !_listen &&
        !_listenNow &&
        _over == null &&
        !_hifz &&
        !_review &&
        !_reciteGuide &&
        !_syncIntro &&
        !_sharing &&
        !_space &&
        _report == null) {
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _report = null;
      _space = false;
      _review = false;
      _reciteGuide = false;
      _syncIntro = false;
      _sharing = false;
      _listen = false;
      _listenNow = false;
      _over = null;
      _hifz = false;
      _guide = false;
      _naming = false;
      _afterName = null;
      _place = null;
      _gone = const {};
      _found = const {};
      _index = false;
      _settings = false;
    });
  }

  // ---------- the welcome round, and what is new ----------
  int? _welcome; // the round's page shown (none: the round is closed)
  int? _resumeAt; // «أكمل الجولة ←» at the foot of the screen, and the page it comes back to
  int _timed = 0; // how many reciters are timed (said on the round's page of listening)
  List<NewsItem>? _news; // «جديد في «مبين»», and the item shown
  int _newsAt = 0;
  Timer? _greeting;
  bool get welcomeOpen => _welcome != null;
  int? get welcomeAt => _welcome;
  bool get resumeShown => _resumeAt != null;
  bool get newsOpen => _news != null;

  /// At the start: a first visit gets the welcome round and counts every new thing as seen; a later one, once the page
  /// is drawn and nothing is open, what was added since the last visit (the web app's welcomeDue and newsDue).
  void _greet() {
    final first = widget.store.get('apptour', '0') == '0';
    final welcome = first && widget.store.get('welcome', '0') != '1';
    if (first) widget.store.set('news', '$newsTop');
    if (!welcome && (int.tryParse(widget.store.get('news', '0')) ?? 0) >= newsTop) return;
    var tries = 0;
    _greeting = Timer.periodic(Duration(milliseconds: welcome ? 500 : 600), (t) {
      if (!mounted || ++tries > 450) return t.cancel();
      if (tries < 2 || _windowOpen || tours.on || _welcome != null || _resumeAt != null) return;
      t.cancel();
      welcome ? showWelcome() : showNews();
    });
  }

  /// The welcome round from page [at] (0: its start).
  void showWelcome([int at = 0]) {
    widget.store.set('welcome', '1');
    setState(() {
      _resumeAt = null;
      _welcome = at;
    });
    unawaited(
      recitations
          .reciters()
          .then((l) {
            if (mounted) setState(() => _timed = l.where((r) => r.timed && r.part == 0).length);
          })
          .catchError((_) {}),
    );
  }

  /// The round ends: with [buttons], the round of the app's buttons follows; skipped, it is not offered again.
  void endWelcome(bool buttons) {
    setState(() {
      _welcome = null;
      _resumeAt = null;
    });
    if (!buttons) return widget.store.set('apptour', '1');
    widget.store.set('apptour', '0');
    appTour();
  }

  void _welcomeNext() {
    final at = _welcome!;
    at < welcomePages.length - 1 ? setState(() => _welcome = at + 1) : endWelcome(true);
  }

  void _welcomeBack() {
    final at = _welcome!;
    at > 0 ? setState(() => _welcome = at - 1) : endWelcome(false);
  }

  /// «جرّبه»: the round steps aside and the service opens; «أكمل الجولة ←» brings it back on the next page.
  Future<void> _welcomeTry() async {
    final at = _welcome!, go = welcomePages[at].go;
    setState(() => _welcome = null);
    try {
      switch (go) {
        case WelcomeTry.tafsir:
          await _welcomeOpen('tafsir', Place(page: 42, surah: 2, ayah: '2:255'));
        case WelcomeTry.listen:
          await _welcomeOpen(null);
        case WelcomeTry.hifz:
          openHifz();
        case WelcomeTry.recite:
          if (!tasmee.on) await tasmee.start();
        case WelcomeTry.notes:
          await _welcomeOpen('my-notes-ayah');
        case null:
          break;
      }
    } catch (_) {}
    if (mounted) setState(() => _resumeAt = at + 1);
  }

  /// The window of an ayah on its tab ([tab]; none: the last one): the given one, or the first on the page read.
  Future<void> _welcomeOpen(String? tab, [Place? at]) async {
    if (at == null) {
      final rows = (await widget.ayat.load()).rows;
      final r = rows.where((x) => x.page == _page).firstOrNull ?? rows.where((x) => x.page >= _page).firstOrNull ?? rows.first;
      at = Place(page: r.page, surah: r.surah, ayah: '${r.surah}:${r.ayah}');
    }
    if (!mounted) return;
    if (at.page != _page) await jumpTo(at.page);
    if (!mounted) return;
    if (tab != null) _sheetMemory.tab[Level.ayah] = tab;
    open(at, Level.ayah);
  }

  /// «أكمل الجولة ←»: what «جرّبه» opened is closed, and the round goes on.
  Future<void> _welcomeResume() async {
    final at = _resumeAt ?? 0;
    close();
    if (tasmee.on) await tasmee.stop();
    if (mounted) showWelcome(at);
  }

  /// «جديد في «مبين»»: what came since the last one seen ([all]: everything), one thing to a page.
  void showNews({bool all = false}) {
    final seen = int.tryParse(widget.store.get('news', '0')) ?? 0;
    widget.store.set('news', '$newsTop');
    final list = newsSince(seen, all: all);
    if (list.isEmpty) return;
    setState(() {
      _news = list;
      _newsAt = 0;
    });
  }

  void closeNews() => setState(() => _news = null);

  // ---------- a newer app in the store ----------
  AppUpdate? _update; // what the store has now, newer than this app
  bool _updateShown = false;
  DateTime? _updateAsked;
  Timer? _updating;
  bool get updateOpen => _updateShown;

  /// When the app opens, and when it is come back to after half a day: a newer app is said in a window once for each
  /// version, when nothing is open and no sound is heard or recited; after that in «جديد التطبيق» only.
  Future<void> _askUpdate() async {
    final ask = widget.update, last = _updateAsked, now = DateTime.now();
    if (ask == null || (last != null && now.difference(last) < const Duration(hours: 12))) return;
    _updateAsked = now;
    final AppUpdate? got;
    try {
      got = await ask();
    } catch (_) {
      _updateAsked = null; // (no connection: asked again when the app is come back to)
      return;
    }
    if (!mounted) return;
    setState(() => _update = got);
    if (got == null || widget.store.get('upd', '') == got.version) return;
    var tries = 0;
    _updating?.cancel();
    _updating = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted || ++tries > 600) return t.cancel();
      if (tries < 2 || _windowOpen || tours.on || _resumeAt != null || _wirdQ != null || tasmee.on || (recital.on && !recital.paused)) return;
      t.cancel();
      widget.store.set('upd', _update!.version);
      setState(() => _updateShown = true);
    });
  }

  void closeUpdate() => setState(() => _updateShown = false);

  void _openUpdate() {
    if (_updateShown) closeUpdate();
    widget.openLink?.call(_update!.page);
  }

  // ---------- «حول التطبيق»: the logo's window ----------
  bool _about = false;
  bool get aboutOpen => _about;

  void openAbout() {
    close();
    if (_find) setFind(false);
    setState(() => _about = true);
  }

  void closeAbout() => setState(() => _about = false);

  // ---------- «شارك التطبيق» ----------
  bool _appShare = false;
  bool get appShareOpen => _appShare;

  void openAppShare() {
    close();
    setState(() {
      _about = false;
      _appShare = true;
    });
  }

  void closeAppShare() => setState(() => _appShare = false);

  /// From its foot to a section of the settings.
  void _aboutTo(SettingsTab t) {
    closeAbout();
    if (t == SettingsTab.news) widget.store.set('news', '$newsTop');
    setState(() => _settingsTab = t);
    setSettings(true);
  }

  // ---------- «إبلاغ عن خطأ» ----------
  ReportPlace? _report; // what is being reported, while its window is open (over the place window)
  int _reportN = 0;
  late final http.Client _web = widget.web ?? http.Client();
  late final Reporter reporter = FanarReporter(_web);
  bool get reportOpen => _report != null;

  void openReport(ReportPlace p) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _report = p;
      _reportN++;
    });
  }

  void closeReport() {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _report = null);
  }

  // ---------- «مساحتي» ----------
  bool _space = false;
  SpaceTab _spaceTab = SpaceTab.home; // (the tab it was left on, as the web app's acTab)
  bool get spaceOpen => _space;

  void openSpace([SpaceTab? tab]) {
    close();
    setState(() {
      _space = true;
      if (tab != null) _spaceTab = tab;
    });
  }

  /// Opens the place of one of the reader's notes ("ayah:2:7", "word:2:7:3", "surah:2", "page:3") on the tab of the
  /// reader's notes (the web app's openNote).
  Future<void> openNote(String id) async {
    final v = mine.note(id);
    if (v == null) return;
    final a = id.split(':'), level = Level.values.byName(a[0]), ayat = await widget.ayat.load();
    final ayah = a.length >= 3 ? '${a[1]}:${a[2]}' : null;
    final page = (v['page'] as num?)?.toInt() ?? (ayah != null ? ayat.row(ayah)?.page : null) ?? (level == Level.surah ? widget.meta.surahs[int.parse(a[1])]!.page : int.parse(a[1]));
    final surah = (v['surah'] as num?)?.toInt() ?? (level == Level.page ? widget.meta.page(page).surahs.first : int.parse(a[1]));
    if (!mounted) return;
    close();
    await jumpTo(page);
    if (!mounted) return;
    _sheetMemory.tab[level] = 'my-notes-${level.name}';
    open(Place(page: page, surah: surah, ayah: ayah, word: level == Level.word ? id.substring(5) : null, text: v['text'] as String?), level);
  }

  // ---------- the recitations: listening and memorising ----------
  late final recitations = Recitations(widget.content, widget.store, kept: widget.kept);
  late final Recital recital = Recital(
    recitations: recitations,
    store: widget.store,
    meta: widget.meta,
    out: widget.audio ?? NoAudio(),
    mine: mine,
    say: toast,
    onAyah: (surah, ayah) async {
      await _show(_pageOf(surah, ayah));
      _keepInView((h) => h.ayah == '$surah:$ayah', center: false);
    },
    onPage: _show,
    awake: (hold) {
      _held = hold;
      _wake();
    },
    ear: widget.ear,
    mic: widget.mic,
    ayat: widget.ayat,
    clock: widget.clock,
    ticking: widget.ticking,
  );
  bool _held = false; // a recitation keeps the screen lit while it lasts

  // The player's bar stands at the foot of the screen while a recitation goes: the page gives it its room, drawn
  // smoothly to its new size as it is for full screen.
  late final _footFit = AnimationController(vsync: this, duration: const Duration(milliseconds: 240));
  late final _footEase = CurvedAnimation(parent: _footFit, curve: const Cubic(.2, .7, .3, 1));
  double _playerHeight = 72;
  bool _playing = false;

  bool get playing => _playing;

  /// The room the player takes under the page at this moment (its height, 4 over it and 6 under it).
  double get _footBars => ((_reciting ? _reciteHeight : _playerHeight) + 10) * _footEase.value;

  /// All the room taken under the page: the player's or the recitation's, and the bar's when it stands at the foot.
  double get _foot => _footBars + _barUnder;

  void _recitalMoved() {
    if (!mounted || recital.on == _playing) return;
    if (recital.on && tasmee.on) tasmee.stop(); // one bar at the foot, one listener at a time
    setState(() => _playing = recital.on);
    _footMoved();
  }

  void _footMoved() {
    final up = _playing || _reciting;
    if (MediaQuery.disableAnimationsOf(context) || _zoomed) {
      _footFit.value = up ? 1 : 0;
    } else if (up) {
      _footFit.forward();
    } else {
      _footFit.reverse();
    }
  }

  // ---------- «تسميع»: the reader recites and the page follows ----------
  late final Tasmee tasmee = Tasmee(
    ear: widget.ear ?? NoEar(),
    mic: widget.mic ?? NoMic(),
    sounds: widget.sounds,
    soundFiles: widget.soundFiles,
    told: (words) => toast(words, const Duration(seconds: 9)),
    store: widget.store,
    ayat: widget.ayat,
    screen: _ReciteSide(this),
    mine: mine,
    awake: (hold) {
      _reciteHeld = hold;
      _wake();
    },
    judge: widget.engine ?? engineAside,
    ticking: widget.ticking,
    sample: widget.reciteSample,
    planned: (said) {
      if (said.isNotEmpty) toast(said.last);
      _plansMoved();
    },
    voice: recital.phrase,
  );
  bool _reciting = false, _reciteHeld = false, _review = false, _reciteGuide = false;

  /// «تمّت أول مزامنة», once on this device after its first sync with Drive.
  bool _syncIntro = false;
  bool get syncIntroOpen => _syncIntro;

  /// «مشاركة» over the window it came from: what it opened with, what else it offers.
  bool _sharing = false;
  ShareDoc? _shareDoc;
  ShareChoices _shareChoices = const ShareChoices();
  int _shareN = 0;
  bool get shareOpen => _sharing;

  void openShare(ShareDoc? doc, ShareChoices choices) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _shareDoc = doc;
      _shareChoices = choices;
      _sharing = true;
      _shareN++;
    });
  }

  void closeShare() => setState(() => _sharing = false);

  /// «مشاركة» of a mark or a note in «بياناتي» (the web app opens its place first, then shares it).
  Future<void> shareItem(String k) async {
    if (Mine.markKinds.any((x) => x.$1 == k)) {
      final v = mine.marks[k];
      if (v == null) return;
      close();
      jumpTo((v['page'] as num).toInt(), v['key'] as String);
    } else {
      await openNote(k);
    }
    final d = docOf(k, mine, widget.meta, where: (k, v) => noteWhere(widget.meta, k, v));
    if (d != null && mounted) openShare(d, const ShareChoices());
  }

  /// While the page is coloured by tajweed: the coloured letters of every page what is shared stands on (the web app's
  /// inkAyah shares the colours shown: Ahmad, 19 Dec 2026).
  Future<Map<String, Map<int, String>>> _shareTj(ShareDoc d, int Function(String key) pageOfAyah) async {
    final pages = <int>{
      if (d.range case final r?)
        for (var a = r.from; a <= r.to; a++) pageOfAyah('${r.surah}:$a'),
      for (final s in d.sections ?? const <ShareSection>[]) s.page,
      ?d.page,
    }..remove(0);
    final out = <String, Map<int, String>>{};
    for (final p in pages) {
      try {
        out.addAll((await _tajweedOf(p))?.letters ?? const {});
      } catch (_) {
        // (that page's colours could not be read: its letters stay in ink)
      }
    }
    return out;
  }

  /// The card of what is shared: the ayah wears the colours of its page that the content is about.
  Future<CardPaint> _sharePaint(ShareDoc d, int pageH) async {
    final all = await widget.ayat.load();
    final art = CardArt(
      page: widget.source.page,
      marks: d.page == null ? PageMarks.none : _marksFor(d.page!),
      ayat: widget.store.get('ayat', '1') == '1',
      tj: widget.store.wordMark == 'tj' ? await _shareTj(d, (k) => all.row(k)?.page ?? 0) : const {},
    );
    return paintDoc(d, art, pageH: pageH, pageOfAyah: (k) => all.row(k)?.page ?? 0);
  }

  /// The document to print of what is shared (printDoc), in the app's own fonts.
  Future<String> _sharePrint(ShareDoc d) async {
    final all = await widget.ayat.load();
    final quran = widget.store.get('ayat', '1') == '1';
    final art = CardArt(
      page: widget.source.page,
      marks: d.page == null ? PageMarks.none : _marksFor(d.page!),
      ayat: quran,
      tj: widget.store.wordMark == 'tj' ? await _shareTj(d, (k) => all.row(k)?.page ?? 0) : const {},
    );
    return printHtml(
      d,
      art,
      pageOfAyah: (k) => all.row(k)?.page ?? 0,
      fonts: await PrintFonts.load(rootBundle, quran: quran),
    );
  }

  /// A video of what is shared (the web app's reciteVideo and videoOf), made in the app's own folder and handed back.
  Future<Uint8List> _shareVideo(ShareDoc d, String? reciter, void Function(double frac) onTick) async {
    final s = widget.sounds, files = widget.soundFiles, dir = files?.dir;
    if (s == null || files == null || dir == null) throw const VideoError('هذا الجهاز لا يصنع الفيديو.');
    final out = File('${dir.path}/videos/share-${DateTime.now().millisecondsSinceEpoch}.mp4');
    try {
      bool ok;
      if (reciter == null) {
        final v = d.voice, f = v == null ? null : files.voice('${v['id']}');
        if (v == null || f == null || !await f.exists()) throw const VideoError('التعليق الصوتي ليس على هذا الجهاز بعد.');
        final card = await _sharePaint(d, 0);
        ok = await voiceVideo(card.pages.first, f.path, (v['ms'] as num).toInt(), s, out.path, onTick: onTick);
      } else {
        final r = d.range!, tr = await recitations.track(reciter, r.surah), fine = await recitations.fine(reciter, r.surah);
        final who = (await recitations.reciters()).where((x) => x.id == reciter).firstOrNull;
        final card = await _sharePaint(who == null ? d : d.withFoot(reciterFoot(who)), 0);
        ok = await reciteVideo(RecitedLayers(card, r, tr, fine), tr.url, s, out.path, onTick: onTick);
      }
      if (!ok) throw const VideoError('تعذّر تجهيز الملف.');
      return await out.readAsBytes();
    } finally {
      if (await out.exists()) await out.delete();
    }
  }

  /// The plain writing of what is shared (docText): each ayah's words read from its page.
  Future<String> _shareText(ShareDoc d) async {
    final all = await widget.ayat.load();
    return docText(d, widget.content.ayahPlain, pageOf: (k) => all.row(k)?.page ?? 0);
  }

  double _reciteHeight = 48;

  bool get reciting => _reciting;
  bool get reviewOpen => _review;
  bool get reciteGuideOpen => _reciteGuide;

  void _tasmeeMoved() {
    if (!mounted || tasmee.on == _reciting) return;
    if (tasmee.on && recital.on) recital.stop();
    setState(() {
      _reciting = tasmee.on;
      if (!_reciting) {
        _review = false;
        _reciteGuide = false;
      }
    });
    _footMoved();
    // the first time: what each tool of the bar is (once the bar is drawn)
    if (_reciting) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _reciting) tours.start('tstour', reciteSteps);
      });
    }
  }

  /// The words drawn on each line of a page, as the recitation asks for them.
  final _lines = <int, List<List<String>>>{};
  List<List<String>>? _linesOf(int page) {
    final kept = _lines[page];
    if (kept != null) return kept;
    final p = widget.source.peek(page);
    if (p == null) return null;
    if (_lines.length > 12) _lines.clear();
    return _lines[page] = [
      for (final line in p.lines) [for (final w in line.byClass('word')) ?w['data-word-key']],
    ];
  }

  void setReview(bool on) {
    if (on != _review && (!on || tasmee.flags.isNotEmpty)) setState(() => _review = on);
  }

  void setReciteGuide(bool on) {
    if (on != _reciteGuide) setState(() => _reciteGuide = on);
  }

  /// «اذهب إلى الموضع» in the review list: the window closes, and the word's page comes when it is another.
  void _goToFlag(String word) {
    setReview(false);
    final k = word.split(':').map(int.parse).toList();
    _show(_pageOf(k[0], k[1]));
  }

  /// «خيارات مشاركة التلاوة» in the settings: the SDK's own sharing settings, over the app.
  Future<String> openSharing() async {
    try {
      final ear = widget.ear;
      if (ear == null || !ear.hasKey) throw const EarError('invalid_key');
      await ear.openSharing();
      return '';
    } catch (e) {
      return errorWords(e);
    }
  }

  /// The page comes with no turning (the recitation reached an ayah that is not on the page shown).
  Future<void> _show(int page) async {
    if (page == _page || _busy || page < widget.meta.first || page > widget.meta.last) return;
    try {
      await widget.source.page(page);
    } catch (_) {
      // the page says so itself
    }
    if (!mounted || page == _page || _busy) return;
    _zoom.value = Matrix4.identity();
    setState(() {
      _page = page;
      _zoomed = false;
    });
    widget.store.set('page', '$_page');
    _warm();
  }

  // ---------- the usage counts (lib/data/stats.dart) ----------
  Timer? _statTimer;
  Map<int, PageSum>? _pageSums;

  void _statTouch(PointerEvent _) => stats?.touched();

  void _statStart() {
    if (WidgetsBinding.instance.lifecycleState case null || AppLifecycleState.resumed || AppLifecycleState.inactive) stats?.shown();
    GestureBinding.instance.pointerRouter.addGlobalRoute(_statTouch);
    // (not while the app is opening)
    _statTimer = Timer(const Duration(seconds: 5), () async {
      if (await pageSums(widget.ayat) case final sums? when mounted) {
        _pageSums = sums;
        _statTimer = Timer.periodic(const Duration(seconds: 1), (_) {
          // a page read in «تسميع» is recited, not read by the eye; and a page under a window is not being read
          if (_reciting || _windowOpen) return;
          stats?.second([_start, if (_cols == 2) _start + 1].where(_inBook).toList(), _pageSums!);
        });
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // (what was heard is counted before the app may be put away for good)
    if (state == AppLifecycleState.paused || state == AppLifecycleState.detached) {
      recital.leaving();
      tasmee.leaving();
      if (state == AppLifecycleState.paused) unawaited(stats?.hidden());
    }
    if (state == AppLifecycleState.resumed) {
      stats?.shown();
      if (_statusPut) _tellStatusBar(); // (the phone may have brought its bar back meanwhile)
      drive?.resumed();
      qid?.resumed();
      unawaited(_askUpdate());
    }
  }

  // A list opened over whatever window is open (the reciters, the choices of a box), with its own veil.
  WidgetBuilder? _over;

  bool get listOpen => _over != null;

  void _closeOver() {
    if (_over != null) setState(() => _over = null);
  }

  void _openChoices(String title, List<(String, String)> choices, String chosen, ValueChanged<String> onPick, {Set<String> off = const {}}) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(
      () => _over = (context) => ChoiceList(
        title: title,
        choices: choices,
        chosen: chosen,
        off: off,
        colors: widget.colors,
        onPick: (v) {
          _closeOver();
          if (v != chosen) onPick(v);
        },
        onClose: _closeOver,
      ),
    );
  }

  void _openReciters(List<Reciter> list, String chosen, String Function(Reciter r) timed, ValueChanged<String> onPick) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(
      () => _over = (context) => ReciterList(
        reciters: list,
        chosen: chosen,
        timed: timed,
        colors: widget.colors,
        favourite: widget.store.get('favrec', ''),
        // (the settings' own list, which begins with «آخر قارئ استمعت إليه», chooses the favourite itself)
        onStar: list.any((r) => r.id.isEmpty) ? null : (id) => setState(() => recital.star(id)),
        onPick: (id) {
          _closeOver();
          if (id != chosen) onPick(id);
        },
        onClose: _closeOver,
      ),
    );
  }

  /// The reciter's name in the player: the list of reciters; another one goes on from the ayah being heard.
  Future<void> changeReciter() async {
    final List<Reciter> list;
    var fine = const <String, List<int>>{};
    try {
      list = await recitations.reciters();
    } catch (_) {
      return;
    }
    try {
      fine = await recitations.fineSurahs();
    } catch (_) {
      // (the lines then say «على مستوى الآية» only)
    }
    final now = recital.asked?.reciter;
    if (!mounted || now == null) return;
    _openReciters(list, now, (r) => timedDownTo(r, fine[r.id] ?? const [], (s) => widget.meta.surahs[s]!.name), recital.changeReciter);
  }

  // «استماع» in a place's window (the web app's lisGo and #lisbox).
  bool _listen = false;

  bool get listenOpen => _listen;

  void openListen() {
    if (_place != null && !_listen) setState(() => _listen = true);
  }

  void closeListen() {
    if (!_listen) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _listen = false);
  }

  // «استماع» in the top bar: a window of its own (the web app's #lisnow).
  bool _listenNow = false;
  bool get listenNowOpen => _listenNow;

  void openListenNow() {
    close();
    setFind(false);
    setState(() => _listenNow = true);
  }

  /// The index's listening button: plays at once, once, with the last reciter chosen (Ahmad's choice, 28 Dec 2026): a
  /// surah, or a juz, a hizb or a quarter.
  Future<void> listenIndex(int? surah, Span? span) async {
    if (tasmee.on) unawaited(Future.sync(tasmee.stop));
    close();
    try {
      final list = await recitations.reciters();
      if (list.isNotEmpty && !list.any((r) => r.id == recital.hz.reciter)) recital.keep(recital.hz.copyWith(reciter: list[0].id));
      final reciter = list.where((r) => r.id == recital.hz.reciter).firstOrNull;
      if (span != null && reciter != null && !span.timedFor(widget.meta, reciter)) {
        if (mounted) toast('تلاوة ${reciter.short} غير مزمّنة، فتُسمع منها السورة كاملة فقط. اختر قارئًا آخر من زر «استماع».', const Duration(seconds: 7));
        return;
      }
    } catch (_) {
      // (what cannot be read is said when the recitation is asked for)
    }
    if (!mounted) return;
    await (span != null ? recital.listenSpan(span) : recital.listenSurah(surah!, next: false));
  }

  void _play(ListenEntry e) {
    final c = listenOf(recital.hz, widget.store, e);
    close();
    recital.start(c);
  }

  // «الحفظ بالتكرار المتقاطع»: the window where a memorising session is set, and the one that explains the method.
  bool _hifz = false, _guide = false;
  ({int surah, int from, int to})? _hifzAt;
  int _hifzOpened = 0;

  bool get hifzOpen => _hifz;
  bool get guideOpen => _guide;

  /// Opens the window, on a passage ([at]) or on the one kept. From the bar ([first]), the method is explained the
  /// first time.
  void openHifz({({int surah, int from, int to})? at, bool first = false}) {
    close();
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _find = false;
      _hifz = true;
      _hifzAt = at;
      _hifzOpened++;
      if (first && widget.store.get('hzguide', '0') != '1') {
        widget.store.set('hzguide', '1');
        _guide = true;
      }
    });
  }

  void setGuide(bool on) {
    if (on != _guide) setState(() => _guide = on);
  }

  // ---------- the settings ----------
  bool _settings = false;
  SettingsTab _settingsTab = SettingsTab.mushaf; // the section it was last left on

  void setSettings(bool on) {
    if (on == _settings) return;
    if (!on) return close();
    setState(() {
      _settings = true;
      if (_settingsTab == SettingsTab.bar) _settingsTab = SettingsTab.look; // (a page inside it, not a place to begin at)
      _index = false; // the settings take the place of whatever window was open
      _place = null;
      _gone = const {};
      _find = false;
    });
    _settingsTour(again: false);
  }

  /// The round of the settings' section shown (setTour): by itself only what a later update added to it; with
  /// [again] (its «؟»), all of it. (Once the window is drawn.)
  void _settingsTour({required bool again}) {
    void go() {
      final steps = settingsSteps[_settingsTab.name];
      if (!mounted || !_settings) return;
      if (steps == null) return again ? toast(SettingsSheet.noTour) : null;
      tours.start('settour-${_settingsTab.name}', steps, again: again);
    }

    if (again) return go();
    WidgetsBinding.instance.addPostFrameCallback((_) => go());
  }

  /// «تلميحات التطبيق»: every round of the app shown again, beginning with the app's own, once the window is closed
  /// and the page is drawn; the tools of the bar stand still meanwhile.
  void appTour() {
    for (final k in appTourKeys) {
      widget.store.set(k, '0');
    }
    close();
    tours.asked = true;
    setDock(true, keep: true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final size = MediaQuery.sizeOf(context);
      tours.start(
        'apptour',
        appSteps(
          finger: true,
          phone: BarOrder.read(widget.store, phone: !TopBar.findInBar(size)).placed(tight: false).$2.isNotEmpty,
          foot: _barFoot,
        ),
      );
    });
  }

  /// «تلميحات التسميع»: the recitation begins anew, and its bar's round is shown whole.
  void reciteTour() {
    widget.store.set('tstour', '0');
    tours.asked = true;
    close();
    unawaited(() async {
      if (tasmee.on) await tasmee.stop();
      await tasmee.start();
    }());
  }

  /// «اختيار الأحكام الملوّنة» (under the colours of tajweed in a place's window): the settings open on «المظهر
  /// والتلوين», at the hukums coloured when the page is coloured by tajweed.
  int _rulesAsked = 0;
  void openRules() {
    close();
    setState(() {
      _settingsTab = SettingsTab.look;
      _rulesAsked++;
    });
    setSettings(true);
  }

  bool _keptBusy = false;

  // A download of a recitation began or ended: the screen is held, or left to the reader's choice again.
  void _keptMoved() {
    final busy = widget.kept?.busy != null;
    if (busy == _keptBusy) return;
    _keptBusy = busy;
    _wake();
  }

  /// The screen stays lit while the app is in front of the reader, unless the reader turned that off.
  void _wake() {
    // (and while a recitation is being brought to the phone: a phone that sleeps stops the download)
    widget.keepAwake?.call(_held || _reciteHeld || widget.kept?.busy != null || widget.store.get('awake', '1') == '1').catchError((_) {});
  }

  /// The spine's shade on the screen's own edge («شكل الكتاب» on a phone).
  bool get spine => widget.store.get('book', '0') == '1' && widget.store.get('view', 'print') == 'print';

  // A short word to the reader over the foot of the screen, gone by itself (the web app's toast()).
  String? _toast;
  Timer? _toastTimer;

  void toast(String words, [Duration stay = const Duration(milliseconds: 4200)]) {
    _toastTimer?.cancel();
    setState(() => _toast = words);
    _toastTimer = Timer(stay, () {
      if (mounted) setState(() => _toast = null);
    });
  }

  void setLevel(Level l) {
    if (_place != null && _place!.levels.contains(l)) setState(() => _level = l);
  }

  /// The page an ayah is on.
  int _pageOf(int surah, int ayah) {
    int ord(String k) {
      final p = k.split(':');
      return int.parse(p[0]) * 1000 + int.parse(p[1]);
    }

    final at = surah * 1000 + ayah;
    return widget.meta.pages.firstWhere((p) => ord(p.first) <= at && at <= ord(p.last), orElse: () => widget.meta.pages.last).page;
  }

  /// To the next or the previous of what the window shows: page, surah, ayah or word (the web app's step()).
  Future<void> step(int dir) async {
    final at = _place;
    if (at == null || _stepping) return;
    _stepping = true;
    try {
      final meta = widget.meta;
      Place? to;
      if (_level == Level.page) {
        final page = at.page + dir;
        if (page < meta.first || page > meta.last) return;
        final first = meta.page(page).first;
        to = Place(page: page, surah: int.parse(first.split(':')[0]), ayah: first);
      } else if (_level == Level.surah) {
        final sn = at.surah + dir;
        if (!meta.surahs.containsKey(sn)) return;
        to = Place(page: meta.pages.firstWhere((p) => p.surahs.contains(sn)).page, surah: sn, ayah: '$sn:1');
      } else {
        final k = at.ayah!.split(':').map(int.parse).toList();
        var s = k[0], a = k[1];
        // the ayah before or after, across the surahs
        bool move(int d) {
          a += d;
          if (a < 1) {
            if (!meta.surahs.containsKey(s - 1)) return false;
            s--;
            a = meta.surahs[s]!.ayahs;
          } else if (a > meta.surahs[s]!.ayahs) {
            if (!meta.surahs.containsKey(s + 1)) return false;
            s++;
            a = 1;
          }
          return true;
        }

        Future<List<Hit>> wordsOf(int s, int a) async {
          final page = await widget.source.page(_pageOf(s, a));
          final layout = PageLayout.fit(page, 300, 600); // (any: only the words are asked for)
          return PageHits.of(page, layout).words.where((h) => h.ayah == '$s:$a').toList();
        }

        if (_level == Level.ayah) {
          if (!move(dir)) return;
          to = Place(page: _pageOf(s, a), surah: s, ayah: '$s:$a');
        } else {
          var w = int.parse(at.word!.split(':')[2]) + dir;
          var words = await wordsOf(s, a);
          if (w < 1 || w > words.length) {
            if (!move(dir)) return;
            words = await wordsOf(s, a);
            w = dir < 0 ? words.length : 1;
          }
          final hit = words.cast<Hit?>().firstWhere((h) => h!.word == '$s:$a:$w', orElse: () => null);
          to = Place(page: _pageOf(s, a), surah: s, ayah: '$s:$a', word: '$s:$a:$w', text: hit?.node['data-rasm-uthmani'] ?? '');
        }
      }
      final target = to;
      if (target.page != _page) {
        try {
          await widget.source.page(target.page);
        } catch (_) {
          // the page says so itself
        }
      }
      if (!mounted || _place == null) return;
      // (the page comes with no turning: the window stands over it)
      if (target.page != _page) _zoom.value = Matrix4.identity();
      setState(() {
        if (target.page != _page) {
          _page = target.page;
          _zoomed = false;
        }
        _place = target;
      });
      widget.store.set('page', '$_page');
      _warm();
    } finally {
      _stepping = false;
    }
  }

  PageLit _lit([int? of]) {
    final page = of ?? _page;
    final ayahs = <String>{..._gone};
    String? word, pressedWord;
    int? surah, pressedSurah;
    var head = false, foot = false;
    final shown = _pressShown;
    if (shown is SurahBanner) pressedSurah = shown.surah;
    if (shown is Hit) {
      if (_opensWord(shown)) {
        pressedWord = shown.word;
      } else {
        ayahs.add(shown.ayah);
      }
    }
    if (_wpop case final w? when w.page == page) pressedWord = w.hit.word;
    final at = _place;
    if (at != null) {
      switch (_level) {
        case Level.word:
          word = at.word;
        case Level.ayah:
          if (at.ayah != null) ayahs.add(at.ayah!);
        case Level.surah:
          surah = at.surah;
          head = widget.meta.page(page).surahs.first == at.surah && (_cols == 1 || at.page == page);
        case Level.page:
          foot = at.page == page;
      }
    }
    return PageLit(
      ayahs: ayahs,
      found: _found,
      marks: _marksFor(page),
      ground: _ground,
      heard: recital.heard,
      follow: recital.following.value,
      recite: tasmee.lit,
      word: word,
      pressedWord: pressedWord,
      surah: surah,
      pressedSurah: pressedSurah,
      head: head,
      foot: foot,
      bookmarks: [
        for (final (kind, _, _) in Mine.markKinds)
          if (mine.marks[kind] case final m?) (kind, m['key'] as String),
      ],
      wird: _wirdOn(page),
    );
  }

  // ---------- the plans: today's wird on the page, its end asked about, the reminders, a wird gone to ----------
  int get _nowMs => widget.clock?.call() ?? DateTime.now().millisecondsSinceEpoch;
  Mushaf get _mushaf => Mushaf.of(widget.meta);
  late final Reminders _reminders = widget.reminders ?? NoReminders();

  /// The ayahs of [page] in the reading plan's wird, while it is shaded («تظليل ورد اليوم على الصفحة»).
  Set<String> _wirdOn(int page) {
    final pl = mine.planOf('read'), i = pl == null ? -1 : planCur(pl);
    if (i < 0 || pl!['hl'] == false) return const {};
    final seg = planSegsOf(pl)[i], m = _mushaf, at = widget.meta.pages.indexWhere((p) => p.page == page);
    if (at < 0) return const {};
    final first = m.pageFirst[at], last = at + 1 < m.pageFirst.length ? m.pageFirst[at + 1] - 1 : m.total - 1;
    return {for (var g = math.max(first, seg[0]); g <= math.min(last, seg[1]); g++) m.keyOf(g)};
  }

  /// The plans changed: the page's shade, the question at the wird's end and the reminders follow (planTouch).
  void _plansMoved() {
    if (!mounted) return;
    setState(() {});
    _remind();
  }

  void _remind() => unawaited(_reminders.set(remindersOf(_mushaf, mine.plans, _nowMs)));

  /// «هل أنهيت وردك؟»: after a few seconds on the page where the wird of the reading plan ends (so a page turned past it
  /// does not ask), once for each wird (the web app's wirdPaint and wirdAsk).
  final _wirdAsked = <String>{};
  Timer? _wirdTimer;
  String? _wirdWaits; // the wird the timer waits to ask about
  ({Map<String, dynamic> pl, int i, String key})? _wirdQ; // the question shown

  void _wirdWatch() {
    final pl = mine.planOf('read'), i = pl == null ? -1 : planCur(pl);
    ({Map<String, dynamic> pl, int i, String key})? q;
    if (i >= 0) {
      final key = '${pl!['id']}:$i:${pl['start']}', end = _mushaf.gPage(planSegsOf(pl)[i][1]);
      if (_shown.contains(end) && !_wirdAsked.contains(key) && dayOf(_nowMs) >= (pl['start'] as num).toInt()) q = (pl: pl, i: i, key: key);
    }
    if (q?.key == (_wirdQ?.key ?? _wirdWaits)) return;
    _wirdTimer?.cancel();
    _wirdWaits = q?.key;
    if (_wirdQ != null) setState(() => _wirdQ = null);
    if (q == null) return;
    void wait() => _wirdTimer = Timer(const Duration(seconds: 8), () {
      if (!mounted || _wirdWaits != q!.key) return;
      if (_windowOpen) return wait();
      setState(() => _wirdQ = q);
    });
    wait();
  }

  bool get _windowOpen =>
      _place != null ||
      _report != null ||
      _index ||
      _settings ||
      _listen ||
      _listenNow ||
      _over != null ||
      _hifz ||
      _review ||
      _reciteGuide ||
      _syncIntro ||
      _sharing ||
      _space ||
      _find ||
      _about ||
      _appShare ||
      _welcome != null ||
      _news != null ||
      _updateShown;

  void _wirdSaid(bool done) {
    final q = _wirdQ;
    if (q == null) return;
    _wirdAsked.add(q.key);
    _wirdWaits = null;
    setState(() => _wirdQ = null);
    if (!done) return;
    final said = mine.planMark(q.pl, q.i, true, now: _nowMs);
    if (said != null) toast(said);
    _plansMoved();
  }

  /// A reminder was opened: to the page of its wird.
  void _reminderOpened() {
    final page = _reminders.opened.value;
    if (page != null) unawaited(jumpTo(page));
  }

  /// Goes to a plan's wird [i] the way its khatma reads it: listened to, memorised (surah after surah), recited from
  /// memory with the words hidden or read aloud with them shown, or read (the web app's planGo).
  Future<void> planGo(Map<String, dynamic> pl, int i, [int? from]) async {
    final segs = planSegsOf(pl), kind = '${pl['kind']}', m = _mushaf;
    if (i < 0 || i >= segs.length) return;
    final a = segs[i][0], b = segs[i][1];
    if (kind == 'listen' || kind == 'mem') {
      final (su, x) = m.gKey(from ?? a);
      final (sb, y) = m.gKey(b);
      close();
      // (the reciter is the memorising window's; a reader who never opened it has none yet: the first of Fanar's list)
      try {
        final list = await recitations.reciters();
        if (list.isNotEmpty && !list.any((r) => r.id == recital.hz.reciter)) recital.keep(recital.hz.copyWith(reciter: list[0].id));
      } catch (_) {}
      if (!mounted) return;
      var c = recital.hz.copyWith(surah: su, from: x, to: su == sb ? y : widget.meta.surahs[su]!.ayahs);
      if (kind == 'listen') c = c.copyWith(mode: 'listen', hide: false, listen: true, times: 1, run: 1);
      recital.start(c.forWird((id: '${pl['id']}', i: i, end: b)));
      return;
    }
    // (the first ayah of the wird not read yet: a wird begun in an earlier sitting goes on from there)
    var g = a;
    final got = <int>{
      if (pl['gi'] == i && pl['got'] is List)
        for (final r in pl['got'] as List)
          if (r is List && r.length == 2)
            for (var q = (r[0] as num).toInt(); q <= (r[1] as num).toInt(); q++) q,
    };
    while (got.contains(g) && g < b) {
      g++;
    }
    close();
    await jumpTo(m.gPage(g), m.keyOf(g));
    if (kind == 'read' || !mounted) return;
    tasmee.setHide(kind != 'voice'); // as «أكمل التسميع» (hidden), or the recorded khatma (shown)
    if (!tasmee.on) unawaited(tasmee.start());
  }

  Widget _wirdBox(MobinColors c) {
    final q = _wirdQ!, n = planSegsOf(q.pl).length;
    return Semantics(
      key: const ValueKey('wird-ask'),
      scopesRoute: true,
      namesRoute: true,
      label: 'نهاية الورد',
      explicitChildNodes: true,
      child: Container(
        width: 440,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: c.panel,
          border: Border.all(color: c.accent),
          borderRadius: BorderRadius.circular(14),
          boxShadow: const [BoxShadow(color: Color.fromRGBO(0, 0, 0, .25), offset: Offset(0, 6), blurRadius: 19.92)],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ExactText(
              'وصلت إلى نهاية وردك (الورد ${ar(q.i + 1)} من ${ar(n)}). هل أنهيت وردك؟',
              style: TextStyle(fontFamily: windowFace, fontSize: 15, color: c.ink),
              lineHeight: 22,
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: PlainButton('نعم', key: const ValueKey('wird-yes'), colors: c, main: true, onTap: () => _wirdSaid(true)),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: PlainButton('لا', key: const ValueKey('wird-no'), colors: c, onTap: () => _wirdSaid(false)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// «أكمل من حيث توقفت» (the web app's resumeBtn): a plan's wird the way its khatma reads it; listening from the ayah
  /// on to the surah's end; else to the ayah, and the recitation begins there, hidden for «أكمل التسميع».
  Future<void> resume(String kind, int g) async {
    if (resumeMark(mine, kind) case final m?) {
      final row = (await widget.ayat.load()).rows[g];
      if (!mounted) return;
      close();
      if (row.key != m['key']) return jumpTo(row.page, row.key); // (the place the mark was at before)
      return jumpTo((m['page'] as num).toInt(), m['key'] as String);
    }
    if (kind == 'rev' || kind == 'mem' || (kind == 'voice' && mine.planOf('voice') != null)) {
      final pl = mine.planOf(kind);
      if (pl != null && planCur(pl) >= 0) return planGo(pl, planCur(pl));
      return;
    }
    final row = (await widget.ayat.load()).rows[g];
    if (!mounted) return;
    close();
    if (kind == 'listen') {
      recital.start(recital.hz.copyWith(surah: row.surah, from: row.ayah, to: widget.meta.surahs[row.surah]!.ayahs, mode: 'listen', hide: false, listen: true, times: 1, run: 1));
      return;
    }
    await jumpTo(row.page, row.key);
    if (kind == 'read' || !mounted) return;
    tasmee.setHide(kind == 'hifz');
    if (!tasmee.on) unawaited(tasmee.start());
  }

  /// A part of a listening or memorising wird came to its end: on to its next surah, or the wird is done.
  void _wirdEnded(Hz c) {
    final w = c.wird!, listen = c.listen;
    final pl = mine.plans.where((p) => '${p['id']}' == w.id).firstOrNull, next = _mushaf.gOf('${c.surah}:${c.to}') + 1;
    if (pl != null && next <= w.end) {
      unawaited(planGo(pl, w.i, next));
      return;
    }
    if (pl != null && !planDone(pl).containsKey('${w.i}')) {
      toast(listen ? 'تمّ ورد السماع ✓' : 'تمّ ورد الحفظ ✓ بارك الله في حفظك.');
      final said = mine.planMark(pl, w.i, true, now: _nowMs);
      if (said != null) toast(said);
      _plansMoved();
    } else if (!listen) {
      toast('تمّت الجلسة. بارك الله في حفظك.');
    }
  }

  // the index window, and the list it was last left on
  bool _index = false;
  IndexTab _indexTab = IndexTab.surah;

  void setIndex(bool on) {
    if (on == _index && !(on && _find)) return;
    if (!on) FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _index = on;
      if (on) {
        _find = false; // the index takes the panel's place
        _gone = const {};
      }
    });
  }

  /// In full screen a tap brings the floating search alone; the bar comes back only by leaving full screen, with a swipe
  /// down (Ahmad, 30 Dec 2026). Only for one who hears the screen, to whom that swipe means something else, does the bar
  /// still come over the page with its way out.
  bool get _barOverFull => _full && _dock && MediaQuery.accessibleNavigationOf(context);

  void setDock(bool on, {bool keep = false}) {
    _dockTimer?.cancel();
    if (!mounted) return;
    if (on != _dock) setState(() => _dock = on);
    if (on && !keep) _dockTimer = Timer(const Duration(seconds: 9), () => setDock(false));
  }

  /// The room the bar takes above the page at this moment: all of its height with the bar, none in full screen, and on
  /// the way from the one to the other while the page is being drawn to its new size.
  double get _barTook {
    final to = _full ? 0.0 : _barHeight;
    return _roomFrom + (to - _roomFrom) * _refitEase.value;
  }

  double get _barRoom => (_barFoot ? 0 : _barTook) + _rise;
  double get _barUnder => _barFoot ? _barTook : 0;

  /// «مكان الشريط» (Ahmad, 30 Dec 2026: «بحيث يكون الشريط العلوي موجوداً بالأسفل»): the bar at the foot of a phone held
  /// upright, joined to the screen's edge, and the swipes of full screen turned about with it.
  bool get _barFoot {
    final s = MediaQuery.sizeOf(context);
    return s.height > s.width && !TopBar.findInBar(s) && widget.store.get('bar-at', 'top') == 'foot';
  }

  // ---------- «شريط الحالة في ملء الشاشة» ----------
  // (Ahmad, 30 Dec 2026: «هل يمكن في وضعية ملء الشاشة أن تكون الساعة في الفراغ بين اسم السورة ورقم الحزب»)

  /// The phone's own clock and battery are put away in full screen, and the hour stands in the page's head. Only where
  /// the page is fitted to the screen: a page that scrolls would take the hour away with it.
  bool get _statusAway {
    final s = MediaQuery.sizeOf(context);
    return _full && view == 'print' && (s.width < 700 ? s.height > s.width * 1.5 : s.shortestSide >= 600 && s.height > s.width) && widget.store.get('statbar', 'show') == 'hide';
  }

  /// The camera's hole, where the screen has one near the middle of its top; and whether the page may take the status
  /// bar's place. A wide notch, or a hole in the corner, would lie over the head's words: the page stays under it.
  ({bool up, Rect? hole}) get _topOf {
    final s = MediaQuery.sizeOf(context),
        holes = [
          for (final f in MediaQuery.displayFeaturesOf(context))
            if (f.type == DisplayFeatureType.cutout && f.bounds.top < 60 && f.bounds.width < s.width) f.bounds,
        ];
    // (an iPhone tells of no hole: the room it keeps above says there is a notch)
    if (holes.isEmpty) return (up: defaultTargetPlatform != TargetPlatform.iOS || MediaQuery.viewPaddingOf(context).top < 40, hole: null);
    final h = holes.first;
    return holes.length == 1 && h.width <= 64 && (h.center.dx / s.width - .5).abs() < .12 ? (up: true, hole: h) : (up: false, hole: null);
  }

  bool get _raised => _statusAway && _topOf.up;

  /// The room the phone keeps for itself, less its top once the page has taken the status bar's place.
  EdgeInsets get _safe {
    final p = MediaQuery.viewPaddingOf(context);
    return _raised ? p.copyWith(top: 0) : p;
  }

  // the page goes from the one place to the other with the bar, and does not jump
  double _riseFrom = 0;
  double get _rise => _riseFrom * (1 - _refitEase.value);

  bool _statusPut = false;
  void _statusBar() {
    final away = _statusAway;
    if (away == _statusPut) return;
    _statusPut = away;
    _tellStatusBar();
  }

  void _tellStatusBar() {
    if (_statusPut) {
      unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: const [SystemUiOverlay.bottom]));
      // (drawn down by the reader it is seen for a moment, and goes again)
      unawaited(
        SystemChrome.setSystemUIChangeCallback((shown) async {
          if (!shown) return;
          await Future<void>.delayed(const Duration(seconds: 3));
          if (mounted && _statusPut) await SystemChrome.restoreSystemUIOverlays();
        }),
      );
    } else {
      unawaited(SystemChrome.setSystemUIChangeCallback(null));
      unawaited(
        defaultTargetPlatform == TargetPlatform.android
            ? SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge)
            : SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: SystemUiOverlay.values),
      );
    }
  }

  /// A tool of the bar pressed where it stands outside it («افتح» in the settings, or floating over the page).
  void _openTool(String id) => switch (id) {
    BarOrder.full => setFull(true),
    BarOrder.index => setIndex(true),
    'me-open' => openSpace(SpaceTab.home),
    'hifz-open' => openHifz(first: true),
    'ts-go' => unawaited(Future.sync(tasmee.toggle)),
    BarOrder.listen => openListenNow(),
    BarOrder.search => setFind(true),
    BarOrder.marks => openSpace(SpaceTab.marks),
    'theme-go' => widget.onTheme(),
    _ => setSettings(true),
  };

  double get _barHeight => TopBar.heightFor(MediaQuery.sizeOf(context));

  /// How far the bar stands above its place at this moment (0: in its place; its whole height: out of sight). It goes
  /// with the page's head: the two move as one piece, the bar never lying over the page's writing on the way.
  double get _barLift {
    final to = _full ? _barHeight : 0.0;
    return _liftFrom + (to - _liftFrom) * _refitEase.value;
  }

  void setFull(bool on) {
    if (on == _full) return;
    // the page takes its new place at once, and is drawn from where it stood to it
    final still = MediaQuery.disableAnimationsOf(context) || _zoomed;
    final wasTop = _safe.top, rise = _rise;
    _roomFrom = _barTook;
    _liftFrom = _barOverFull ? 0 : _barLift; // called by its button, the bar is over the page already: it stays where it is
    setState(() {
      _full = on;
      if (on) {
        _dock = false; // entering full screen puts the bar and the floating tools away; a tap brings the search alone
        _dockTimer?.cancel();
      }
    });
    _riseFrom = rise + wasTop - _safe.top;
    if (still) {
      _refit.value = 1;
    } else {
      _refit.forward(from: 0);
    }
  }

  /// The phone's own room under a bar at the foot is the bar's too, down to the edge of the screen.
  Widget? _barStrip(MobinColors c) => !_barFoot || _safe.bottom <= 0
      ? null
      : AnimatedBuilder(
          animation: _refitEase,
          builder: (context, _) => Opacity(
            opacity: (1 - _barLift / _barHeight).clamp(0.0, 1.0),
            child: ColoredBox(color: c.panel, child: const SizedBox.expand()),
          ),
        );

  /// What floats over the page, [over] above the foot, or above the bar standing there.
  Widget _overBar({required double over, required Key key, required Widget child}) => AnimatedBuilder(
    animation: _refitEase,
    builder: (context, child) => Padding(
      padding: EdgeInsets.only(bottom: over + _barUnder),
      child: child,
    ),
    child: KeyedSubtree(key: key, child: child),
  );

  void _pointerDown(PointerDownEvent e) {
    _pointers++;
    if (_pointers == 1 && !_busy) {
      _down = _Down(e.position, e.timeStamp);
      if (_stageScroll.hasClients && _stageScroll.position.maxScrollExtent > 4) {
        final p = _stageScroll.position;
        _down!
          ..atTop = p.pixels <= p.minScrollExtent + 1
          ..atFoot = p.pixels >= p.maxScrollExtent - 1;
      }
      if (!_onButton) _pressStart(e.position);
      // (the pages beside are drawn while the finger is still: a turn then moves only what is drawn already)
      if (!_zoomed && _besideWanted()) setState(() {});
    } else {
      _pressEnd();
      _giveUp(); // a second finger: the two enlarge the page, they do not turn it
    }
  }

  void _pointerMove(PointerMoveEvent e) {
    if (_press != null && (e.position - _press!.at).distance > 6) _pressEnd();
    final d = _down;
    if (d == null || _busy || _zoomed || _pointers != 1) return;
    final dx = e.position.dx - d.at.dx, dy = e.position.dy - d.at.dy;
    if (!d.drag) {
      if (dx.abs() < 10 || dx.abs() < dy.abs() * 1.2) return;
      d.drag = true;
    }
    final dir = dx > 0 ? 1 : -1;
    if (!d.asked) {
      d.asked = true;
      final stage = _stageKey.currentContext?.findRenderObject();
      d.turn = _canGo(dir) && _turnNow == null && stage is RenderBox ? _turnOpen(dir, stage.globalToLocal(d.at)) : null;
      // (the margin's squares stand in the book's edges, on the table between two leaves, or in the strip beside a page that
      // turns plainly)
      final t = d.turn;
      _gap.value = t == null || (t.kind != TurnKind.fold && t.sides.first.kind == TurnKind.gap && (t.sides.first.framed || spine || view != 'print'));
    }
    final t = d.turn;
    if (t == null) {
      _slideTo(_canGo(dir) ? dx : dx * 0.25, 0); // no page on that side: the page barely gives
    } else if (t.kind == TurnKind.fold) {
      if (!t.ending) t.follow(dx, dy);
    } else if (!t.ending) {
      _slideTo(t.side(dir) != null ? dx : dx * 0.25, 0);
    }
  }

  Future<void> _pointerUp(PointerUpEvent e) async {
    _pointers = math.max(0, _pointers - 1);
    _pressEnd();
    _gap.value = false;
    final d = _down, onButton = _onButton;
    _down = null;
    _onButton = false;
    if (d == null || _busy) return;
    final dx = e.position.dx - d.at.dx, dy = e.position.dy - d.at.dy, ms = (e.timeStamp - d.time).inMilliseconds;
    if (!d.drag) {
      if (_zoomed) return;
      // a finger's quick tap, on nothing that answers a tap of its own
      if (!onButton && dx.abs() < 10 && dy.abs() < 10 && ms < 400) {
        final hit = _hitAt(e.position);
        if (_gone.isNotEmpty && hit == null) setState(() => _gone = const {}); // a tap off the writing lets the shaded ayah go
        if (hit != null && hit.$1 is Hit && !(hit.$1 as Hit).isMark && _wtapOn) return _wordPop(hit.$1 as Hit, hit.$2, hit.$3);
        setDock(!_dock);
        if (hit != null) _dblTap(hit.$1, hit.$2, e.timeStamp);
      }
      // a quick swipe up or down, not from the screen's edges (the system's own gestures)
      final h = MediaQuery.sizeOf(context).height;
      // (where the page scrolls up and down, a phone held sideways, its swipe is for scrolling: only one made at its
      // foot goes into full screen, and one made at its top comes out of it; Ahmad, 19 Dec: «لا يمكن الخروج من وضع ملء
      // الشاشة في الوضع الأفقي»)
      if (ms <= 700 && dy.abs() >= 70 && dy.abs() >= dx.abs() * 1.5 && d.at.dy >= 40 && d.at.dy <= h - 40) {
        final up = dy < 0, open = up ? d.atFoot : d.atTop;
        if (open && up != _barFoot && !_full) setFull(true); // the way the bar goes: up from the top, down from the foot
        if (open && up == _barFoot && _full) setFull(false);
      }
      return;
    }
    final dir = dx > 0 ? 1 : -1, quick = ms < 300 && dx.abs() > 40; // a flick turns the page
    final t = d.turn, far = dx.abs() > math.min(110, _stageWidth * 0.25) || quick;
    if (t != null) {
      if (far && dir > 0 && (t.kind != TurnKind.fold || dir == t.dir)) stats?.read();
      _busy = true;
      try {
        if (t.kind == TurnKind.fold) {
          await _foldEnd(t, far && dir == t.dir);
        } else {
          await _slideEnd(t, far ? dir : 0);
        }
      } finally {
        _busy = false;
      }
      return;
    }
    if ((dx.abs() > math.min(110, _stageWidth * 0.25) || quick) && _canGo(dir)) {
      if (dir > 0) stats?.read();
      _busy = true;
      try {
        await _turn(dir);
      } finally {
        _busy = false;
      }
    } else {
      await _slideTo(0, 160);
    }
  }

  void _pointerCancel(PointerCancelEvent e) {
    _pointers = math.max(0, _pointers - 1);
    _pressEnd();
    _giveUp();
  }

  void _giveUp() {
    _gap.value = false;
    final d = _down;
    _down = null;
    if (d == null || !d.drag || _busy) return;
    final t = d.turn;
    if (t == null) {
      _slideTo(0, 120);
      return;
    }
    _busy = true;
    (t.kind == TurnKind.fold ? _foldEnd(t, false) : _slideEnd(t, 0)).whenComplete(() => _busy = false);
  }

  void _zoomEnd() {
    // let go at (or near) its own size, the page stands exactly as it was
    if (_zoom.value.getMaxScaleOnAxis() < 1.02) _zoom.value = Matrix4.identity();
    final z = _zoom.value.getMaxScaleOnAxis() > 1.001;
    PageBorder.near.value = z;
    if (z != _zoomed) setState(() => _zoomed = z);
  }

  @override
  Widget build(BuildContext context) {
    // ([pc]: the page's own colours, in the theme of ornaments it wears)
    final c = widget.colors, pc = dressed(c), meta = widget.meta;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _wirdWatch(); // (the page shown, or the plans, may have changed)
      if (mounted) _statusBar();
    });
    final screen = MediaQuery.sizeOf(context), order = BarOrder.read(widget.store, phone: !TopBar.findInBar(screen)), barFoot = _barFoot;
    final bar = TopBar(
      colors: c,
      onTheme: widget.onTheme,
      onFull: () => setFull(true),
      onFind: () => setFind(true),
      onIndex: () => setIndex(true),
      onSettings: () => setSettings(true),
      onHifz: () => openHifz(first: true),
      onRecite: tasmee.toggle,
      onListen: openListenNow,
      onMySpace: () => openSpace(SpaceTab.home), // always the overview: the marks have their own button (Ahmad, 24 Dec 2026)
      onMarks: () => openSpace(SpaceTab.marks),
      onAbout: openAbout,
      reciting: _reciting,
      frame: _frame,
      order: order,
      foot: barFoot,
    );
    final barInFull = TopBar(
      colors: c,
      onTheme: widget.onTheme,
      full: true,
      onFull: () => setFull(false),
      onFind: () => setFind(true),
      onIndex: () => setIndex(true),
      onSettings: () => setSettings(true),
      onHifz: () => openHifz(first: true),
      onRecite: tasmee.toggle,
      onListen: openListenNow,
      onMySpace: () => openSpace(SpaceTab.home), // always the overview: the marks have their own button (Ahmad, 24 Dec 2026)
      onMarks: () => openSpace(SpaceTab.marks),
      onAbout: openAbout,
      reciting: _reciting,
      frame: _frame,
      order: order,
      foot: barFoot,
    );
    final safe = _safe, raised = _raised, clock = _statusAway ? HeadClock(now: () => _nowMs, hole: _topOf.up ? _topOf.hole : null) : null, safeBottom = safe.bottom;
    // (past 700 points the search stands in the bar; one of the bar's tools floats above it only where the bar cannot hold it)
    // (in full screen there is no bar, so the search floats there wherever the reader keeps it, on a tablet too)
    final wide = TopBar.findInBar(screen) && !_full, placed = order.placed(tight: !TopBar.marksInBar(screen)).$2;
    final floating = [...placed, if (_full && !placed.contains(BarOrder.search)) BarOrder.search];
    return PopScope(
      canPop:
          !_tourOn &&
          !_index &&
          !_listenNow &&
          !_settings &&
          _place == null &&
          !_find &&
          _over == null &&
          !_hifz &&
          !_review &&
          !_reciteGuide &&
          !_syncIntro &&
          !_sharing &&
          _report == null &&
          _welcome == null &&
          _news == null &&
          !_updateShown &&
          !_about &&
          !_appShare &&
          !_space, // the device's back closes an open window first
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (tours.on) {
          tours.end(); // (the round first: what it rings may be in the window under it)
          return;
        }
        if (_over != null) return _closeOver();
        if (_welcome != null) return endWelcome(false);
        if (_news != null) return closeNews();
        if (_updateShown) return closeUpdate();
        if (_appShare) return closeAppShare();
        if (_about) return closeAbout();
        if (_sharing) return closeShare();
        if (_report != null) return closeReport();
        if (_review) return setReview(false);
        if (_reciteGuide) return setReciteGuide(false);
        if (_syncIntro) return setState(() => _syncIntro = false);
        if (_guide) return setGuide(false);
        if (_naming) return _named(null);
        if (_listen) return closeListen();
        if (_find) return setFind(false);
        close();
      },
      child: Scaffold(
        resizeToAvoidBottomInset: false, // the keyboard comes over the page; the page is not fitted again for it
        backgroundColor: pc.paper,
        body: SafeArea(
          top: !raised,
          maintainBottomViewPadding: true, // the keyboard comes over the foot of the screen: the page stays as it stands
          child: ClipRect(
            child: LayoutBuilder(
              builder: (context, stage) {
                final boxed = _isBoxed = !_fits(stage);
                if (!boxed) {
                  _cols = 1;
                  _frame = null;
                }
                return Listener(
                  behavior: HitTestBehavior.translucent,
                  onPointerDown: _touched,
                  child: Stack(
                    key: _stageKey,
                    children: [
                      // «شكل الكتاب», one upright page: the table the leaf lies on
                      if (spine && !boxed)
                        Positioned.fill(
                          key: const ValueKey('table'),
                          child: ColoredBox(color: c.table),
                        ),
                      // The page has the whole screen under it, less the room the bar takes; and that room opens and closes
                      // smoothly, the page being set out anew at every step (its lines draw apart or together: nothing is
                      // stretched). Its foot is the fixed point: the page's number and the gold line above it are placed
                      // from the bottom of the screen, by nothing that changes on the way, so they stand where they stood
                      // to the last dot at every step (Ahmad, 18 Dec: «الشاشة تهتز من الأسفل»).
                      Positioned.fill(
                        child: Listener(
                          behavior: HitTestBehavior.opaque,
                          onPointerDown: _pointerDown,
                          onPointerMove: _pointerMove,
                          onPointerUp: _pointerUp,
                          onPointerCancel: _pointerCancel,
                          child: InteractiveViewer(
                            transformationController: _zoom,
                            minScale: 1,
                            maxScale: 5,
                            panEnabled: _zoomed,
                            onInteractionUpdate: (_) {
                              if (!_zoomed && _zoom.value.getMaxScaleOnAxis() > 1.001) setState(() => _zoomed = true);
                            },
                            onInteractionEnd: (_) => _zoomEnd(),
                            // (the same widgets always, whatever the numbers: were one added or taken away as the page
                            // starts to move, the page under it would be made anew, and show itself loading)
                            child: AnimatedBuilder(
                              animation: Listenable.merge([_refitEase, _footEase, recital.following, tasmee]),
                              builder: (context, _) {
                                // The page reaches the edges of the screen: 4 points on each side, and 2 spare shared
                                // above its head and under its foot. The drawing's height is rounded once, for the whole
                                // screen, and the bar's room taken from it: rounded anew at every step, it would shift
                                // the foot half a point back and forth.
                                //
                                // Once the foot's bar has come to rest, the numbers are the web's own (`measure`): what
                                // is left over the bar is taken as a whole number of points, the page has that less 2,
                                // and stands in the middle of what is left. Only a bar whose height is not whole (the
                                // player of a session of taking turns) makes a difference, of a tenth of a point: the
                                // browser then draws the page's boxes and its drawing on the nearest dot of the screen,
                                // and the head's words on the nearest whole point ([PageShell.headShift]).
                                _stageWidth = stage.maxWidth;
                                if (boxed) return _turnStack(stage.biggest, pc, _boxedStage(stage, pc), _boxedBeside);
                                final size = stage.biggest;
                                final barRoom = _barRoom, foot = _foot, rest = stage.maxHeight - foot;
                                // «شكل الكتاب»: the page is a leaf in a frame, the table showing 9 above and below it, less
                                // what the phone already keeps there for itself (its gestures at the foot; its clock at the
                                // top, where the bar stands between the two until full screen takes the bar away)
                                final leafOn = spine, barHeight = _barHeight;
                                // (the bar at the foot stands between the leaf and the phone's own room there, as it does at the top)
                                double frame(double kept, bool barThere) {
                                  final bare = math.max(0.0, 9 - kept);
                                  return !leafOn ? 0 : bare + (9 - bare) * (barThere && barHeight > 0 ? (_barTook / barHeight).clamp(0.0, 1.0) : 0);
                                }

                                final frameTop = frame(safe.top, !barFoot), frameBottom = frame(safe.bottom, barFoot);
                                // (the page's sides of 4 and the drawing's of 3: the head grows with the drawn name, as [PageShell] sets it)
                                final headH = widget.source.drawsNames ? fitHead(stage.maxWidth - (leafOn ? PageShell.leafOuter : 2 * 4) - 6) : headHeight;
                                final atRest = !_footFit.isAnimating && !_refit.isAnimating && (foot - foot.roundToDouble()).abs() > .01; // (a bar of a broken height, come to rest)
                                final whole = atRest ? rest.roundToDouble() - headH - footHeight - 2 + foot : (stage.maxHeight - headH - footHeight - 2).roundToDouble();
                                final spare = (stage.maxHeight - headH - footHeight - whole) / 2, room = whole - barRoom - foot - frameTop - frameBottom;
                                final dots = MediaQuery.devicePixelRatioOf(context);
                                final top = atRest ? ((barRoom + spare + frameTop) * dots).roundToDouble() / dots : barRoom + spare + frameTop;
                                final bottom = atRest ? stage.maxHeight - top - headH - footHeight - room : spare + foot + frameBottom;
                                _shellTop = top;
                                _shellBottom = bottom;
                                final framed = _framed;
                                Widget shell(int n, bool shown) => PageShell(
                                  key: ValueKey(n),
                                  number: n,
                                  meta: meta,
                                  source: widget.source,
                                  colors: leafOn ? pc.book : pc,
                                  side: 4,
                                  top: top,
                                  bottom: bottom,
                                  room: room,
                                  leaf: leafOn,
                                  headShift: atRest ? (barRoom + spare + frameTop + 1.5).roundToDouble() - 2 - top : 0,
                                  lit: _lit(n),
                                  face: shown ? _face : null,
                                  marked: _marked(n),
                                  onMark: () => pageMark(n),
                                  onSurah: () => open(_placeOf(n, meta.page(n).surahs.first), Level.surah),
                                  onNumber: () => open(_placeOf(n), Level.page),
                                  onButtonDown: () => _onButton = true,
                                  nextWord: _nextWord,
                                  clock: clock,
                                  framed: framed,
                                  moving: _refit.isAnimating || _footFit.isAnimating,
                                );
                                return _turnStack(size, pc, shell(_page, true), (n) => shell(n, false));
                              },
                            ),
                          ),
                        ),
                      ),
                      // the margin's squares, in the strip a finger opens beside the page: drawn over the screen, outside
                      // the moving (and fading) page, and moved with it
                      Positioned.fill(
                        child: IgnorePointer(
                          child: AnimatedBuilder(animation: Listenable.merge([_dx, _gap]), builder: (context, _) => _gapTabs(context, stage, pc)),
                        ),
                      ),
                      // («شكل الكتاب» on one upright page: the shade toward the spine lies on the leaf itself, in [PageShell])
                      // The player's bar at the foot while a recitation goes, on the app's ground colour: it rises into
                      // its place as the page draws up to give it room. In «شكل الكتاب» that ground is the table (the
                      // book's paper round a phone's one page held sideways), as everything round the leaf is (Ahmad,
                      // 26 Dec 2026: «انظر كذلك للون المحيط للمشغل في وضعية شكل الكتاب»).
                      if (_playing)
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: AnimatedBuilder(
                            animation: Listenable.merge([_footEase, _refitEase]),
                            builder: (context, child) {
                              final t = _footEase.value;
                              return Padding(
                                padding: EdgeInsets.only(bottom: _barUnder),
                                child: Stack(
                                  alignment: Alignment.bottomCenter,
                                  children: [
                                    Positioned(
                                      left: 0,
                                      right: 0,
                                      bottom: 0,
                                      height: _footBars,
                                      child: ColoredBox(key: const ValueKey('foot-ground'), color: _round(pc) ?? c.bg),
                                    ),
                                    Opacity(
                                      opacity: t,
                                      child: Transform.translate(offset: Offset(0, 14 * (1 - t)), child: child),
                                    ),
                                  ],
                                ),
                              );
                            },
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(8, 4, 8, 6),
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 560),
                                child: HeightOf(
                                  onHeight: (h) {
                                    if (mounted && h > 0 && h != _playerHeight) setState(() => _playerHeight = h);
                                  },
                                  // (the passing word of taking turns stands 8 over the bar, in its middle)
                                  child: Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      KeyedSubtree(
                                        key: _playerKey,
                                        child: PlayerBar(key: const ValueKey('player'), recital: recital, colors: c, onReciter: changeReciter, still: !widget.ticking),
                                      ),
                                      Positioned(
                                        left: 0,
                                        right: 0,
                                        top: -41,
                                        height: 33,
                                        child: Center(
                                          child: PlayerTip(recital: recital, colors: c),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      // The recitation's bar stands in the same place while «تسميع» is on.
                      if (_reciting)
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: AnimatedBuilder(
                            animation: Listenable.merge([_footEase, _refitEase]),
                            builder: (context, child) {
                              final t = _footEase.value;
                              return Padding(
                                padding: EdgeInsets.only(bottom: _barUnder),
                                child: Stack(
                                  alignment: Alignment.bottomCenter,
                                  children: [
                                    Positioned(
                                      left: 0,
                                      right: 0,
                                      bottom: 0,
                                      height: _footBars,
                                      child: ColoredBox(key: const ValueKey('foot-ground'), color: _round(pc) ?? c.bg),
                                    ),
                                    Opacity(
                                      opacity: t,
                                      child: Transform.translate(offset: Offset(0, 14 * (1 - t)), child: child),
                                    ),
                                  ],
                                ),
                              );
                            },
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(8, 4, 8, 6),
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 560),
                                child: HeightOf(
                                  onHeight: (h) {
                                    if (mounted && h > 0 && h != _reciteHeight) setState(() => _reciteHeight = h);
                                  },
                                  child: ReciteBar(
                                    key: const ValueKey('recite-bar'),
                                    tasmee: tasmee,
                                    colors: c,
                                    still: !widget.ticking,
                                    onReview: () => setReview(true),
                                    onHelp: () => setReciteGuide(true),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      // The bar goes up out of the screen and comes down into it with the page's head, as one piece.
                      // (at the foot, it goes down out of the screen and comes up into it)
                      Positioned(
                        top: barFoot ? null : 0,
                        bottom: barFoot ? 0 : null,
                        left: 0,
                        right: 0,
                        child: AnimatedBuilder(
                          animation: _refitEase,
                          builder: (context, _) {
                            final lift = _barLift - (barFoot ? 0 : _rise);
                            if (lift >= _barHeight) return const SizedBox.shrink();
                            return IgnorePointer(
                              ignoring: _full,
                              child: Transform.translate(
                                offset: Offset(0, barFoot ? lift : -lift),
                                child: KeyedSubtree(key: _barKey, child: bar),
                              ),
                            );
                          },
                        ),
                      ),
                      // In full screen the bar comes over the page only for a screen reader's user (see [_barOverFull]).
                      if (_barOverFull)
                        Positioned(
                          top: barFoot ? null : 0,
                          bottom: barFoot ? 0 : null,
                          left: 0,
                          right: 0,
                          child: TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0, end: 1),
                            duration: const Duration(milliseconds: 200),
                            curve: Curves.easeOut,
                            builder: (context, t, child) => Opacity(
                              opacity: t,
                              child: Transform.translate(offset: Offset(0, (barFoot ? 12 : -12) * (1 - t)), child: child),
                            ),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                boxShadow: [BoxShadow(color: const Color.fromRGBO(0, 0, 0, .18), offset: Offset(0, barFoot ? -6 : 6), blurRadius: 14.72)],
                              ),
                              child: KeyedSubtree(key: _barFullKey, child: barInFull),
                            ),
                          ),
                        ),
                      // above the lower gold line and the page number
                      Positioned(
                        key: const ValueKey('search'),
                        right: 10,
                        bottom: 0,
                        child: IgnorePointer(
                          // (while reciting, the floating search steps aside: the page is the reader's)
                          ignoring: !_dock || _reciting || wide,
                          child: AnimatedOpacity(
                            opacity: _dock && !_reciting && !wide ? 1 : 0,
                            duration: const Duration(milliseconds: 160),
                            child: _overBar(
                              // (above the player while it is there; 12 from the foot where the page is not fitted to the screen)
                              over: _playing ? math.max(64, _playerHeight + 9) : (boxed ? 12 : 46),
                              key: _searchKey,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  for (final id in floating)
                                    if (id == BarOrder.search)
                                      _SearchButton(key: const ValueKey('find-open'), colors: c, onTap: () => setFind(true))
                                    else
                                      Padding(
                                        padding: const EdgeInsets.only(bottom: 8),
                                        child: _FloatingTool(key: ValueKey(id), id: id, colors: c, onTap: () => _openTool(id)),
                                      ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      // The index: a veil over everything, and the window in the middle of it (the web app's .modal and #veil).
                      if (_index) ...[
                        Positioned.fill(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => setIndex(false),
                            child: const ColoredBox(color: Color.fromRGBO(0, 0, 0, .38)),
                          ),
                        ),
                        Positioned.fill(
                          child: LayoutBuilder(
                            builder: (context, box) => Center(
                              child: SizedBox(
                                width: math.min(520, box.maxWidth - 24),
                                height: math.min(box.maxHeight * .84, 780),
                                child: IndexSheet(
                                  meta: meta,
                                  ayat: widget.ayat,
                                  colors: c,
                                  page: _page,
                                  tab: _indexTab,
                                  onTab: (t) => setState(() => _indexTab = t),
                                  onJump: jumpTo,
                                  onClose: () => setIndex(false),
                                  onListen: listenIndex,
                                  store: widget.store,
                                  onChoices: (title, of, v, pick) => _openChoices(title, of, v, pick),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                      // «استماع» from the top bar: the same veil, and a window of its own.
                      if (_listenNow) ...[
                        Positioned.fill(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: close,
                            child: const ColoredBox(color: Color.fromRGBO(0, 0, 0, .38)),
                          ),
                        ),
                        Positioned.fill(
                          child: LayoutBuilder(
                            builder: (context, box) => _overKeyboard(
                              context,
                              safeBottom,
                              (room) => ConstrainedBox(
                                constraints: BoxConstraints(maxHeight: math.min(math.min(box.maxHeight * .84, 780), room)),
                                child: SizedBox(
                                  width: math.min(460, box.maxWidth - 24),
                                  child: ListenNow(
                                    page: _page,
                                    meta: meta,
                                    colors: c,
                                    recital: recital,
                                    onReciters: _openReciters,
                                    onChoices: _openChoices,
                                    onPlay: (start) {
                                      if (tasmee.on) unawaited(Future.sync(tasmee.stop)); // one voice at a time: the microphone would hear the reciter
                                      close();
                                      start();
                                    },
                                    onClose: close,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                      // The settings: the same veil, and a window as wide as the screen allows (720 at most). Put away
                      // it stays as it was left: the section, the choices open, where its list stood.
                      if (_settings)
                        Positioned.fill(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: close,
                            child: const ColoredBox(color: Color.fromRGBO(0, 0, 0, .38)),
                          ),
                        ),
                      Positioned.fill(
                        key: const ValueKey('settings'),
                        child: Offstage(
                          offstage: !_settings,
                          // (nothing moves in it while it is put away)
                          child: TickerMode(
                            enabled: _settings,
                            child: LayoutBuilder(
                              builder: (context, box) => Center(
                                child: SizedBox(
                                  width: math.min(720, box.maxWidth - 24),
                                  height: math.min(box.maxHeight * .84, 780),
                                  child: SettingsSheet(
                                    store: widget.store,
                                    content: widget.content,
                                    colors: c,
                                    tab: _settingsTab,
                                    rules: _rulesAsked,
                                    onTab: (t) {
                                      if (t == SettingsTab.news) widget.store.set('news', '$newsTop');
                                      setState(() => _settingsTab = t);
                                      _settingsTour(again: false);
                                    },
                                    onHelp: () => _settingsTour(again: true),
                                    onTour: (n) => switch (n) {
                                      0 => appTour(),
                                      1 => reciteTour(),
                                      2 => setState(() {
                                        widget.store.set('news', '$newsTop');
                                        _settingsTab = SettingsTab.news;
                                      }),
                                      _ => () {
                                        close();
                                        showWelcome();
                                      }(),
                                    },
                                    theme: widget.theme,
                                    onTheme: (v) => widget.onThemeChoice?.call(v),
                                    onChanged: () {
                                      _wake();
                                      wear(widget.store).then((anew) {
                                        if (anew && mounted) setState(() {});
                                      });
                                      setState(_reground);
                                      _mark(_page);
                                      tasmee.choices();
                                      recital.favour();
                                    },
                                    onShare: openSharing,
                                    onToast: toast,
                                    onTool: (id) {
                                      if (id != 'theme-go') close();
                                      _openTool(id);
                                    },
                                    onClose: close,
                                    mine: mine,
                                    meta: meta,
                                    onJump: (page, ayah) {
                                      close();
                                      jumpTo(page, ayah);
                                    },
                                    onNote: openNote,
                                    onShareItem: shareItem,
                                    files: widget.files,
                                    qid: qid,
                                    drive: drive,
                                    onRestored: widget.onRestart,
                                    web: _web,
                                    page: _page,
                                    pages: widget.source,
                                    openLink: widget.openLink,
                                    version: widget.version,
                                    onAbout: openAbout,
                                    onShareApp: openAppShare,
                                    update: _update,
                                    onUpdate: _openUpdate,
                                    projects: widget.projects,
                                    offline: widget.offline,
                                    kept: widget.kept,
                                    recitations: recitations,
                                    onReciters: _openReciters,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      // The window of a place on the page (a word, an ayah, a surah, the page): the same veil and frame.
                      if (_place != null) ...[
                        Positioned.fill(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: close,
                            child: const ColoredBox(color: Color.fromRGBO(0, 0, 0, .38)),
                          ),
                        ),
                        Positioned.fill(
                          child: LayoutBuilder(
                            builder: (context, box) => _overKeyboard(
                              context,
                              safeBottom,
                              // (a phone held sideways: 600 wide at most, in the middle, over the two pages' spine; the web
                              // app's landscape and max-height 520)
                              (room) => SizedBox(
                                width: box.maxWidth > box.maxHeight && MediaQuery.sizeOf(context).height <= 520 ? math.min(600, box.maxWidth - 32) : math.min(520, box.maxWidth - 24),
                                height: box.maxWidth > box.maxHeight && MediaQuery.sizeOf(context).height <= 520
                                    ? math.min(box.maxHeight - 12, room)
                                    : math.min(math.min(box.maxHeight * .84, 780), room),
                                child: PlaceSheet(
                                  place: _place!,
                                  level: _level,
                                  meta: meta,
                                  colors: c,
                                  projects: widget.projects,
                                  content: widget.content,
                                  store: widget.store,
                                  memory: _sheetMemory,
                                  pageOf: widget.source.peek,
                                  ayat: widget.ayat,
                                  marks: marks,
                                  mutFocus: mutFocus,
                                  onLevel: setLevel,
                                  onStep: step,
                                  onClose: close,
                                  onHelp: (steps) => tours.start('sheettour', steps, again: true),
                                  onReport: openReport,
                                  onToast: toast,
                                  onJump: jumpTo,
                                  onRules: openRules,
                                  onShow: showAyat,
                                  mine: mine,
                                  onListen: openListen,
                                  onNoted: () => setState(_reground),
                                  onName: askName,
                                  onShare: openShare,
                                  sounds: widget.sounds,
                                  soundFiles: widget.soundFiles,
                                  reciting: () => tasmee.on,
                                  pageLoad: widget.source.page,
                                  onWord: (word, text) {
                                    final at = _place;
                                    if (at != null) setState(() => _place = Place(page: at.page, surah: at.surah, ayah: at.ayah, word: word, text: text));
                                  },
                                ),
                              ),
                            ),
                          ),
                        ),
                        // «استماع», a window of its own over the place's window: a touch beside it closes it alone
                        if (_listen) ...[
                          Positioned.fill(
                            child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: closeListen),
                          ),
                          Positioned.fill(
                            child: LayoutBuilder(
                              builder: (context, box) => _overKeyboard(
                                context,
                                safeBottom,
                                (room) => ConstrainedBox(
                                  constraints: BoxConstraints(maxHeight: math.min(math.min(box.maxHeight * .84, 780), room)),
                                  child: SizedBox(
                                    width: math.min(520, box.maxWidth - 24),
                                    child: ListenWindow(
                                      key: ValueKey('listen-${_level.name}-${_place!.page}-${_place!.surah}-${_place!.ayah}'),
                                      place: _place!,
                                      level: _level,
                                      meta: meta,
                                      colors: c,
                                      recital: recital,
                                      onPlay: _play,
                                      onHifz: (e) => openHifz(at: (surah: e.surah, from: e.from, to: e.to)),
                                      onReciters: _openReciters,
                                      onChoices: _openChoices,
                                      onClose: closeListen,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                        // «اسمك في تعليقاتك», asked over the window the first time a note is about to be written
                        if (_naming) ...[
                          // (what is under it waits for the answer)
                          Positioned.fill(
                            child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () {}),
                          ),
                          Positioned.fill(
                            child: LayoutBuilder(
                              builder: (context, box) => _overKeyboard(
                                context,
                                safeBottom,
                                (room) => ConstrainedBox(
                                  constraints: BoxConstraints(maxWidth: math.min(720, box.maxWidth - 24), maxHeight: math.min(math.min(box.maxHeight * .84, 780), room)),
                                  child: NameWindow(colors: c, onDone: _named),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                      // «مساحتي»: the same veil and frame, one height whatever its tab.
                      if (_space) ...[
                        Positioned.fill(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: close,
                            child: const ColoredBox(color: Color.fromRGBO(0, 0, 0, .38)),
                          ),
                        ),
                        Positioned.fill(
                          child: LayoutBuilder(
                            builder: (context, box) => Center(
                              child: SizedBox(
                                width: math.min(560, box.maxWidth - 24),
                                height: spaceHeight(box.maxHeight),
                                child: SpaceWindow(
                                  meta: meta,
                                  colors: c,
                                  mine: mine,
                                  ayat: widget.ayat,
                                  tab: _spaceTab,
                                  onTab: (t) => setState(() => _spaceTab = t),
                                  onHelp: (steps) => tours.start('actour', steps, again: true),
                                  onJump: (page, ayah) {
                                    close();
                                    jumpTo(page, ayah);
                                  },
                                  onNote: openNote,
                                  now: widget.clock == null ? null : DateTime.fromMillisecondsSinceEpoch(widget.clock!()),
                                  onResume: resume,
                                  onToast: toast,
                                  sounds: widget.sounds,
                                  soundFiles: widget.soundFiles,
                                  keepsRecordings: widget.store.get('tsrec', '0') == '1',
                                  sender: widget.sender,
                                  onPlans: _plansMoved,
                                  onPlanGo: planGo,
                                  onChoices: _openChoices,
                                  onAskReminders: _reminders.ask,
                                  onRemindersAllowed: _reminders.allowed,
                                  onClose: close,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                      // The memorising session's window: the same veil and frame; and over it, when asked, the method.
                      if (_hifz) ...[
                        Positioned.fill(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: close,
                            child: const ColoredBox(color: Color.fromRGBO(0, 0, 0, .38)),
                          ),
                        ),
                        Positioned.fill(
                          child: LayoutBuilder(
                            builder: (context, box) => _overKeyboard(
                              context,
                              safeBottom,
                              (room) => SizedBox(
                                width: math.min(560, box.maxWidth - 24),
                                height: math.min(math.min(box.maxHeight * .84, 780), room),
                                child: HifzWindow(
                                  key: ValueKey('hifz-$_hifzOpened'),
                                  meta: meta,
                                  colors: c,
                                  recital: recital,
                                  preset: _hifzAt,
                                  onStart: (session) {
                                    close();
                                    recital.start(session);
                                  },
                                  onReciters: _openReciters,
                                  onChoices: _openChoices,
                                  onToast: toast,
                                  onHelp: () => setGuide(true),
                                  onClose: close,
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (_guide) ...[
                          Positioned.fill(
                            child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => setGuide(false)),
                          ),
                          Positioned.fill(
                            child: LayoutBuilder(
                              builder: (context, box) => Center(
                                child: SizedBox(
                                  width: math.min(720, box.maxWidth - 24),
                                  height: math.min(box.maxHeight * .84, 780),
                                  child: HifzGuide(colors: c, onClose: () => setGuide(false)),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                      // «مواضع للمراجعة» and «كيف أستعمل التسميع؟»: the same veil and frame.
                      if (_review || _reciteGuide || _syncIntro) ...[
                        Positioned.fill(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: _syncIntro ? () => setState(() => _syncIntro = false) : close,
                            child: const ColoredBox(color: Color.fromRGBO(0, 0, 0, .38)),
                          ),
                        ),
                        Positioned.fill(
                          child: LayoutBuilder(
                            builder: (context, box) => Center(
                              child: ConstrainedBox(
                                constraints: BoxConstraints(maxHeight: math.min(box.maxHeight * .84, 780)),
                                child: SizedBox(
                                  width: math.min(_review || _syncIntro ? 560 : 720, box.maxWidth - 24),
                                  child: _syncIntro
                                      ? SyncIntro(colors: c, recordings: widget.store.get('recbk', '0') == '1', onClose: () => setState(() => _syncIntro = false))
                                      : _review
                                      ? ReviewWindow(flags: tasmee.flags, colors: c, onGo: _goToFlag, onClose: () => setReview(false))
                                      : SizedBox(
                                          height: math.min(box.maxHeight * .84, 780),
                                          child: ReciteGuide(colors: c, onClose: () => setReciteGuide(false)),
                                        ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                      // «مشاركة», over the window it came from: the same veil and frame (#share: 460 wide at most)
                      if (_sharing) ...[
                        Positioned.fill(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: closeShare,
                            // (one veil, as the web app's: over a window that has its own, none is added)
                            child: ColoredBox(color: _place != null || _settings || _space ? const Color(0x00000000) : const Color.fromRGBO(0, 0, 0, .38)),
                          ),
                        ),
                        Positioned.fill(
                          child: LayoutBuilder(
                            builder: (context, box) => Center(
                              child: ConstrainedBox(
                                constraints: BoxConstraints(maxHeight: math.min(box.maxHeight * .84, 780)),
                                child: SizedBox(
                                  width: math.min(460, box.maxWidth - 24),
                                  child: ShareWindow(
                                    key: ValueKey('share-$_shareN'),
                                    colors: c,
                                    doc: _shareDoc,
                                    choices: _shareChoices,
                                    text: _shareText,
                                    sender: widget.sender ?? const NoSender(),
                                    paint: _sharePaint,
                                    print: _sharePrint,
                                    reciters: (_) => recitations.reciters(),
                                    video: widget.sounds == null ? null : _shareVideo,
                                    rvKept: widget.store.get('rvreciter', widget.store.get('favrec', '')),
                                    onRv: (v) => widget.store.set('rvreciter', v),
                                    timed: () async {
                                      final fine = await recitations.fineSurahs().catchError((Object _) => const <String, List<int>>{});
                                      return (r) => timedDownTo(r, fine[r.id] ?? const [], (s) => widget.meta.surahs[s]!.name);
                                    },
                                    onReciters: _openReciters,
                                    onChoices: _openChoices,
                                    onClose: closeShare,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                      // «إبلاغ عن خطأ», over the place window (whose veil it shares): #report, 520 wide at most
                      if (_report != null)
                        Positioned.fill(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: closeReport,
                            child: LayoutBuilder(
                              builder: (context, box) => Center(
                                child: GestureDetector(
                                  onTap: () {}, // (a touch inside the window is its own)
                                  child: ConstrainedBox(
                                    constraints: BoxConstraints(maxHeight: math.min(box.maxHeight * .84, 760)),
                                    child: SizedBox(
                                      width: math.min(520, box.maxWidth - 24),
                                      child: ReportWindow(
                                        key: ValueKey('report-$_reportN'),
                                        colors: c,
                                        place: _report!,
                                        store: widget.store,
                                        reporter: reporter,
                                        onClose: closeReport,
                                        onToast: toast,
                                        onChoices: _openChoices,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      // «بحث وتنقّل» rises from the foot of the screen, above the keyboard when there is one, and never
                      // taller than what is left over it less 40. Put away it stays as it was left (what was written,
                      // what was found), out of sight.
                      Positioned.fill(
                        child: Offstage(
                          offstage: !_find,
                          child: Builder(
                            builder: (context) {
                              final lift = math.max(0.0, MediaQuery.viewInsetsOf(context).bottom - safeBottom);
                              return Padding(
                                padding: EdgeInsets.only(bottom: lift),
                                child: Align(
                                  alignment: Alignment.bottomCenter,
                                  child: ConstrainedBox(
                                    constraints: BoxConstraints(maxHeight: math.max(0, stage.maxHeight - lift - 40)),
                                    child: FindPanel(
                                      key: _findKey,
                                      meta: meta,
                                      ayat: widget.ayat,
                                      store: widget.store,
                                      colors: c,
                                      page: _page,
                                      open: _find,
                                      onPage: slideToPage,
                                      onIndex: () => setIndex(true),
                                      onPlace: (p) => jumpTo(p.page, p.ayah),
                                      onAyah: (h) => h.asked ? jumpTo(h.row.page, h.row.key) : jumpTo(h.row.page, null, {for (final i in h.words) '${h.row.key}:${i + 1}'}),
                                      onClose: () => setFind(false),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      // A list opened over whatever is open: its own veil, and a touch on the veil closes the list alone.
                      if (_over != null) ...[
                        Positioned.fill(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: _closeOver,
                            child: const ColoredBox(color: Color.fromRGBO(0, 0, 0, .38)),
                          ),
                        ),
                        Positioned.fill(
                          child: LayoutBuilder(
                            builder: (context, box) => Center(
                              child: ConstrainedBox(
                                constraints: BoxConstraints(maxHeight: math.min(box.maxHeight * .84, 760)),
                                child: SizedBox(width: math.min(520, box.maxWidth - 24), child: _over!(context)),
                              ),
                            ),
                          ),
                        ),
                      ],
                      // «حول التطبيق»: 760 wide at most; a touch on the veil closes it
                      if (_about) ...[
                        Positioned.fill(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: closeAbout,
                            child: const ColoredBox(color: Color.fromRGBO(0, 0, 0, .38)),
                          ),
                        ),
                        Positioned.fill(
                          child: LayoutBuilder(
                            builder: (context, box) => Center(
                              child: ConstrainedBox(
                                constraints: BoxConstraints(maxHeight: box.maxHeight <= 520 ? box.maxHeight - 12 : math.min(box.maxHeight * .94, 840)),
                                child: SizedBox(
                                  width: math.min(760, box.maxWidth - 24),
                                  child: AboutWindow(
                                    colors: c,
                                    version: widget.version,
                                    page: () => PageSource().page(110), // (the app's own pages, whatever print is shown)
                                    onClose: closeAbout,
                                    onNews: () => _aboutTo(SettingsTab.news),
                                    onShare: openAppShare,
                                    onContact: () => _aboutTo(SettingsTab.contact),
                                    article: () => widget.content.json('data/about.json'),
                                    openLink: (u) => widget.openLink?.call(u),
                                    onPrivacy: () => widget.openLink?.call(Uri.parse('https://mobin.app/privacy.html')),
                                    onChannel: (u) => widget.openLink?.call(u),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                      // «شارك التطبيق»: 720 wide at most; a touch on the veil closes it
                      if (_appShare) ...[
                        Positioned.fill(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: closeAppShare,
                            child: const ColoredBox(color: Color.fromRGBO(0, 0, 0, .38)),
                          ),
                        ),
                        Positioned.fill(
                          child: LayoutBuilder(
                            builder: (context, box) => Center(
                              child: ConstrainedBox(
                                constraints: BoxConstraints(maxHeight: box.maxHeight <= 520 ? box.maxHeight - 12 : math.min(box.maxHeight * .94, 760)),
                                child: SizedBox(
                                  width: math.min(720, box.maxWidth - 24),
                                  child: AppShareWindow(colors: c, sender: widget.sender ?? const NoSender(), onClose: closeAppShare, openLink: (u) => widget.openLink?.call(u)),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                      // the welcome round and «جديد في «مبين»»: the veil (a touch on it closes nothing) and the window
                      if (_welcome != null || _news != null || _updateShown) ...[
                        const Positioned.fill(
                          child: AbsorbPointer(child: ColoredBox(color: Color.fromRGBO(0, 0, 0, .38))),
                        ),
                        Positioned.fill(
                          child: LayoutBuilder(
                            builder: (context, box) => Center(
                              child: ConstrainedBox(
                                constraints: BoxConstraints(maxHeight: math.min(box.maxHeight * .84, 780)),
                                child: SizedBox(
                                  width: math.min(_welcome != null ? 460 : 560, box.maxWidth - 24),
                                  child: _welcome != null
                                      ? WelcomeWindow(colors: c, at: _welcome!, timed: _timed, onBack: _welcomeBack, onNext: _welcomeNext, onTry: _welcomeTry)
                                      : _updateShown
                                      ? UpdateWindow(colors: c, update: _update!, onUpdate: _openUpdate, onClose: closeUpdate)
                                      : NewsWindow(colors: c, items: _news!, at: _newsAt, onAt: (n) => setState(() => _newsAt = n), onClose: closeNews),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                      // «أكمل الجولة ←», after «جرّبه»: over all but the round's own window
                      if (_resumeAt != null && _welcome == null)
                        Positioned(
                          left: 12,
                          bottom: 8 + (barFoot && !_full ? _barHeight : 0),
                          child: WelcomeResume(colors: c, onTap: _welcomeResume),
                        ),
                      // «هل أنهيت وردك؟» at the end of the reading plan's wird: 84 above the foot of the screen.
                      if (_wirdQ != null && !_windowOpen)
                        Positioned(
                          left: 12,
                          right: 12,
                          bottom: 84 + safe.bottom + (barFoot && !_full ? _barHeight : 0),
                          child: Center(child: _wirdBox(c)),
                        ),
                      // the small window of a quick tap on a word
                      if (_wpop case final pop?)
                        Positioned.fill(
                          child: Builder(
                            builder: (context) {
                              final room = _popRoom(pop);
                              return WordPopPlace(
                                word: room.word,
                                blocks: room.blocks,
                                top: room.top,
                                child: KeyedSubtree(
                                  key: _wpopKey,
                                  child: WordPopCard(
                                    colors: c,
                                    word: pop.hit.node['data-rasm-uthmani'] ?? '',
                                    parts: pop.parts,
                                    onClose: wordPopClose,
                                    onMore: () {
                                      final h = pop.hit;
                                      setState(() => _wpop = null);
                                      if (pop.page != _page) setState(() => _page = pop.page);
                                      open(Place(page: pop.page, surah: int.parse(h.ayah.split(':')[0]), ayah: h.ayah, word: h.word, text: h.node['data-rasm-uthmani']), Level.word);
                                    },
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      // A short word to the reader, over the top bar and never over the words of the page (Ahmad, 28 Dec
                      // 2026); under the bar while a round or a notice is open.
                      if (_toast != null)
                        Positioned(
                          key: const ValueKey('toast'),
                          left: 8,
                          right: 8,
                          top: _tourOn || _welcome != null || _news != null || _updateShown || _wirdQ != null ? 70 : 8,
                          child: IgnorePointer(
                            child: Center(
                              child: Semantics(
                                liveRegion: true,
                                child: Container(
                                  constraints: const BoxConstraints(maxWidth: 560),
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                  decoration: BoxDecoration(color: c.ink, borderRadius: BorderRadius.circular(12)),
                                  child: Text(
                                    _toast!,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(fontFamily: 'IBM Plex Sans Arabic', fontSize: 13.5, height: 1.5, color: c.paper),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      // a round of tips, over everything
                      TourLayer(tours: tours, colors: c),
                    ],
                  ),
                );
              },
            ),
          ),
          // «شكل الكتاب», one upright page: the room the phone keeps for itself at the foot is part of the table the leaf
          // lies on, and so is the room at the top once full screen has taken the bar away
        ).onTable(_round(pc), safe, veiled: _veiled, top: _full || barFoot, sideTop: _full ? 0 : safe.top + _barHeight, under: _barStrip(c)),
      ),
    );
  }

  /// The page is fitted to the screen (a phone held upright) as the web app's measure() says: the stage less its
  /// padding narrower than 700 and taller than a quarter more than its width; and on a tablet held upright. Elsewhere
  /// the page is a box of its own ([BoxedPage]) that scrolls when it is taller than the screen.
  /// «طريقة عرض المصحف»: "print" (as printed), "flow" (the words set again bigger) or "tafsir" (each ayah with its
  /// content under it); and the size of the writing set again.
  String get view => widget.store.get('view', 'print');
  double get textZoom => ((double.tryParse(widget.store.get('zoom', '1.4')) ?? 1.4).clamp(1.2, 3.0) * 5).roundToDouble() / 5;

  /// The stage of a view whose page scrolls down (the flow and the ayah-and-tafsir views).
  final _stageScroll = ScrollController();

  /// The theme's border stands round the page («إطار الصفحة»): at first shown on a wide screen and hidden on a phone, where it
  /// takes from the writing's size. Only round the page as printed.
  bool get _framed => view == 'print' && wearing?.border != null && borderOn(widget.store, MediaQuery.sizeOf(context).width);

  bool _fits(BoxConstraints stage) {
    if (view != 'print') return false; // (those views are pages that scroll down, as on a wider screen)
    final w = stage.maxWidth - (_full ? 18 : 32), h = stage.maxHeight - (_full ? 0 : _barHeight) - (_full ? 14 : 20);
    if (w < 700 && h > w * 1.25) return true;
    // A tablet held upright is a mushaf held open at one page: the page fills the screen as on a phone, whatever
    // «عرض الصفحات» says; the two pages side by side are for the tablet held sideways (Ahmad, 24 Dec 2026, a Samsung
    // tablet: «لا يملأ الشاشة ويترك فيها فراغات محيطة بالصفحة»، «المفروض يستعرض الصفحتين في الوضع الأفقي فقط»). The web
    // app's measure() knows only the window's width, and gave a tablet a computer's window.
    final screen = MediaQuery.sizeOf(context);
    return screen.shortestSide >= 600 && screen.height > screen.width;
  }

  /// The squares of the page's margin while a finger holds the page aside (gapShow), level with their lines on the
  /// page (its head and its foot included, as the web's .page), 4 in from the screen's sides; a right-hand page has
  /// them on its right.
  Widget _gapTabs(BuildContext context, BoxConstraints stage, MobinColors c) {
    final x = _dx.value, page = _face.page, layout = _face.layout;
    if (!_gap.value || x == 0 || !_fits(stage) || page == null || layout == null) return const SizedBox.shrink();
    final art = _face.key.currentContext?.findRenderObject(), here = context.findRenderObject();
    if (art is! RenderBox || !art.hasSize || !art.attached || here is! RenderBox || !here.hasSize) return const SizedBox.shrink();
    final vb = layout.viewBox, k = math.min(art.size.width / vb.width, art.size.height / vb.height), oy = (art.size.height - vb.height * k) / 2;
    // (where the drawing is on the screen, the page's move left out: it moves only sideways)
    final top = here.globalToLocal(art.localToGlobal(Offset.zero)).dy - _shellTop, h = stage.maxHeight - _shellTop - _shellBottom;
    final onPage = [for (final t in marginItems(page, widget.meta, layout)) t.at(top + oy + (t.y - vb.top) * k)];
    final right = page.number.isOdd;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        for (final t in placeTabs(onPage, h, MarginSquare.highOf(50) / 2))
          Positioned(
            top: _shellTop + t.y - MarginSquare.highOf(50) / 2,
            left: spine ? (right ? stage.maxWidth + BookGap.width / 2 : -BookGap.width / 2) + x - 25 : (right ? stage.maxWidth + 10 + x : x - 60),
            child: MarginSquare(tab: t, colors: c),
          ),
      ],
    );
  }

  /// A wide screen (the web app's measure()): two pages side by side when the screen is 700 wide and the two are 360
  /// tall at least («عرض الصفحات»: «تلقائي»), or when «صفحتان» is chosen and they are 400 tall; else one page as wide as
  /// 620 at most, as tall as that makes it, and never taller than the screen when the screen leaves it room enough. The
  /// pages stand in the middle of the stage, which scrolls when they are taller (a phone held sideways). The stage's
  /// padding is 10 16 (6 16 on a phone held sideways, 7 9 in full screen); the two pages are 6 apart, and touch when
  /// «شكل الكتاب» is on.
  Widget Function(int) _boxedBeside = (_) => const SizedBox.shrink();

  /// The pages shown ([shown], the same widgets always) with the pages beside them: out of sight while nothing turns;
  /// while a turn goes on, moved and cut by the turn alone, none of them drawn again (the web app's #beside).
  Widget _turnStack(Size stage, MobinColors c, Widget shown, Widget Function(int) page) {
    final t = _turnNow, fold = t != null && t.kind == TurnKind.fold, boxed = _isBoxed, book = spine ? c.book : c;
    Widget beside(int n) => RepaintBoundary(key: _besideKeys.putIfAbsent(n, GlobalKey.new), child: page(n));
    Widget at(int n, Widget Function(Widget) wrap) => Positioned.fromRect(
      key: ValueKey('beside-$n'),
      rect: _slot(n, stage),
      // (drawn for the turn alone: nothing of them is touched, or read out)
      child: IgnorePointer(child: ExcludeSemantics(child: wrap(beside(n)))),
    );
    final used = <int>{
      if (fold) ...[t.under, t.back],
      if (t != null && !fold)
        for (final s in t.sides) ...s.pages,
    };
    return Stack(
      clipBehavior: Clip.none,
      children: [
        // (the ground under pages in their boxes, where the pages shown are cut or moved away)
        if (boxed && t != null)
          Positioned.fill(
            top: _barRoom,
            bottom: _foot,
            child: ColoredBox(color: _round(c) ?? c.bg),
          ),
        if (fold) ...[
          // the page under the leaf, and the leaf's shade on it
          at(
            t.under,
            (w) => AnimatedBuilder(
              animation: t,
              builder: (context, child) => Transform.translate(offset: t.track, child: child),
              child: w,
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: t,
                builder: (context, child) => Transform.translate(offset: t.track, child: child),
                child: CustomPaint(painter: FoldCast(t)),
              ),
            ),
          ),
        ],
        // the pages shown: they move with the finger, or are cut at the fold
        Positioned.fill(
          key: const ValueKey('shown'),
          child: ClipPath(
            clipper: fold ? FoldCut(t, live: true) : null,
            clipBehavior: fold ? Clip.antiAlias : Clip.none,
            child: AnimatedBuilder(
              animation: Listenable.merge([_dx, ?t]),
              builder: (context, child) {
                final x = _dx.value + (fold ? t.track.dx : 0);
                final faint = x == 0 || (t != null && !_cue) ? 1.0 : (_cue ? 1 - .85 * math.min(1, x.abs() / 42) : math.max(0.35, 1 - x.abs() / (_stageWidth * 1.4)));
                return Transform.translate(
                  offset: Offset(x, 0),
                  child: Opacity(opacity: faint, child: child),
                );
              },
              child: shown,
            ),
          ),
        ),
        if (fold)
          // the leaf's back, folded over what is still down: its shade, the page on it, and its curl at the fold
          Positioned.fill(
            key: const ValueKey('fold'),
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: t,
                builder: (context, child) => Transform.translate(offset: t.track, child: child),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(
                      child: ClipPath(
                        clipper: FoldCut(t),
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Positioned.fill(child: CustomPaint(painter: FoldGlow(t, book.leafEdge))),
                            Positioned.fill(
                              child: AnimatedBuilder(
                                animation: t,
                                builder: (context, child) => Transform(transform: t.backMatrix, child: child),
                                child: Stack(
                                  clipBehavior: Clip.none,
                                  children: [at(t.back, (w) => ClipRRect(clipper: LeafCut(t.backBox), child: w))],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Positioned.fill(child: CustomPaint(painter: FoldCurl(t))),
                  ],
                ),
              ),
            ),
          ),
        if (t != null && !fold)
          for (final s in t.sides) ...[
            for (final n in s.pages)
              at(
                n,
                (w) => AnimatedBuilder(
                  animation: _dx,
                  builder: (context, child) => Transform.translate(offset: Offset(_dx.value + s.at, 0), child: child),
                  child: w,
                ),
              ),
            // between them: the book's edges, or the line where the two pages of one pair meet
            if (s.framed || (s.kind == TurnKind.side && !spine))
              Positioned(
                top: boxed ? _barRoom : (s.framed ? _shellTop - 2 : 0),
                bottom: boxed ? _foot : (s.framed ? _shellBottom - 2 : 0),
                left: 0,
                width: s.framed ? BookGap.width : SpineLine.width,
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _dx,
                    builder: (context, child) =>
                        Transform.translate(offset: Offset(_dx.value + (s.framed ? (s.dir > 0 ? -BookGap.width : stage.width) : (s.dir > 0 ? 0 : stage.width) - SpineLine.width / 2), 0), child: child),
                    child: s.framed ? BookGap(table: c.table, paper: c.book.leafPaper, edge: c.book.leafEdge, under: c.book.leafUnder) : const SpineLine(),
                  ),
                ),
              ),
          ],
        // the pages beside, drawn and out of sight until a turn wants them
        for (final n in _beside)
          if (!used.contains(n)) at(n, (w) => Offstage(child: w)),
      ],
    );
  }

  Widget _boxedStage(BoxConstraints stage, MobinColors c) {
    final screen = MediaQuery.sizeOf(context), short = TopBar.shortFor(screen);
    final sideways = screen.width > screen.height, tabletSide = sideways && screen.shortestSide >= 600;
    // a phone held sideways: the mushaf's page alone, without the box that makes it a book's leaf (the web app's
    // phoneDev(); Ahmad, 19 Dec: the page's edges are for a tablet)
    final phoneTwo = _phoneTwo, bare = sideways && screen.shortestSide < 600 && !phoneTwo;
    final top = _barRoom, foot = _foot, room = stage.maxHeight - top - foot;
    final w = stage.maxWidth - (_full ? 18 : 32), h = room - (_full ? 14 : 20);
    final mode = widget.store.get('mode', 'auto'), fitTwo = ((w - 6) / 2 - 14) / BoxedPage.ratio, two = math.min(h - 99, fitTwo), tall = BoxedPage.roomFor(h);
    final scrolls = view != 'print', flow = view == 'flow' ? textZoom : null;
    double art;
    if (scrolls) {
      // one page, as wide as is comfortable; its height follows what it holds
      _cols = 1;
      art = (math.min(w, flow != null ? 640 : 620) - 14) / BoxedPage.ratio;
    } else if (mode == '2' && w >= 700 && h - 99 >= 400) {
      _cols = 2;
      art = math.min(fitTwo, tall);
    } else if (mode == 'auto' && w >= 700 && two >= 360) {
      _cols = 2;
      art = math.min(fitTwo, tall);
    } else if (tabletSide && mode != '1' && w >= 700) {
      // a tablet held sideways shows the two pages of the open mushaf, «تلقائي» or «صفحتان», each as tall as the
      // screen allows (Ahmad, 19 Dec)
      _cols = 2;
      art = math.min(fitTwo, tall);
    } else if (phoneTwo && w >= 500) {
      // a phone held sideways with «صفحتان» shows the two pages as a tablet does, the book with them (Ahmad, 19 Dec: to
      // try the tablet's look on a phone). Each as wide as half the screen: the stage scrolls, as for one page.
      _cols = 2;
      art = fitTwo;
    } else {
      _cols = 1;
      art = (math.min(w, 620) - 14) / BoxedPage.ratio;
      if (h - 99 >= 460 || (w >= 700 && h - 99 >= 300)) art = math.min(art, tall); // on a wide screen a page is never cut by the screen's foot
    }
    final pad = _full ? const EdgeInsets.symmetric(horizontal: 9, vertical: 7) : EdgeInsets.symmetric(horizontal: 16, vertical: short ? 6 : 10);
    // the book's look joins the two pages at the spine (not on a phone: the web app's bookOn())
    final joined = _cols == 2 && spine && (screen.shortestSide >= 600 || phoneTwo);
    double? tabs; // (the squares beside the pages, once the room beside them is known)
    final framed = _framed, across = framed ? BoxedPage.sizeFor(art, stage.maxWidth, _cols) : (BoxedPage.widthFor(art), 0.0);
    Widget boxedPage(int n) => BoxedPage(
      key: ValueKey(n),
      framed: framed,
      moving: _refit.isAnimating || _footFit.isAnimating,
      across: framed ? across : null,
      tabs: tabs,
      number: n,
      meta: widget.meta,
      source: widget.source,
      colors: spine ? c.book : c, // («شكل الكتاب»: the book's paper and leaf edges)
      artHeight: art,
      spine: spine && !bare,
      joined: joined,
      bare: bare,
      marked: _marked(n),
      onMark: () => pageMark(n),
      lit: _lit(n),
      face: _onSpread(n) ? _faceOf(n) : null,
      onSurah: () {
        _page = n;
        open(_placeOf(n, widget.meta.page(n).surahs.first), Level.surah);
      },
      onNumber: () {
        _page = n;
        open(_placeOf(n), Level.page);
      },
      onButtonDown: () => _onButton = true,
      nextWord: _nextWord,
      flow: flow,
      body: view == 'tafsir'
          ? (pg) => TafsirBody(
              page: pg,
              number: n,
              meta: widget.meta,
              colors: c,
              projects: widget.projects,
              content: widget.content,
              ayat: widget.ayat,
              store: widget.store,
              marks: _marksFor(n),
              onAyah: (k) {
                _page = n;
                open(Place(page: n, surah: int.parse(k.split(':').first), ayah: k), Level.ayah);
              },
              onSurah: (s) {
                _page = n;
                open(_placeOf(n, s), Level.surah);
              },
            )
          : null,
    );
    _boxedBeside = boxedPage;
    Widget page(int n) => RepaintBoundary(key: _shotKey(n), child: boxedPage(n));
    final shown = _shown, frame = across.$1 * shown.length + (shown.length - 1) * (spine ? 0 : 6) + 28;
    if (frame != _frame) {
      _frame = frame; // (the bar was built before the stage: it is built again)
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    }
    final left = math.max(0, (stage.maxWidth - pad.horizontal - (frame - 28)) / 2).roundToDouble();
    tabs = scrolls ? null : tabSize(pad.left + left, MarginSquare.fullSize(BoxedPage.boxK(art)));
    return Padding(
      padding: EdgeInsets.only(top: top, bottom: foot),
      child: ColoredBox(
        // («شكل الكتاب»: the pages lie on the table, as the one upright page does)
        color: bare ? (spine ? c.leafPaper : c.paper) : (spine ? c.table : c.bg),
        child: SingleChildScrollView(
          // (a page turned starts at its top, also a printed page taller than the screen, held sideways: Ahmad, 19 Dec)
          key: ValueKey('stage-scroll-$_start'),
          controller: _stageScroll, // (also a printed page taller than the screen, held sideways)
          padding: pad,
          // (in the middle of the stage on whole points, as the browser sets the pages by their margins, auto: half
          // of what is left on each side, rounded)
          child: Container(
            width: stage.maxWidth - pad.horizontal,
            alignment: Alignment.topLeft,
            padding: EdgeInsets.only(left: left, top: scrolls ? 0 : math.max(0, (room - pad.vertical - BoxedPage.heightFor(art)) / 2).roundToDouble()),
            child: shown.length == 1
                ? page(shown.single)
                : Row(
                    key: const ValueKey('spread'),
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    textDirection: TextDirection.rtl, // the odd page on the right of the open mushaf
                    spacing: spine ? 0 : 6,
                    children: [for (final n in shown) page(n)],
                  ),
          ),
        ),
      ),
    );
  }
}

/// The reader's screen as the recitation sees it.
class _ReciteSide implements TasmeeScreen {
  _ReciteSide(this.s);
  final ReaderScreenState s;

  @override
  int get page => s._page;
  @override
  int get lastPage => s.widget.meta.last;
  @override
  List<List<String>>? get lines => s._linesOf(s._page);
  @override
  Future<void> show(int page) async {
    await s._show(page);
    s._followed = ''; // (the word reached is looked for again on the page now shown)
    s._followWord();
  }

  @override
  void closeWindows() => s.close();
  @override
  String surahName(int surah) => s.widget.meta.surahName(surah);

  @override
  void shake() {
    // two short pulses, as the web app's
    HapticFeedback.vibrate();
    Timer(const Duration(milliseconds: 150), HapticFeedback.vibrate);
  }
}

/// A tool floating above the search, on a phone too narrow for seven tools in its bar (the web app's .dockb): «علاماتي»,
/// or the last of the reader's own order.
class _FloatingTool extends StatelessWidget {
  const _FloatingTool({super.key, required this.id, required this.colors, required this.onTap});
  final String id;
  final MobinColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: TopBar.labelOf(id, dark: colors.dark),
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: colors.panel,
            border: Border.all(color: colors.line),
            borderRadius: BorderRadius.circular(999),
            boxShadow: const [BoxShadow(color: Color.fromRGBO(0, 0, 0, .18), offset: Offset(0, 3), blurRadius: 9.53)],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TopBar.iconOf(id, dark: colors.dark).draw(21, colors.ink),
              const SizedBox(width: 7),
              Text(BarOrder.names[id]!, style: TextStyle(fontSize: 14, height: 1, color: colors.ink)),
            ],
          ),
        ),
      ),
    );
  }
}

class _SearchButton extends StatelessWidget {
  const _SearchButton({super.key, required this.colors, required this.onTap});
  final MobinColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'البحث والتنقل',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: colors.accent,
            border: Border.all(color: colors.accent),
            borderRadius: BorderRadius.circular(999),
            boxShadow: const [BoxShadow(color: Color.fromRGBO(0, 0, 0, .18), offset: Offset(0, 3), blurRadius: 9.53)],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              MobinIcon.search.draw(21, colors.paper),
              const SizedBox(width: 7),
              Text('بحث وتنقّل', style: TextStyle(fontSize: 14, height: 1, color: colors.paper)),
            ],
          ),
        ),
      ),
    );
  }
}

extension on Widget {
  /// This over strips of the table's colour at the foot and the top of the screen, [foot] and [top] high, and at its
  /// sides, [left] and [right] wide from [sideTop] down (nothing under it where [table] is null). While a window is
  /// open over its veil, [veil] is the room the phone keeps for itself, and the same veil lies over that room too: the
  /// window's veil is inside the safe area, and the strips round it stayed bright beside it (Ahmad, 26 Dec 2026, of the
  /// content window on a phone held sideways: «الأجزاء خارج النافذة… بلون معتم شكلها سيء جدا خصوصا عند الحواف»).
  ///
  /// Always the same shape, this under one key, whatever strips there are: were this now wrapped and now bare, or moved
  /// among strips that come and go, everything in it would be made anew (its windows, its scrolling) each time a window
  /// opened or «شكل الكتاب» was switched.
  Widget onTable(Color? table, EdgeInsets kept, {required bool top, required bool veiled, double sideTop = 0, Widget? under}) =>
      _onTable(table, foot: kept.bottom, top: top ? kept.top : 0, veil: veiled ? kept : null, left: kept.left, right: kept.right, sideTop: sideTop, under: under);

  Widget _onTable(Color? table, {required double foot, required double top, EdgeInsets? veil, double left = 0, double right = 0, double sideTop = 0, Widget? under}) => Stack(
    children: [
      if (table != null && foot > 0)
        Positioned(
          key: const ValueKey('table-foot'),
          left: 0,
          right: 0,
          bottom: 0,
          height: foot,
          child: ColoredBox(color: table),
        ),
      if (table != null && top > 0)
        Positioned(
          key: const ValueKey('table-top'),
          left: 0,
          right: 0,
          top: 0,
          height: top,
          child: ColoredBox(color: table),
        ),
      if (table != null && left > 0)
        Positioned(
          key: const ValueKey('table-left'),
          left: 0,
          width: left,
          top: sideTop,
          bottom: 0,
          child: ColoredBox(color: table),
        ),
      if (table != null && right > 0)
        Positioned(
          key: const ValueKey('table-right'),
          right: 0,
          width: right,
          top: sideTop,
          bottom: 0,
          child: ColoredBox(color: table),
        ),
      if (under != null) Positioned(key: const ValueKey('bar-foot-room'), left: 0, right: 0, bottom: 0, height: foot, child: under),
      Positioned.fill(key: const ValueKey('reader-body'), child: this),
      if (veil != null) ...[
        // (the sides whole, the top and the foot between them: no corner is veiled twice)
        if (veil.left > 0)
          Positioned(
            key: const ValueKey('veil-left'),
            left: 0,
            width: veil.left,
            top: 0,
            bottom: 0,
            child: const IgnorePointer(child: ColoredBox(color: _veilColor)),
          ),
        if (veil.right > 0)
          Positioned(
            key: const ValueKey('veil-right'),
            right: 0,
            width: veil.right,
            top: 0,
            bottom: 0,
            child: const IgnorePointer(child: ColoredBox(color: _veilColor)),
          ),
        if (veil.top > 0)
          Positioned(
            key: const ValueKey('veil-top'),
            left: veil.left,
            right: veil.right,
            top: 0,
            height: veil.top,
            child: const IgnorePointer(child: ColoredBox(color: _veilColor)),
          ),
        if (veil.bottom > 0)
          Positioned(
            key: const ValueKey('veil-foot'),
            left: veil.left,
            right: veil.right,
            bottom: 0,
            height: veil.bottom,
            child: const IgnorePointer(child: ColoredBox(color: _veilColor)),
          ),
      ],
    ],
  );
}

const _veilColor = Color.fromRGBO(0, 0, 0, .38);
