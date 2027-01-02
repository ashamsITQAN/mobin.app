// «مساحتي» (the web app's #activity window and its paintActivity, spaceRows and paintIndex for the reader's own
// lists): one window of one height from tab to tab, its tabs in a row that scrolls sideways, and under them the tab's
// cards or list. Built here: «نظرة عامة», «علاماتي», «تعليقاتي»; the tabs of plans, sessions, khatmas, memorising and
// figures say they come in a later step.
import 'dart:io';
import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../media/sound_bar.dart';
import '../media/sounds.dart';
import '../share/share_window.dart' show Sender;
import '../data/ayat.dart';
import '../data/dates.dart';
import '../data/meta.dart';
import '../data/mine.dart';
import '../data/plans.dart';
import '../data/stats.dart';
import '../mushaf/page_painter.dart' show PagePainter;
import '../recite/tasmee.dart' show flagNames;
import '../ui/colors.dart';
import '../ui/exact_text.dart';
import '../ui/icons.dart';
import '../ui/tips.dart';
import '../ui/tour.dart' show TourStep;
import '../ui/window.dart';

part 'activity_tabs.dart';
part 'goals_tab.dart';

/// The tabs of «مساحتي», in the web app's order.
enum SpaceTab { home, goals, log, khatma, hifz, stats, marks, notes }

const spaceTabNames = {
  SpaceTab.home: 'نظرة عامة',
  SpaceTab.goals: 'الخطط والأهداف',
  SpaceTab.log: 'الجلسات',
  SpaceTab.khatma: 'الختمة',
  SpaceTab.hifz: 'الحفظ',
  SpaceTab.stats: 'الإحصائيات',
  SpaceTab.marks: 'علاماتي',
  SpaceTab.notes: 'تعليقاتي',
};

/// The name of each level as a note's place is named (the web app's LEVELS).
const _levels = {'ayah': 'الآية', 'word': 'الكلمة', 'surah': 'السورة', 'page': 'الصفحة'};

/// «٣ د», «١ س ٥ د», «٤٠ ث» (the web app's acDur).
String spanOfTime(int sec) {
  final h = sec ~/ 3600, m = (sec % 3600) ~/ 60;
  return h > 0
      ? '${ar(h)} س ${ar(m)} د'
      : m > 0
      ? '${ar(m)} د'
      : '${ar(sec)} ث';
}

class SpaceWindow extends StatefulWidget {
  const SpaceWindow({
    super.key,
    required this.meta,
    required this.colors,
    required this.mine,
    required this.ayat,
    required this.tab,
    required this.onTab,
    required this.onJump,
    required this.onNote,
    required this.onClose,
    this.onResume,
    this.onToast,
    this.onHelp,
    this.onPlans,
    this.onPlanGo,
    this.onChoices,
    this.onAskReminders,
    this.onRemindersAllowed,
    this.now,
    this.sounds,
    this.soundFiles,
    this.keepsRecordings = false,
    this.sender,
  });
  final Meta meta;
  final MobinColors colors;
  final Mine mine;

  /// The sessions' recordings: heard here, and shared as files.
  final Sounds? sounds;
  final SoundFiles? soundFiles;

  /// Whether «تسجيل جلساتي على هذا الجهاز» is on (the recorded khatma says how its recordings come to be kept).
  final bool keepsRecordings;
  final Sender? sender;
  final AyatSource ayat;
  final SpaceTab tab;
  final ValueChanged<SpaceTab> onTab;

  /// Goes to [page], shading [ayah] when one is named; the window closes.
  final void Function(int page, String? ayah) onJump;

  /// Opens the place of a note ("ayah:2:7") in its window, on the tab of the reader's notes.
  final ValueChanged<String> onNote;
  final VoidCallback onClose;

  /// «أكمل من حيث توقفت»: carries on the kind of going through the Quran named ("hifz", "listen", "voice") from the
  /// ayah after the last one reached (its place in the mushaf, counted from 0).
  final void Function(String kind, int at)? onResume;

  /// Shows a short word at the foot of the screen (the web's toast).
  final ValueChanged<String>? onToast;

  /// «؟»: a round on the tabs and on the tab shown.
  final ValueChanged<List<TourStep>>? onHelp;

  /// The plans changed (made, taken away, a wird ticked, a reminder set): the page's wird shade and the reminders follow.
  final VoidCallback? onPlans;

  /// «ابدأ الورد» of a plan: goes to its wird [i] (the reader reads, recites or listens there as the plan's kind says).
  final void Function(Map<String, dynamic> plan, int i)? onPlanGo;

  /// Opens a list to choose from over the window (the web's select): its [label], the (value, words) [choices] and the
  /// [chosen] value; [onPick] gets the value picked.
  final void Function(String label, List<(String, String)> choices, String chosen, ValueChanged<String> onPick)? onChoices;

  /// Asks the phone to let the app send reminders: true when it may.
  final Future<bool> Function()? onAskReminders;

  /// Whether the phone lets the app send them already, without asking.
  final Future<bool> Function()? onRemindersAllowed;

  /// The moment to count «اليوم» and «هذا الأسبوع» from (the clock's own when not given).
  final DateTime? now;

  @override
  State<SpaceWindow> createState() => _SpaceWindowState();
}

class _SpaceWindowState extends State<SpaceWindow> with _GoalsTab, _ActivityTabs {
  late final Future<Ayat> _rows = widget.ayat.load();
  final _tabs = ScrollController();
  String _tag = ''; // the tag the notes are browsed by («الكل»: none)

  @override
  MobinColors get c => widget.colors;
  @override
  TextStyle get _ui => TextStyle(fontFamily: windowFace, color: c.ink, fontWeight: FontWeight.w400);

  final _chosen = GlobalKey();

  @override
  void initState() {
    super.initState();
    _readRecs();
    WidgetsBinding.instance.addPostFrameCallback((_) => _show());
  }

  @override
  void didUpdateWidget(SpaceWindow old) {
    super.didUpdateWidget(old);
    if (old.tab != widget.tab) WidgetsBinding.instance.addPostFrameCallback((_) => _show());
  }

  /// The chosen tab is brought into sight in its row when it changes, by the least scroll (the browser's «nearest»);
  /// on opening the row stays at its start, as on the web.
  void _show() {
    final at = _chosen.currentContext;
    if (!mounted || at == null) return;
    Scrollable.ensureVisible(at, alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd);
    Scrollable.ensureVisible(at, alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart);
  }

  @override
  void dispose() {
    _tabs.dispose();
    _pDays.dispose();
    _gTitle.dispose();
    _gN.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sessions = _sessions();
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      label: 'مساحتي',
      explicitChildNodes: true,
      child: Container(
        key: const ValueKey('space'),
        decoration: windowFrame(c),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            WindowTop(
              colors: c,
              title: 'مساحتي',
              sub: sessions.isEmpty ? null : '${ar(sessions.length)} جلسة',
              buttons: [
                CornerButton(
                  key: const ValueKey('ac-help'),
                  sign: '؟',
                  label: 'تلميحات هذا القسم',
                  colors: c,
                  size: 17,
                  color: c.accent,
                  weight: FontWeight.w700,
                  onTap: () => widget.onHelp?.call(spaceSteps(widget.tab.name)),
                ),
                CornerButton(key: const ValueKey('space-close'), sign: '×', label: 'إغلاق', colors: c, onTap: widget.onClose),
              ],
            ),
            Container(
              height: 40,
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: c.line)),
              ),
              child: SingleChildScrollView(
                key: const ValueKey('space-tabs'),
                controller: _tabs,
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final t in SpaceTab.values) ...[if (t.index > 0) const SizedBox(width: 2), _tabButton(t)],
                  ],
                ),
              ),
            ),
            Expanded(
              child: FutureBuilder<Ayat>(
                future: _rows,
                builder: (context, snap) => ListView(
                  key: ValueKey('space-body-${widget.tab.name}'),
                  // (the last card's own 4 under it, where the list ends in a card)
                  padding: EdgeInsets.fromLTRB(16, 10, 16, widget.tab == SpaceTab.home || widget.tab == SpaceTab.goals ? 22 : 18),
                  children: switch (widget.tab) {
                    SpaceTab.home => _home(snap.data, sessions),
                    SpaceTab.marks => _marks(),
                    SpaceTab.notes => _notes(snap.data),
                    SpaceTab.goals => _goals(snap.data, sessions),
                    _ when snap.data == null => const [],
                    SpaceTab.stats => _gapped(_stats(snap.data!, sessions)),
                    _ when sessions.isEmpty && widget.tab != SpaceTab.khatma => [_empty('لا يوجد نشاط مسجَّل بعد. اضغط «تسميع» في الشريط العلوي واقرأ، فتُسجَّل الجلسة هنا عند انتهائها.')],
                    SpaceTab.log => _gapped(_log(snap.data!, sessions)),
                    SpaceTab.khatma => _gapped(_khatma(snap.data!, sessions, map: false)),
                    SpaceTab.hifz => _gapped(_khatma(snap.data!, sessions, map: true)),
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tabButton(SpaceTab t) {
    final on = widget.tab == t, name = spaceTabNames[t]!;
    return Padding(
      key: on ? _chosen : null,
      padding: EdgeInsets.zero,
      child: Semantics(
        button: true,
        selected: on,
        label: name,
        excludeSemantics: true,
        child: GestureDetector(
          key: ValueKey('space-tab-${t.name}'),
          behavior: HitTestBehavior.opaque,
          onTap: () => widget.onTab(t),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: on ? c.accent : const Color(0x00000000), width: 2)),
            ),
            child: Text(
              name,
              style: _ui.copyWith(fontSize: 13.5, height: 21 / 13.5, color: on ? c.accent : c.muted, fontWeight: on ? FontWeight.w600 : FontWeight.w400),
            ),
          ),
        ),
      ),
    );
  }

  // ---------- the kept sittings ----------
  List<Map<String, dynamic>> _sessions() {
    final out = <Map<String, dynamic>>[
      for (final v in widget.mine.sessions.values)
        if (v case final Map<String, dynamic> x when x['del'] != true && x['r'] is List) x,
    ];
    out.sort((a, b) => ((b['t'] as num?) ?? 0).compareTo((a['t'] as num?) ?? 0));
    return out;
  }

  /// «١٢ آية · ٣ د · ٢ جلسة» since [from], or «لا جلسات».
  String _sum(List<Map<String, dynamic>> all, int from) {
    var n = 0, d = 0, count = 0;
    for (final x in all) {
      if (((x['t'] as num?) ?? 0) < from) continue;
      count += 1;
      d += ((x['d'] as num?) ?? 0).toInt();
      for (final r in x['r'] as List) {
        if (r is List && r.length == 2) n += (r[1] as num).toInt() - (r[0] as num).toInt() + 1;
      }
    }
    return count > 0 ? '${ayatN(n)} · ${spanOfTime(d)} · ${ar(count)} جلسة' : 'لا جلسات';
  }

  // ---------- «نظرة عامة» ----------
  List<Widget> _home(Ayat? rows, List<Map<String, dynamic>> sessions) {
    final now = widget.now ?? DateTime.now(), day = DateTime(now.year, now.month, now.day);
    final week = day.subtract(Duration(days: (day.weekday + 1) % 7)); // the week begins on Saturday
    final marks = widget.mine.marks, notes = widget.mine.notes;
    final goes = <Widget>[];
    if (rows != null) {
      for (final (kind, icon, name) in _resumes) {
        goes.addAll(_resumeAll(kind, icon, name, rows, sessions));
      }
    }
    final sorted = sortedNotes(notes);
    return [
      _card([_smallLine('اليوم: ${fmtDate(now.millisecondsSinceEpoch, local: now)}')]),
      if (goes.isNotEmpty) _card([_head('أكمل من حيث توقفت'), ...goes]),
      _card([
        _head('الأهداف', button: _small(widget.mine.goals.isEmpty ? 'أضف هدفًا' : 'إدارة الأهداف', () => widget.onTab(SpaceTab.goals), inHead: true)),
        ...[for (final (i, gl) in widget.mine.goals.indexed) _goalRow(gl, withDel: false, first: i == 0)].ifEmpty(_smallLine('لا أهداف بعد. ضع وردًا يوميًّا أو مقدار حفظ أو مهمة تتابعها.')),
      ]),
      _card([
        _head('نشاطي', button: _small('التفاصيل', () => widget.onTab(SpaceTab.log), inHead: true)),
        _line('اليوم', _sum(sessions, day.millisecondsSinceEpoch)),
        _line('هذا الأسبوع', _sum(sessions, week.millisecondsSinceEpoch)),
      ]),
      _card([
        _head('علاماتي', button: _small('الكل', () => widget.onTab(SpaceTab.marks), inHead: true)),
        ...[
          for (final (kind, letter, name) in Mine.markKinds)
            if (marks[kind] case final m?)
              _line(
                'علامة $name ($letter): ${_ayahName(m['key'] as String)} ',
                'ص ${ar(m['page'])}',
                inline: true,
                button: _small('اذهب', () => widget.onJump((m['page'] as num).toInt(), m['key'] as String)),
              ),
        ].ifEmpty(_smallLine('لا علامات بعد. المس رقم آية ثم اختر علامة.')),
      ]),
      _card([
        _head('تعليقاتي (${ar(notes.length)})', button: _small('الكل', () => widget.onTab(SpaceTab.notes), inHead: true)),
        ...[for (final k in sorted.take(2)) _line('${noteWhere(widget.meta, k, notes[k]!)}: ', _cut(notes[k]!['t'] as String), inline: true, button: _small('افتح', () => widget.onNote(k)))]
            .ifEmpty(_smallLine('لا تعليقات بعد.')),
      ]),
    ];
  }

  static const _book = MobinIcon('0 0 24 24', '<path d="M4 5.5c2.5-1 5-1 8 1 3-2 5.5-2 8-1v13c-2.5-1-5-1-8 1-3-2-5.5-2-8-1z"/><path d="M12 6.5v13"/>');
  static const _ear = MobinIcon('0 0 24 24', '<path d="M4 13v-1a8 8 0 0 1 16 0v1"/><rect x="3" y="13" width="4" height="7" rx="1.5"/><rect x="17" y="13" width="4" height="7" rx="1.5"/>');
  static const _brain = MobinIcon(
    '0 0 24 24',
    '<path d="M12 5.5a3 3 0 0 0-5.6-1.5A3.2 3.2 0 0 0 4 8.5a3.5 3.5 0 0 0 .5 6.2A3.3 3.3 0 0 0 8 19.5a3 3 0 0 0 4-1.2m0-12.8a3 3 0 0 1 5.6-1.5A3.2 3.2 0 0 1 20 8.5a3.5 3.5 0 0 1-.5 6.2A3.3 3.3 0 0 1 16 19.5a3 3 0 0 1-4-1.2m0-12.8v12.8"/>',
  );
  static const _mic = MobinIcon('0 0 24 24', '<rect x="9" y="3" width="6" height="11" rx="3"/><path d="M5.5 11a6.5 6.5 0 0 0 13 0M12 17.5V21M8.5 21h7"/>');

  /// Where a way through the Quran carries on (the web app's resumeG): a kind with a plan from the start of its wird
  /// (the recorded khatma too, when it has one); else the ayah after the last one reached; -1 for none.
  int _resumeAt(String kind, Ayat rows, List<Map<String, dynamic>> sessions) {
    final n = rows.rows.length;
    int after(Object? k) => k is Map && k['last'] is num && (k['last'] as num) >= 0 ? ((k['last'] as num).toInt() + 1) % n : -1;
    int wird(String kind) {
      final pl = widget.mine.planOf(kind), i = pl == null ? -1 : planCur(pl);
      return i >= 0 ? planSegsOf(pl!)[i][0] : -1;
    }

    if (resumeMark(widget.mine, kind) case final m?) return rows.indexOf(m['key'] as String);
    if (kind == 'read' || kind == 'rev' || kind == 'mem' || (kind == 'voice' && widget.mine.planOf('voice') != null)) return wird(kind);
    if (kind == 'hifz') {
      final x = sessions.where((x) => x['k'] == 'h').firstOrNull;
      return x == null ? -1 : ((((x['r'] as List).last as List)[1] as num).toInt() + 1) % n;
    }
    return after(kind == 'listen' ? widget.mine.listening : widget.mine.activity['kh']);
  }

  /// The buttons of a kind: the place it stopped at, then the places before it (the web app's resumeBtns; see [moveOn]).
  @override
  List<Widget> _resumeAll(String kind, MobinIcon icon, String name, Ayat rows, List<Map<String, dynamic>> sessions) {
    final g = _resumeAt(kind, rows, sessions), n = rows.rows.length, mark = resumeMark(widget.mine, kind);
    if (g < 0 || g >= n) return const [];
    final before = mark != null
        ? [if (mark['prev'] case {'key': final String k}) rows.indexOf(k)]
        : switch (kind) {
            'listen' => placesBefore(widget.mine.listening),
            'hifz' => recitedBefore(sessions, 'h', widget.meta.surahEndOf),
            'voice' when widget.mine.planOf('voice') == null => recitedBefore(sessions, 'r', widget.meta.surahEndOf),
            _ => const <int>[],
          };
    return [
      _resume(kind, icon, mark == null ? name : resumeMarkNames[kind]!.$2, rows.rows[g], g),
      for (final x in before)
        if (x != g && x >= 0 && x < n) _resume(kind, icon, _resumesBefore[kind]!, rows.rows[x], x, before: true),
    ];
  }

  static const _resumesBefore = {
    'read': 'أكمل التلاوة السابقة',
    'voice': 'أكمل الموضع الصوتي السابق',
    'listen': 'أكمل السماع السابق',
    'hifz': 'أكمل التسميع السابق',
    'rev': 'أكمل المراجعة السابقة',
    'mem': 'أكمل الحفظ السابق',
  };

  /// The ways to carry on, in the web app's order (RESUME).
  static const _resumes = [
    ('read', _book, 'أكمل ورد التلاوة'),
    ('voice', _mic, 'أكمل الختمة الصوتية'),
    ('listen', _ear, 'أكمل السماع'),
    ('hifz', _brain, 'أكمل التسميع'),
    ('rev', _brain, 'أكمل ورد المراجعة'),
    ('mem', _ear, 'أكمل ورد الحفظ'),
  ];

  /// A way to carry on (the web app's .resume): a round sign, what it carries on and from where, and an arrow.
  Widget _resume(String kind, MobinIcon icon, String name, AyahRow row, int g, {bool before = false}) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Semantics(
      button: true,
      label: '$name، ${widget.meta.surahName(row.surah)} الآية ${ar(row.ayah)}',
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey(before ? 'resume-$kind-$g' : 'resume-$kind'),
        behavior: HitTestBehavior.opaque,
        onTap: () => widget.onResume?.call(kind, g),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            // (the tint laid on the card's paper: the shadow is drawn outside the box only, as the browser draws it)
            color: Color.alphaBlend(c.tintSoft, c.paper),
            border: Border.all(color: Color.lerp(c.line, c.accent, .35)!),
            borderRadius: BorderRadius.circular(14),
            boxShadow: const [BoxShadow(color: Color.fromRGBO(0, 0, 0, .14), offset: Offset(0, 1), blurRadius: 1.73)],
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: c.accent, shape: BoxShape.circle),
                child: icon.draw(22, c.paper, stroke: 1.7),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: _ui.copyWith(fontSize: 15, fontWeight: FontWeight.w700, height: 22 / 15),
                    ),
                    Text(
                      '${widget.meta.surahName(row.surah)} · الآية ${ar(row.ayah)} · ص ${ar(row.page)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _ui.copyWith(fontSize: 13, color: c.muted, height: 19 / 13),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text('‹', style: _ui.copyWith(fontSize: 24, height: 1, color: c.accent)),
            ],
          ),
        ),
      ),
    ),
  );

  // ---------- «علاماتي» ----------
  List<Widget> _marks() {
    final marks = widget.mine.marks;
    final rows = [
      for (final (kind, letter, name) in Mine.markKinds)
        if (marks[kind] case final m?)
          _row(
            key: 'mark-$kind',
            lead: _flag(kind, letter),
            title: 'علامة $name',
            sub: '${_ayahName(m['key'] as String, dot: true)} · ${fmtDate(((m['t'] as num?) ?? 0).toInt())}',
            page: (m['page'] as num?)?.toInt(),
            onTap: () => widget.onJump((m['page'] as num).toInt(), m['key'] as String),
            onDelete: () => _deleteMark(kind, 'علامة $name'),
          ),
    ];
    // the page's ribbon, first (Ahmad, Dec 2026: it showed only in the settings)
    if (marks['page'] case final m?) {
      final page = (m['page'] as num).toInt();
      rows.insert(
        0,
        _row(
          key: 'mark-page',
          lead: _flag('page', '▮'),
          title: 'علامة الصفحة',
          sub: '${widget.meta.pageSurah(page)} · ${fmtDate(((m['t'] as num?) ?? 0).toInt())}',
          page: page,
          onTap: () => widget.onJump(page, null),
          onDelete: () => _deleteMark('page', 'علامة الصفحة'),
        ),
      );
    }
    return rows.isEmpty ? [_empty('لا علامات بعد. المس رقم آية في المصحف، ثم اختر علامة الحفظ أو القراءة أو المراجعة. ولعلامة الصفحة اضغط الشريط في رأس الصفحة.')] : rows;
  }

  /// «حذف» of a mark, asked first (Ahmad, 24 Dec 2026).
  Future<void> _deleteMark(String kind, String title) async {
    if (!await askYesNo(context, c, 'حذف $title؟', 'حذف')) return;
    widget.mine.setMark(kind);
    if (mounted) setState(() {});
    widget.onToast?.call('حُذفت $title.');
  }

  /// A mark's flag, as it stands over the ayah's number on the page.
  Widget _flag(String kind, String letter) => Center(
    child: Container(
      constraints: const BoxConstraints(minWidth: 17),
      height: 17,
      padding: const EdgeInsets.symmetric(horizontal: 3),
      decoration: BoxDecoration(
        color: kind == 'page' ? const Color(0xFFC0392B) : PagePainter.markColours[kind],
        borderRadius: const BorderRadius.only(topLeft: Radius.circular(9), topRight: Radius.circular(9), bottomRight: Radius.circular(9)),
        boxShadow: [BoxShadow(color: c.paper, spreadRadius: 1.5)],
      ),
      child: Center(
        widthFactor: 1,
        child: Text(
          letter,
          style: _ui.copyWith(fontSize: 11, height: 17 / 11, color: const Color(0xFFFFFFFF), fontWeight: FontWeight.w600),
        ),
      ),
    ),
  );

  // ---------- «تعليقاتي» ----------
  List<Widget> _notes(Ayat? rows) {
    final notes = widget.mine.notes, tags = widget.mine.allTags, colours = widget.mine.tagColours;
    if (_tag.isNotEmpty && !tags.contains(_tag)) _tag = '';
    int count(String t) => notes.values.where((v) => Mine.tagsOf(v).contains(t)).length;
    final shown = sortedNotes(notes).where((k) => _tag.isEmpty || Mine.tagsOf(notes[k]).contains(_tag)).toList();
    Widget chip(String t, String label) {
      final on = _tag == t, colour = colourOf(colours[t]);
      return GestureDetector(
        key: ValueKey('tag-${t.isEmpty ? '*' : t}'),
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _tag = t),
        // (a tag with a colour: the chip's start edge 5 wide in it on its rounded frame, the web app's
        // border-inline-start, drawn as the bracket the browser draws)
        child: CustomPaint(
          foregroundPainter: colour == null ? null : _Edge(colour, Directionality.of(context)),
          child: Container(
            height: 27,
            padding: EdgeInsetsDirectional.only(start: colour != null ? 14 : 10, end: 10),
            decoration: BoxDecoration(
              color: on ? c.accent : null,
              border: Border.all(color: on ? c.accent : c.line),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Center(
              widthFactor: 1,
              child: Text(
                label,
                style: _ui.copyWith(fontSize: 13, height: 19 / 13, color: on ? c.paper : c.ink),
              ),
            ),
          ),
        ),
      );
    }

    return [
      if (tags.isNotEmpty)
        _card([
          _head('تصفّح بحسب الوسم'),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Wrap(spacing: 6, runSpacing: 6, children: [chip('', 'الكل (${ar(notes.length)})'), for (final t in tags) chip(t, '#$t (${ar(count(t))})')]),
          ),
          // the colour of the tag chosen: its notes are shaded in it on the page, unless a note has its own
          if (_tag.isNotEmpty) _tagColour(_tag, colours[_tag]),
        ]),
      // (the card's margin under it: between two cards the two margins are one, but a row has none)
      if (tags.isNotEmpty) const SizedBox(height: 4),
      for (final k in shown)
        () {
          final v = notes[k]!, text = v['t'] as String, title = v['title'] is String && (v['title'] as String).isNotEmpty ? '${v['title']} — ' : '';
          final tagLine = Mine.tagsOf(v).map((t) => '#$t').join(' ');
          var page = (v['page'] as num?)?.toInt();
          if (page == null && rows != null && k.split(':').length >= 3) page = rows.row(k.split(':').sublist(1, 3).join(':'))?.page;
          return _row(
            key: 'note-$k',
            lead: Center(
              child: Text(
                _levels[k.split(':')[0]] ?? '',
                style: TextStyle(fontFamily: 'Amiri', fontSize: 12, color: c.mark),
              ),
            ),
            title: '$title${noteWhere(widget.meta, k, v)}',
            sub: '${fmtDate(((v['u'] as num?) ?? 0).toInt())}${text.isEmpty ? '' : ' · ${text.length > 80 ? '${text.substring(0, 80)}…' : text}'}${tagLine.isEmpty ? '' : ' · $tagLine'}',
            page: page,
            edge: colourOf(widget.mine.colourOfNote(v)),
            onTap: () => widget.onNote(k),
          );
        }(),
      if (shown.isEmpty) _empty('لا تعليقات بعد. افتح نافذة أي كلمة أو آية أو صفحة أو سورة، ثم اكتب في تبويب «تعليقاتي».'),
    ];
  }

  /// «لون الوسم «…»:» and its list of colours by name (the web app's colPick in a .gform), with a patch of the colour.
  Widget _tagColour(String tag, String? hex) {
    final choices = [('', 'بلا لون'), ...noteColours];
    final ui = _ui.copyWith(fontSize: 15);
    // (a list's box is as wide as its widest choice, with its padding, its edges and the arrow's room)
    var widest = 0.0;
    for (final (_, name) in choices) {
      final tp = TextPainter(
        text: TextSpan(text: name, style: ui),
        textDirection: TextDirection.rtl,
      )..layout();
      widest = math.max(widest, tp.width);
    }
    final label = 'لون الوسم $tag', fill = colourOf(hex);
    return Padding(
      key: ValueKey('tagc-$tag'),
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text('لون الوسم «$tag»:', style: _ui.copyWith(fontSize: 12.5, height: 19 / 12.5)),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: (widest + 16 + 2 + 21).ceilToDouble(),
                child: ChoiceBox(
                  key: const ValueKey('tagc-pick'),
                  shown: choices.firstWhere((x) => x.$1 == (hex ?? ''), orElse: () => choices.first).$2,
                  label: label,
                  colors: c,
                  height: 36,
                  start: 8,
                  onTap: () => widget.onChoices?.call(label, choices, hex ?? '', (v) => setState(() => widget.mine.setTagColour(tag, v.isEmpty ? null : v))),
                ),
              ),
              const SizedBox(width: 5),
              Container(
                width: 26,
                height: 18,
                decoration: BoxDecoration(
                  color: fill?.withValues(alpha: .55),
                  border: Border.all(color: c.line),
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _ayahName(String key, {bool dot = false}) {
    final a = key.split(':');
    return dot ? '${widget.meta.surahName(int.parse(a[0]))} · الآية ${ar(a[1])}' : '${widget.meta.surahName(int.parse(a[0]))} ${ar(a[1])}';
  }

  // ---------- the pieces ----------
  /// A card of the overview (.idx-list li.card).
  @override
  Widget _card(List<Widget> children) => Container(
    // (4 above it: the browser lets the 4 under one card and the 4 above the next fall together)
    margin: const EdgeInsets.fromLTRB(2, 4, 2, 0),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: c.paper,
      border: Border.all(color: c.line),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
  );

  /// A card's title, with its button at the other end.
  @override
  Widget _head(String title, {Widget? button}) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      children: [
        Expanded(
          child: ExactText(
            title,
            style: _ui.copyWith(fontSize: 14, color: c.muted, fontWeight: FontWeight.w600),
            lineHeight: 21,
          ),
        ),
        ?button,
      ],
    ),
  );

  /// A small plain button of a card; one in a card's title speaks the title's muted, heavier type.
  Widget _small(String name, VoidCallback onTap, {bool inHead = false}) => Semantics(
    button: true,
    label: name,
    excludeSemantics: true,
    child: GestureDetector(
      key: ValueKey('space-btn-$name'),
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 27,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          border: Border.all(color: c.line),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          name,
          style: _ui.copyWith(fontSize: 13, height: 19 / 13, color: inHead ? c.muted : c.ink, fontWeight: inHead ? FontWeight.w600 : FontWeight.w400),
        ),
      ),
    ),
  );

  /// The card's main button, the whole width, filled in the accent.
  @override
  Widget _main(String name, VoidCallback onTap, {Key? key}) => Semantics(
    button: true,
    label: name,
    excludeSemantics: true,
    child: GestureDetector(
      key: key ?? const ValueKey('space-main'),
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: c.accent,
          border: Border.all(color: c.accent),
          borderRadius: BorderRadius.circular(8),
        ),
        child: ExactText(
          name,
          style: _ui.copyWith(fontSize: 15, color: c.paper, fontWeight: FontWeight.w600),
          lineHeight: 22,
          align: TextAlign.center,
        ),
      ),
    ),
  );

  /// The web's cut of a long note on the overview: its first 60 letters and «…».
  static String _cut(String t) => t.length > 60 ? '${t.substring(0, 60)}…' : t;

  /// A line of a card: its words at the start, a smaller muted word (or, [inline], the rest of the words after them)
  /// and its button at the end.
  Widget _line(String words, String small, {bool inline = false, Widget? button}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Expanded(
          child: inline
              // (half a point lower: the browser puts this line's letters on the baseline it shares with the button)
              ? Transform.translate(
                  offset: const Offset(0, .5),
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: words),
                        TextSpan(
                          text: small,
                          style: TextStyle(fontSize: 11.67, color: c.muted),
                        ),
                      ],
                    ),
                    style: _ui.copyWith(fontSize: 14, height: 21 / 14),
                  ),
                )
              : Text(words, style: _ui.copyWith(fontSize: 14, height: 21 / 14)),
        ),
        if (!inline)
          Text(
            small,
            style: _ui.copyWith(fontSize: 11.67, color: c.muted, height: 18 / 11.67),
          ),
        if (button != null) ...[const SizedBox(width: 8), button],
      ],
    ),
  );

  /// A row of a list (.idx-list button): its sign, its title in the naskh with a line under it, and its page.
  Widget _row({required String key, required Widget lead, required String title, required String sub, int? page, Color? edge, required VoidCallback onTap, VoidCallback? onDelete}) {
    final row = Semantics(
      button: true,
      label: '$title، $sub',
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey(key),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: CustomPaint(
          foregroundPainter: edge == null ? null : _Edge(edge, Directionality.of(context)),
          child: Padding(
            padding: EdgeInsetsDirectional.fromSTEB(edge == null ? 8 : 13, 8, 8, 8),
            child: Row(
              children: [
                SizedBox(width: 36, child: lead),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ExactText(
                        title,
                        style: TextStyle(fontFamily: 'Amiri', fontSize: 18, color: c.ink),
                        lineHeight: 31,
                      ),
                      // (the naskh of the title, a size smaller: the browser's rule for this line names the ui's type, and a
                      // later one gives it back the naskh)
                      ExactText(
                        sub,
                        style: TextStyle(fontFamily: 'Amiri', fontSize: 13.5, color: c.muted),
                        lineHeight: 24,
                      ),
                    ],
                  ),
                ),
                if (page != null) ...[const SizedBox(width: 10), Text('ص ${ar(page)}', style: _ui.copyWith(fontSize: 12, color: c.muted))],
              ],
            ),
          ),
        ),
      ),
    );
    if (onDelete == null) return row;
    const red = Color(0xFFC62828);
    return Row(
      children: [
        Expanded(child: row),
        // (a word, red, as on the notes of «بياناتي»; the room around it takes the finger too)
        Semantics(
          key: ValueKey('del-$key'),
          button: true,
          label: 'حذف $title',
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onDelete,
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(8, 10, 8, 10),
              child: GroundOnPoint(
                color: red,
                line: red,
                radius: 8,
                height: 27,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Center(
                  widthFactor: 1,
                  child: ExactText(
                    'حذف',
                    style: _ui.copyWith(fontSize: 12.5, color: const Color(0xFFFFFFFF), fontWeight: FontWeight.w600),
                    lineHeight: 19,
                    hug: true,
                    onPoint: true,
                    oneLine: true,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// A card's line of small words alone (a `small` in the card's line of 15): its letters stand on the line's
  /// baseline, a point lower than a line of their own size would put them.
  @override
  Widget _smallLine(String words) => Transform.translate(
    offset: const Offset(0, 1),
    child: ExactText(words, style: _ui.copyWith(fontSize: 12.5), lineHeight: 22),
  );

  /// The parts of the activity's tabs, 10 apart (the window's body is a column with gaps of 10).
  static List<Widget> _gapped(List<Widget> parts) => [
    for (final (i, p) in parts.indexed) ...[if (i > 0) const SizedBox(height: 10), p],
  ];

  @override
  Widget _empty(String words) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
    child: Text(words, style: _ui.copyWith(fontSize: 14, color: c.muted, height: 1.5)),
  );
}

/// A note's colour on its row: the browser's 5-point start border of a button whose corners are rounded 8, so the
/// colour is a bracket, thick in the middle and thinning to nothing round the corners.
class _Edge extends CustomPainter {
  const _Edge(this.colour, this.dir);
  final Color colour;
  final TextDirection dir;

  @override
  void paint(Canvas canvas, Size size) {
    final outer = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(8));
    const thin = Radius.elliptical(3, 8), round = Radius.circular(8);
    final rtl = dir == TextDirection.rtl;
    final inner = RRect.fromLTRBAndCorners(
      rtl ? 0 : 5,
      0,
      rtl ? size.width - 5 : size.width,
      size.height,
      topLeft: rtl ? round : thin,
      bottomLeft: rtl ? round : thin,
      topRight: rtl ? thin : round,
      bottomRight: rtl ? thin : round,
    );
    canvas.drawDRRect(outer, inner, Paint()..color = colour);
  }

  @override
  bool shouldRepaint(_Edge old) => old.colour != colour || old.dir != dir;
}

/// With no plan, reading, review and memorising carry on from their ayah marks (the web app's RESUME_MARK; Ahmad,
/// Dec 2026: one way to carry on for each activity): the mark's kind and the button's words.
const resumeMarkNames = {'read': ('read', 'أكمل التلاوة'), 'rev': ('rev', 'أكمل المراجعة'), 'mem': ('hifz', 'أكمل الحفظ')};

/// The mark that [kind] carries on from, when no plan of that kind stands (the web app's resumeMark).
Map<String, dynamic>? resumeMark(Mine mine, String kind) {
  final r = resumeMarkNames[kind];
  return r == null || mine.planOf(kind) != null ? null : mine.marks[r.$1];
}

/// The notes in the order of the mushaf (the web app's sortedNotes).
List<String> sortedNotes(Map<String, Map<String, dynamic>> notes) {
  List<num> ord(String k) {
    final v = notes[k]!, a = k.split(':');
    return [
      (v['surah'] as num?) ?? (a.length > 1 && a[0] != 'page' ? num.tryParse(a[1]) ?? 0 : 0),
      a[0] == 'surah' ? 0 : num.tryParse(a.length > 2 ? a[2] : '') ?? 0,
      a[0] == 'page' ? (v['page'] as num?) ?? 0 : 0,
      num.tryParse(a.length > 3 ? a[3] : '') ?? 0,
    ];
  }

  return notes.keys.toList()..sort((x, y) {
    final a = ord(x), b = ord(y);
    for (var i = 0; i < 4; i++) {
      if (a[i] != b[i]) return a[i].compareTo(b[i]);
    }
    return 0;
  });
}

/// «الصفحة ٣», «سورة البقرة», «سورة البقرة · الآية ٧ · «ختم»» (the web app's noteWhere).
String noteWhere(Meta meta, String k, Map<String, dynamic> v) {
  final a = k.split(':');
  return switch (a[0]) {
    'page' => 'الصفحة ${ar(v['page'] ?? a[1])}',
    'surah' => meta.surahName(int.tryParse(a[1]) ?? 1),
    _ => '${meta.surahName(int.parse(a[1]))} · الآية ${ar(a[2])}${a[0] == 'word' ? ' · «${v['text'] ?? ''}»' : ''}',
  };
}

extension on List<Widget> {
  List<Widget> ifEmpty(Widget instead) => isEmpty ? [instead] : this;
}

/// The window's height: as high as 84 in the hundred of the screen, 780 at most, whatever its tab (Ahmad, 8 Dec 2026).
double spaceHeight(double screen) => math.min(screen * .84, 780);
