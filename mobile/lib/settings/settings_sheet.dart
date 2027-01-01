// The settings window: a control centre, as the web app's (#settings, setCompact and paintSettings in
// public/index.html). Each setting is a row of one height with its name and its control only: a switch that the whole
// row turns on or off and that says «مفعّل» or «موقوف» in a word, or a choice that shows what is chosen and opens its
// choices under it. A setting's explanation waits behind «i» beside its name.
//
// Every value is kept under the web app's own key, with the web app's own default, so a backup file means the same in
// both. What a setting changes on the page is built with its part of the app: this window keeps the reader's choice.
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../audio/kept.dart';
import '../audio/recitations.dart';
import '../audio/reciter_list.dart';
import '../data/content.dart';
import '../data/dates.dart';
import '../data/meta.dart';
import '../data/mine.dart';
import '../data/offline.dart';
import '../data/place.dart' show Level;
import '../data/projects.dart';
import '../data/store.dart';
import '../data/update.dart';
import '../data/tajweed.dart';
import '../mushaf/page_painter.dart' show PagePainter;
import '../mushaf/tafsir_view.dart' show tvAll, tvName, tvProj, tvSetOf, tvChoose;
import '../recite/tasmee.dart' show tsVoiceWait;
import '../sheet/note_card.dart' show noteDates, noteText;
import '../sheet/tajweed_card.dart' show TjSample;
import '../space/space_window.dart' show fmtTime, noteWhere, sortedNotes;
import '../sync/drive.dart';
import '../sync/files.dart';
import '../sync/quran_id.dart';
import 'bar_tab.dart';
import 'contact_form.dart';
import '../mushaf/page_data.dart' show MNode;
import '../mushaf/page_source.dart';
import '../ui/dot.dart';
import '../ui/icons.dart';
import '../ui/ornament.dart';
import '../ui/themes.dart';
import '../ui/colors.dart';
import '../ui/exact_text.dart';
import '../ui/news_window.dart';
import '../ui/on_point.dart';
import '../ui/window.dart';
import 'mark_samples.dart';

part 'content_tab.dart';
part 'marks_card.dart';
part 'tajweed_rules.dart';

/// The pages of the settings: each a tab, but for [bar], which is opened from [look] and goes back to it.
enum SettingsTab { mushaf, bar, look, recite, content, mine, news, contact }

const settingsTabNames = {
  SettingsTab.mushaf: 'عرض المصحف',
  SettingsTab.bar: 'إعدادات الشريط العلوي',
  SettingsTab.look: 'المظهر والتلوين',
  SettingsTab.recite: 'التسميع والتلاوة',
  SettingsTab.content: 'المحتوى',
  SettingsTab.mine: 'بياناتي',
  SettingsTab.news: 'جديد التطبيق',
  SettingsTab.contact: 'تواصل معنا',
};

/// One choice of a setting: the value kept, and its name.
class _Choice {
  const _Choice(this.value, this.name);
  final String value, name;
}

class SettingsSheet extends StatefulWidget {
  const SettingsSheet({
    super.key,
    required this.store,
    required this.content,
    required this.colors,
    required this.tab,
    this.rules = 0,
    required this.onTab,
    required this.theme,
    required this.onTheme,
    required this.onChanged,
    required this.onToast,
    this.onTool,
    this.onShare,
    required this.onClose,
    required this.mine,
    required this.meta,
    required this.onJump,
    required this.onNote,
    this.onShareItem,
    this.onHelp,
    this.onTour,
    this.files,
    this.qid,
    this.drive,
    this.onRestored,
    this.web,
    this.page = 1,
    this.pages,
    this.openLink,
    this.version,
    this.onAbout,
    this.onShareApp,
    this.update,
    this.onUpdate,
    this.projects,
    this.offline,
    this.kept,
    this.recitations,
    this.onReciters,
  });
  final Store store;

  /// «المحتوى»: the services offered (none: the section waits), and what is kept for use without a connection.
  final Projects? projects;
  final Offline? offline;

  /// «التلاوات» of «دون اتصال»: what keeps recitations on the phone, the reciters to choose from, and what opens
  /// their list (none of the first two: that part is not shown).
  final KeptRecitations? kept;
  final Recitations? recitations;
  final void Function(List<Reciter> list, String chosen, String Function(Reciter r) timed, ValueChanged<String> onPick)? onReciters;

  /// «تواصل معنا»: the way to the project's server (none: the section waits), the page open (said with a fault), and
  /// what opens a page of the site in the browser.
  final http.Client? web;

  /// The mushaf's pages, for the small picture of «مفتاح الصفحة التالية».
  final PageSource? pages;
  final int page;
  final void Function(Uri)? openLink;

  /// The app's number, said under «حول التطبيق» at the head of «جديد التطبيق».
  final String? version;

  /// Opens «حول التطبيق»: the sources and how the app is built.
  final VoidCallback? onAbout;

  /// «شارك التطبيق», at the head of every section (Ahmad, 1 Jan 2027).
  final VoidCallback? onShareApp;

  /// A newer app in the store, and what opens its page there.
  final AppUpdate? update;
  final VoidCallback? onUpdate;

  /// Where a backup file is saved and read from (none: those buttons wait).
  final Files? files;

  /// The reader's Quran.com account, and the copy in Google Drive (none: their parts wait).
  final QuranId? qid;
  final DriveSync? drive;

  /// A backup brought back settings: the app starts again with them (the web app reloads).
  final VoidCallback? onRestored;

  /// What the reader keeps (marks and notes, the name), listed in «بياناتي».
  final Mine mine;
  final Meta meta;

  /// «؟»: the round of the section shown.
  final VoidCallback? onHelp;

  /// «تلميحات التطبيق» (0) and «تلميحات التسميع» (1): their rounds shown again; «جديد التطبيق» (2), its section;
  /// «جولة الترحيب» (3), the welcome round from its start.
  final ValueChanged<int>? onTour;

  /// «فتح» on a mark: the settings close and the page (and the ayah, when there is one) is shown.
  final void Function(int page, String? ayah) onJump;

  /// «فتح» on a note: its place's window opens on «تعليقاتي».
  final ValueChanged<String> onNote;

  /// «مشاركة» of one of «بياناتي»: a mark's kind ("hifz") or a note's place ("ayah:2:7").
  final ValueChanged<String>? onShareItem;

  /// The site's files (the hukums of tajweed are named there).
  final ContentSource content;
  final MobinColors colors;
  final SettingsTab tab;

  /// Counts the times the hukums coloured were asked for from a place's window: each time, «أحكام التجويد
  /// الملوّنة» is brought to the top of what scrolls.
  final int rules;
  final ValueChanged<SettingsTab> onTab;

  /// «المظهر»: "auto" (the device's own), "light" or "dark".
  final String theme;
  final ValueChanged<String> onTheme;

  /// A setting was changed that the page shows at once (the unit of touch, the book's shade, the screen kept awake).
  final VoidCallback onChanged;
  final ValueChanged<String> onToast;

  /// «افتح» on a tool the reader took off the top bar.
  final ValueChanged<String>? onTool;

  /// «خيارات مشاركة التلاوة»: Quran Lab's own sharing settings (none: that part is not set up).
  /// Opens Quran Lab's own choices of sharing the recitation; gives the words to say under the button (none when it
  /// opened).
  final Future<String> Function()? onShare;
  final VoidCallback onClose;

  /// Said of what waits for its part of the app (a trial's own words: the web app has all of it).
  static const later = 'يأتي في مرحلة قادمة من نسخة التجربة.';
  static const noTour = 'لا تلميحات لهذا القسم بعد.';

  /// What a quick touch on a word may show, in the web app's order.
  static const wordTap = [('word-meanings', 'المعنى'), ('irab-word', 'الإعراب'), ('sarf-word', 'الصرف')];

  @override
  State<SettingsSheet> createState() => SettingsSheetState();
}

class SettingsSheetState extends State<SettingsSheet> with _ContentTab {
  final _info = <String>{}, _picks = <String>{};

  // «أحكام التجويد الملوّنة»: the topics and the kinds left open, and the hukums once read
  final _tjOpen = <String>{};
  Future<TajweedRules>? _tjRules;
  Future<List<TjScheme>>? _tjSchemes;
  final _tabs = ScrollController(), _tabsKey = GlobalKey();
  final _tabKeys = {for (final t in SettingsTab.values) t: GlobalKey()};
  final _closing = <Timer>[];

  @override
  MobinColors get c => widget.colors;
  @override
  Store get store => widget.store;
  @override
  TextStyle get _ui => TextStyle(fontFamily: 'IBM Plex Sans Arabic', color: c.ink);

  bool _on(String key, bool fallback) => store.get(key, fallback ? '1' : '0') == '1';
  void _set(String key, bool on) => store.set(key, on ? '1' : '0');

  /// The words coloured on the page: the reader's choice, or what the older three switches said.
  String get wordMark {
    final v = store.get('wmark', '\u0000');
    if (v != '\u0000') return v;
    return _on('qir', false)
        ? 'qir'
        : _on('mut', false)
        ? 'mut'
        : _on('gharib', true)
        ? 'gharib'
        : '';
  }

  List<String> get wordTap {
    try {
      final a = jsonDecode(store.get('wtap', ''));
      if (a is List) return a.whereType<String>().toList();
    } catch (_) {}
    return ['word-meanings'];
  }

  /// How many of «جديد التطبيق» are shown: back to the last seven whenever the tab is opened.
  int _newsMost = newsFirst;

  @override
  void didUpdateWidget(SettingsSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tab != widget.tab) {
      _newsMost = newsFirst;
      _showTab();
    }
    if (oldWidget.rules != widget.rules) _showRules();
  }

  /// Brings «الأحكام الملوّنة», open, to the top of what scrolls (as far as there is to scroll), once it is laid out
  /// with its list; of a printed mushaf's way, «طريقة التلوين»; and while the page is not coloured by tajweed, the
  /// card of the four kinds.
  final _rulesKey = GlobalKey(), _marksKey = GlobalKey();
  Future<void> _showRules() async {
    try {
      await (_tjRules ??= widget.content.tajweedRules());
    } catch (_) {
      // (shown as it is, without its list)
    }
    if (!mounted) return;
    setState(() {
      if (store.get('tjscheme', '').isEmpty) _picks.add('tjrules');
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final card = (wordMark == 'tj' ? _rulesKey : _marksKey).currentContext;
      if (card != null && mounted) Scrollable.ensureVisible(card);
    });
  }

  @override
  void initState() {
    super.initState();
    widget.qid?.addListener(_synced);
    widget.drive?.addListener(_synced);
  }

  void _synced() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.qid?.removeListener(_synced);
    widget.drive?.removeListener(_synced);
    for (final t in _closing) {
      t.cancel();
    }
    _tabs.dispose();
    _authorFocus.dispose();
    _author.dispose();
    super.dispose();
  }

  /// The tab the page shown belongs to.
  SettingsTab get _tabOf => widget.tab == SettingsTab.bar ? SettingsTab.look : widget.tab;

  /// On a phone the row of sections scrolls: the chosen one is kept in view, 12 points clear of the edge.
  void _showTab() => WidgetsBinding.instance.addPostFrameCallback((_) {
    final tab = _tabKeys[_tabOf]!.currentContext?.findRenderObject(), view = _tabsKey.currentContext?.findRenderObject();
    if (tab is! RenderBox || view is! RenderBox || !_tabs.hasClients) return;
    final left = tab.localToGlobal(Offset.zero, ancestor: view).dx, right = left + tab.size.width;
    final shift = left < 0 ? left - 12 : (right > view.size.width ? right - view.size.width + 12 : 0.0);
    final p = _tabs.position;
    if (shift != 0) _tabs.jumpTo((p.pixels - shift).clamp(p.minScrollExtent, p.maxScrollExtent));
  });

  @override
  void _change(VoidCallback write) {
    write();
    setState(() {});
    widget.onChanged();
  }

  // ---------- the pieces of a row ----------

  /// The small round «i» beside a setting's name: a press shows its explanation under it, and another hides it.
  Widget _i(String id, String name, {double room = 32}) {
    final open = _info.contains(id);
    return Semantics(
      key: ValueKey('i-$id'),
      button: true,
      expanded: open,
      label: 'شرح: $name',
      excludeSemantics: true,
      child: SizedBox(
        width: 22,
        height: room,
        // (a finger's room around the small circle, as far as the row allows)
        child: OverflowBox(
          maxWidth: 42,
          minWidth: 42,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => open ? _info.remove(id) : _info.add(id)),
            child: Center(
              child: Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: open ? c.accent : c.paper,
                  border: Border.all(color: open ? c.accent : c.line),
                ),
                child: CustomPaint(painter: _LetterI(open ? c.panel : c.muted)),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// A setting's name with «i» after it (a long name takes a second line; «i» stays beside it). The name's line is as
  /// high as the «i», which stands about the middle of the small letters: the name is drawn two thirds of a point
  /// higher than the middle of that line.
  Widget _name(String id, String name, {double room = 32, bool said = true}) => Row(
    children: [
      Flexible(
        // (a row that is itself a switch or a choice says its name once, with its state)
        child: ExcludeSemantics(
          excluding: said,
          child: ExactText(name, style: _ui.copyWith(fontSize: 14, fontWeight: FontWeight.w600), lineHeight: 20.3, hug: true, onPoint: true),
        ),
      ),
      const SizedBox(width: 6),
      _i(id, name, room: room),
    ],
  );

  /// The explanation: grey lines under a dashed line.
  Widget _explain(List<String> lines) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () {}, // (a press on the explanation is not a press on the row)
    child: CustomPaint(
      painter: _Dashes(c.line),
      child: Padding(
        padding: const EdgeInsets.only(top: 7),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final l in lines)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: ExactText(l, style: _ui.copyWith(fontSize: 12.5, color: c.muted), lineHeight: 21.25, onPoint: true),
              ),
          ],
        ),
      ),
    ),
  );

  /// The frame every setting stands in: a row at least 52 high, its parts 4 apart.
  Widget _frame({required String id, required bool first, required List<Widget> parts, VoidCallback? onTap}) => GestureDetector(
    key: ValueKey('opt-$id'),
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: _card(
      c,
      minHeight: 52,
      padding: EdgeInsets.fromLTRB(12, first ? 6 : 12, 12, 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (n, p) in parts.indexed) ...[if (n > 0) const SizedBox(height: 4), p],
        ],
      ),
    ),
  );

  /// «مفتاح الصفحة التالية» as it looks: the foot of the page that is open, its number and the word the next one begins with.
  Widget _nextPicture() {
    final last = widget.meta.pages.length, n = widget.page >= last ? last - 1 : widget.page, source = widget.pages;
    return Container(
      key: const ValueKey('nextw-picture'),
      width: 132,
      height: 42,
      decoration: BoxDecoration(
        color: c.paper,
        border: Border(top: BorderSide(color: c.mark, width: 2)),
      ),
      child: Stack(
        children: [
          Positioned(
            left: 60,
            top: 9,
            child: PageNumberFrame(number: n, size: const Size(46, 21), letters: 12, colors: dressed(c)),
          ),
          if (source != null)
            Positioned(
              left: 8,
              top: 0,
              bottom: 0,
              child: Center(
                child: NextWord(source: source, number: n, last: last, colors: c, scale: .66, room: const Size(42, 28)),
              ),
            ),
        ],
      ),
    );
  }

  /// A setting turned on or off: a press anywhere on its row turns it, and the row says which it is in a word.
  Widget _tile(String id, String name, {required bool on, required ValueChanged<bool> onTurn, required List<String> info, bool first = false, Widget? picture}) => Semantics(
    container: true,
    toggled: on,
    label: name,
    child: _frame(
      id: id,
      first: first,
      onTap: () => onTurn(!on),
      parts: [
        Row(
          children: [
            Expanded(
              child: picture == null
                  ? _name(id, name)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _name(id, name),
                        const SizedBox(height: 6),
                        ExcludeSemantics(child: picture),
                        const SizedBox(height: 4),
                      ],
                    ),
            ),
            const SizedBox(width: 10),
            ExcludeSemantics(
              child: SizedBox(
                height: 32,
                child: Row(
                  children: [
                    // (the state is said by a word and a tick, not by the switch's colour alone)
                    SwitchWord(on: on, colors: c, wordKey: ValueKey('st-$id')),
                    const SizedBox(width: 11),
                    _Switch(on: on, colors: c),
                    const SizedBox(width: 4),
                  ],
                ),
              ),
            ),
          ],
        ),
        if (_info.contains(id)) _explain(info),
      ],
    ),
  );

  /// A choice among a few: the row shows what is chosen, and a press opens the choices under it.
  Widget _pick(String id, String name, {required String chosen, required List<_Choice> choices, required ValueChanged<String> onPick, required List<String> info, bool first = false}) {
    final open = _picks.contains(id);
    final now = choices.where((x) => x.value == chosen).firstOrNull?.name ?? '';
    void turn() => setState(() => open ? _picks.remove(id) : _picks.add(id));
    return Semantics(
      container: true,
      button: true,
      expanded: open,
      label: '$name: ${now.isEmpty ? 'اختر' : now}',
      child: _frame(
        id: id,
        first: first,
        onTap: turn,
        parts: [
          LayoutBuilder(
            builder: (context, box) => Row(
              children: [
                Expanded(child: _name(id, name)),
                const SizedBox(width: 10),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: box.maxWidth * .55),
                  child: SizedBox(
                    height: 33,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            now,
                            key: ValueKey('v-$id'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _ui.copyWith(fontSize: 13.5, height: 21 / 13.5, color: c.muted),
                          ),
                        ),
                        const SizedBox(width: 6),
                        AnimatedRotation(
                          turns: open ? -.25 : 0,
                          duration: const Duration(milliseconds: 150),
                          child: Text('›', style: _ui.copyWith(fontSize: 16, height: 1, color: c.muted)),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (open)
            Segments(
              key: ValueKey('seg-$id'),
              colors: c,
              names: [for (final x in choices) x.name],
              pressed: choices.indexWhere((x) => x.value == chosen),
              onPress: (n) {
                onPick(choices[n].value);
                // (the choice is seen pressed for a moment, then the choices fold away)
                _closing.add(
                  Timer(const Duration(milliseconds: 120), () {
                    if (mounted) setState(() => _picks.remove(id));
                  }),
                );
              },
            ),
          if (_info.contains(id)) _explain(info),
        ],
      ),
    );
  }

  /// A setting with a page of its own: a press on its row opens it.
  Widget _way(String id, String name, String what, {required VoidCallback onTap, required List<String> info}) => Semantics(
    container: true,
    button: true,
    label: name,
    child: _frame(
      id: id,
      first: false,
      onTap: onTap,
      parts: [
        Row(
          children: [
            Expanded(child: _name(id, name)),
            const SizedBox(width: 10),
            SizedBox(
              height: 33,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    what,
                    style: _ui.copyWith(fontSize: 13.5, height: 21 / 13.5, color: c.muted),
                  ),
                  const SizedBox(width: 6),
                  ExcludeSemantics(
                    child: Text('›', style: _ui.copyWith(fontSize: 16, height: 1, color: c.muted)),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (_info.contains(id)) _explain(info),
      ],
    ),
  );

  /// A group with its title set in its frame's upper line (the web app's fieldset and legend).
  Widget _group(String id, String title, List<Widget> children) => Stack(
    key: ValueKey('group-$id'),
    children: [
      Positioned.fill(
        top: 9,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border.all(color: c.line),
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Container(
              height: 19,
              margin: const EdgeInsets.symmetric(horizontal: 13),
              padding: const EdgeInsets.symmetric(horizontal: 6),
              color: c.panel,
              child: Text(
                title,
                style: _ui.copyWith(fontSize: 13, height: 19 / 13, fontWeight: FontWeight.w600),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(13, 12, 13, 11),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (n, w) in children.indexed) ...[if (n > 0) const SizedBox(height: 8), w],
              ],
            ),
          ),
        ],
      ),
    ],
  );

  String _shareNote = '';
  Future<void> _share() async {
    setState(() => _shareNote = 'جارٍ الاتصال بـ Quran Lab…');
    final said = await widget.onShare!();
    if (mounted) setState(() => _shareNote = said);
  }

  @override
  Widget _note(String text, {double above = 0, double below = 0, bool bad = false, Key? key}) => Padding(
    key: key,
    padding: EdgeInsets.only(top: above, bottom: below),
    child: ExactText(text, style: _ui.copyWith(fontSize: 12, color: bad ? const Color(0xFFB3261E) : c.muted), lineHeight: 18),
  );

  // ---------- the sections ----------

  static const _hints = 'تعيد عرض جولة التعريف بخدمات التطبيق، أو بأدوات شريط التسميع، أو ما أُضيف إلى التطبيق مؤخرًا.';

  /// «ما يظهر تحت كل آية» (the «آية وتفسير» view): a box to tick for each short service, in columns at least 170 wide.
  Widget _tvRow() {
    final on = tvSetOf(store);
    return _group('tv', 'ما يظهر تحت كل آية', [
      LayoutBuilder(
        builder: (context, box) {
          final cols = ((box.maxWidth + 12) / 182).floor().clamp(1, tvAll.length), w = (box.maxWidth - 12 * (cols - 1)) / cols;
          return Wrap(
            spacing: 12,
            runSpacing: 6,
            children: [
              for (final id in tvAll)
                if (tvProj(widget.projects ?? Projects(const []), id, book: store.gharibBook) case final p?)
                  SizedBox(
                    width: w,
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: _Tick(key: ValueKey('tv-$id'), label: tvName(p), on: on.contains(id), colors: c, size: 14, accent: true, onTurn: (v) => _change(() => tvChoose(store, id, v))),
                    ),
                  ),
            ],
          );
        },
      ),
      _note('لغة المختصر تُختار من قسم «المحتوى». التفاسير الطويلة تبقى في نافذة الآية.', above: 2),
    ]);
  }

  /// «حجم النص» (the flow view): «−», the slider, «+», and the size in hundreds; from 1.2 to 3 by fifths.
  Widget _zoomRow() {
    final z = ((double.tryParse(store.get('zoom', '1.4')) ?? 1.4).clamp(1.2, 3.0) * 5).roundToDouble() / 5;
    void set(double v) => _change(() => store.set('zoom', '${((v.clamp(1.2, 3.0) * 5).roundToDouble() / 5)}'));
    Widget step(String sign, String label, double to, Key key) => Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        key: key,
        behavior: HitTestBehavior.opaque,
        onTap: () => set(to),
        child: Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: c.panel,
            border: Border.all(color: c.line),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(sign, style: _ui.copyWith(fontSize: 22, height: 1)),
        ),
      ),
    );
    return _frame(
      id: 'zoom',
      first: false,
      parts: [
        Row(
          children: [
            Expanded(child: _name('zoom', 'حجم النص')),
            const SizedBox(width: 10),
            step('−', 'تصغير النص', z - .2, const ValueKey('zoom-out')),
            const SizedBox(width: 8),
            Semantics(
              slider: true,
              label: 'حجم النص',
              value: '${ar((z * 100).round())}٪',
              child: _ZoomSlider(value: z, colors: c, onPick: set),
            ),
            const SizedBox(width: 8),
            step('+', 'تكبير النص', z + .2, const ValueKey('zoom-in')),
            const SizedBox(width: 8),
            SizedBox(
              width: 48,
              child: Text(
                '${ar((z * 100).round())}٪',
                key: const ValueKey('zoom-val'),
                textAlign: TextAlign.center,
                style: _ui.copyWith(fontSize: 15, height: 22 / 15, color: c.muted),
              ),
            ),
          ],
        ),
        if (_info.contains('zoom')) _explain(const ['حجم الخط في عرض «تكبير وتصغير النص». الأسطر تتوزّع على عرض الشاشة.']),
      ],
    );
  }

  /// «زخرفة المصحف»: the themes, each with its picture; whether the page's border is shown in the one chosen; and whether the
  /// page's number stands in a frame.
  Widget _ornaments(String view) {
    final chosen = ornTheme(store.get('ornament', '')), key = chosen?.key ?? '', small = _ui.copyWith(fontSize: 14, height: 1.45, fontWeight: FontWeight.w600);
    final wide = MediaQuery.sizeOf(context).width > 700;
    Widget shown(String id, bool on, ValueChanged<bool> turn) => Segments(key: ValueKey('seg-$id'), colors: c, names: const ['إظهار', 'إخفاء'], pressed: on ? 0 : 1, onPress: (n) => _change(() => turn(n == 0)));
    Widget theme(String k, String name, Widget picture) {
      final on = k == key;
      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          label: name,
          excludeSemantics: true,
          child: GestureDetector(
            key: ValueKey('orn-$k'),
            behavior: HitTestBehavior.opaque,
            onTap: on ? null : () => _change(() => store.set('ornament', k)),
            child: Container(
              constraints: const BoxConstraints(minHeight: 88),
              padding: EdgeInsets.fromLTRB(on ? 4 : 6, on ? 7 : 9, on ? 4 : 6, on ? 5 : 7),
              decoration: BoxDecoration(
                color: const Color(0xFFFCFCF8), // (the themes are shown as by day)
                border: Border.all(color: on ? MobinColors.light.accent : c.line, width: on ? 3 : 1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  picture,
                  const SizedBox(height: 7),
                  Text(
                    on ? '✓ $name' : name,
                    textAlign: TextAlign.center,
                    style: _ui.copyWith(fontSize: 12.5, height: 1.3, fontWeight: FontWeight.w600, color: MobinColors.light.ink),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final gold = MobinColors.light.mark, ring = _ring();
    final all = [
      theme(
        '',
        ownThemeName,
        Column(
          children: [
            SizedBox(height: 14, width: double.infinity, child: CustomPaint(painter: OrnamentPainter(gold))),
            const SizedBox(height: 6),
            SizedBox(height: 30, width: 30, child: ring == null ? null : CustomPaint(painter: _RingPainter(ring.$1, ring.$2, gold))),
          ],
        ),
      ),
      for (final t in ornThemes) theme(t.key, t.name, AspectRatio(aspectRatio: 300 / 140, child: Image.asset('assets/ornaments/${t.key}.webp', fit: BoxFit.contain, errorBuilder: (_, _, _) => const SizedBox.shrink()))),
    ];
    return _frame(
      id: 'ornament',
      first: false,
      parts: [
        _name('ornament', 'زخرفة المصحف', said: false),
        if (_info.contains('ornament')) _explain(const ['كل سمة تغيّر رأس الآية وترويسة السورة وعلامات الهامش معًا، بزخرفة مصحف مطبوع في مجمع الملك فهد. ونص المصحف لا يتغيّر.']),
        for (var i = 0; i < all.length; i += 3)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: all.sublist(i, i + 3)),
            ),
          ),
        if (chosen != null) ...[
          const SizedBox(height: 4),
          Text('إطار الصفحة', style: small),
          if (chosen.bordered) shown('ornfr', store.get('ornframe-$key', wide ? '1' : '0') == '1', (v) => store.set('ornframe-$key', v ? '1' : '0')),
          _note(
            !chosen.bordered
                ? 'لا إطار لهذه الطبعة في مصدر الزخارف.'
                : view == 'print'
                ? 'في سمة «${chosen.name}»'
                : 'يظهر في العرض المطابق للمطبوع.',
            below: 2,
          ),
        ],
        const SizedBox(height: 4),
        Text('إطار رقم الصفحة', style: small),
        shown('ornnf', store.get('numframe', '1') != '0', (v) => store.set('numframe', v ? '1' : '0')),
      ],
    );
  }

  /// The ayah's mark of the page that is open, as the mushaf draws it.
  (Rect, Path)? _ring() {
    for (final n in widget.pages?.peek(widget.page)?.root.all ?? const <MNode>[]) {
      if (n['data-kind'] == 'ayah_mark_ornament' && n.path != null && n.box != null) return (n.box!, n.path!);
    }
    return null;
  }

  List<Widget> _mushaf() {
    final view = store.get('view', 'print'), touch = store.get('touch', 'ayah'), byWord = touch == 'word', quick = _on('wtapon', true);
    final shown = wordTap;
    return [
      _pick(
        'mushaf',
        'المصحف',
        first: true,
        chosen: store.get('mushaf', '1439'),
        choices: const [_Choice('1439', 'طبعة ١٤٣٩'), _Choice('1405', 'طبعة ١٤٠٥')],
        // the app starts again in the mushaf chosen, at the page that holds the ayah the reader was at
        onPick: (v) {
          if (v == store.get('mushaf', '1439')) return;
          store.set('mushaf-at', widget.meta.page(widget.page).first);
          store.set('mushaf', v);
          widget.onRestored?.call();
        },
        info: const ['كلاهما مصحف المدينة من مجمع الملك فهد. طبعة ١٤٠٥ القديمة تختلف عن الحالية في رسم الحروف، وفي بداية ٣٦ صفحة من ٦٠٤.'],
      ),
      _ornaments(view),
      _pick(
        'view',
        'طريقة عرض المصحف',
        chosen: view,
        choices: const [_Choice('print', 'مطابق للمطبوع'), _Choice('flow', 'تكبير وتصغير النص'), _Choice('tafsir', 'آية وتفسير')],
        onPick: (v) => _change(() => store.set('view', v)),
        info: [
          view == 'tafsir'
              ? 'صفحة طولية: كل آية برسم المصحف وتحتها ما تختاره من التفاسير المختصرة ومعاني الكلمات. لمس الآية يفتح نافذتها الكاملة.'
              : view == 'flow'
              ? 'تُعرض كلمات الصفحة نفسها برسم المصحف في أسطر أكبر، صفحةً صفحة، وتُمرَّر الصفحة إلى أسفل. أرقام الصفحات كما في المطبوع.'
              : 'كل صفحة كما هي في المصحف المطبوع، سطرًا بسطر.',
        ],
      ),
      if (view == 'flow') _zoomRow(),
      if (view == 'tafsir') _tvRow(),
      if (view == 'print') ...[
        _pick(
          'mode',
          'عرض الصفحات',
          chosen: store.get('mode', 'auto'),
          choices: const [_Choice('auto', 'تلقائي'), _Choice('1', 'صفحة'), _Choice('2', 'صفحتان')],
          onPick: (v) => _change(() => store.set('mode', v)),
          info: const [
            '«تلقائي»: صفحتان متقابلتان إذا اتسعت الشاشة، وصفحة واحدة على الجوال. أو اختر صفحة أو صفحتين دائمًا. والجوال إذا أُدير أفقيًا مع «صفحتان» يعرض الصفحتين وشكل الكتاب كما في الجهاز اللوحي. والجهاز اللوحي يعرض الصفحتين إذا أُدير أفقيًا، وإذا أُمسك طوليًا عرض صفحة واحدة تملأ الشاشة.',
          ],
        ),
        _tile(
          'book',
          'شكل الكتاب',
          on: _on('book', false),
          onTurn: (v) => _change(() => _set('book', v)),
          info: const [
            'الصفحة تغمق نحو الكعب كالكتاب المفتوح، والصفحة الواحدة ورقة داخل حدّ تظهر عند طرفها حافة الأوراق. وعلى الحاسب والجهاز اللوحي تتصل الصفحتان بخط واحد، والتقليب باللمس أو بالأسهم كتقليب ورقة حقيقية.',
          ],
        ),
        // (Ahmad, 28 Dec 2026: «واجعل خيار التقليب بالطي أحد الخيارات في طريقة محاكاة الكتاب»)
        if (_on('book', false))
          _pick(
            'bookturn',
            'التقليب في شكل الكتاب',
            chosen: store.get('bookturn', 'fold'),
            choices: const [_Choice('fold', 'طيّ الورقة'), _Choice('slide', 'انزلاق')],
            onPick: (v) => _change(() => store.set('bookturn', v)),
            info: const ['«طيّ الورقة»: تنطوي الورقة تحت إصبعك وتظهر الصفحة التالية على ظهرها، كتقليب ورقة حقيقية. «انزلاق»: تتحرك الصفحات جانبًا دون طيّ.'],
          ),
      ],
      if (view != 'tafsir')
        _tile(
          'nextw',
          'مفتاح الصفحة التالية',
          on: _on('nextw', false),
          onTurn: (v) => _change(() => _set('nextw', v)),
          info: const ['أول كلمة من الصفحة التالية (أو كلمتان إن كانت الأولى قصيرة)، كما هي في المصحف، تظهر في الزاوية اليسرى أسفل الصفحة، لتصل آخر الصفحة بما بعدها قبل أن تقلّبها.'],
          picture: _nextPicture(),
        ),
      _pick(
        'dock',
        'محتوى الآية حين تظهر صفحتان',
        chosen: store.get('dock', 'side'),
        choices: const [_Choice('side', 'صفحة وصفحة'), _Choice('pop', 'نافذة منبثقة')],
        onPick: (v) => _change(() => store.set('dock', v)),
        info: const ['«صفحة وصفحة» على الحاسب والجهاز اللوحي: إذا ضغطت آية في الصفحة اليمنى ظهر محتواها مكان اليسرى، وإذا ضغطتها في اليسرى ظهر مكان اليمنى، وتبقى الصفحة التي تقرأ فيها ظاهرة.'],
      ),
      _pick(
        'touch',
        'التفاعل مع النص القرآني',
        chosen: touch,
        choices: const [_Choice('ayah', 'بالآية'), _Choice('word', 'بالكلمة')],
        onPick: (v) => _change(() => store.set('touch', v)),
        info: [
          byWord
              ? 'لمس الكلمة يفتح ما يخصها، ولمس رأس الآية يفتح ما يخص الآية. ونقرتان سريعتان على رأس الآية تضعان عليها علامة القراءة، فيتلوّن من داخله.'
              : 'لمس أي موضع في الآية يفتح ما يخصها كلها، ومعاني كلماتها تظهر مجتمعة في تبويب داخل نافذة الآية. ونقرتان سريعتان على الآية تضعان عليها علامة القراءة، فيتلوّن رأسها من داخله.',
        ],
      ),
      if (byWord)
        _tile(
          'wtapon',
          'محتوى الكلمة باللمسة السريعة',
          on: quick,
          onTurn: (v) => _change(() => _set('wtapon', v)),
          info: const ['لمسة سريعة على الكلمة تُظهر نافذة صغيرة بما تختاره أدناه من محتواها، والضغط المطوّل يفتح نافذة الكلمة كاملة.'],
        ),
      if (byWord && quick)
        _group('wtap', 'اللمسة السريعة على الكلمة تُظهر', [
          Wrap(
            children: [
              for (final (id, label) in SettingsSheet.wordTap)
                _Tick(
                  key: ValueKey('wtap-$id'),
                  label: label,
                  on: shown.contains(id),
                  colors: c,
                  onTurn: (v) => _change(() {
                    final next = [
                      for (final (k, _) in SettingsSheet.wordTap)
                        if (k == id ? v : shown.contains(k)) k,
                    ];
                    store.set('wtap', jsonEncode(next));
                  }),
                ),
            ],
          ),
          _note('نافذة صغيرة على قدر محتواها. والكلمة الملوّنة بالقراءات تُظهر القراءات، والملوّنة بالغريب تُظهر المعنى وتحته الغريب. والضغط المطوّل يفتح نافذة الكلمة كاملة.', above: 2),
        ]),
      _tile(
        'awake',
        'إبقاء الشاشة مضاءة',
        on: _on('awake', true),
        onTurn: (v) => _change(() => _set('awake', v)),
        info: const ['لا تنطفئ الشاشة ما دام التطبيق ظاهرًا أمامك. قد يزيد استهلاك البطارية.'],
      ),
      _frame(
        id: 'hints',
        first: false,
        parts: [
          _name('hints', 'التلميحات', room: 22, said: false),
          Segments(
            colors: c,
            names: const ['تلميحات التطبيق', 'تلميحات التسميع', 'جديد التطبيق', 'جولة الترحيب'],
            pressed: -1,
            rounded: true,
            onPress: (n) => widget.onTour != null ? widget.onTour!(n) : widget.onToast(SettingsSheet.later),
          ),
          if (_info.contains('hints')) _explain(const [_hints]),
        ],
      ),
    ];
  }

  /// The service whose words the chosen colouring marks (the readings, the rare words), if it is one that can be
  /// switched off (the web app's wmarkService()).
  Project? _markService(String mark) {
    final all = widget.projects;
    if (all == null) return null;
    if (mark == 'gharib') return all.gharib(store.gharibBook);
    if (mark == 'qir') return all.all.where((p) => p.qiraat).firstOrNull;
    return null;
  }

  /// One kind of colouring turned on (the one before it stops), or the one that works turned off.
  void _turnMark(String kind, bool on) => _change(() {
    store.set('wmark', on ? kind : '');
    // choosing a kind of word to colour is wanting its service: one switched off in «المحتوى» is switched on again
    // (the readings were chosen here while their service was off, and neither their colour nor their text showed)
    final sp = on ? _markService(kind) : null, h = _hidden;
    if (sp != null && h.contains(sp.id)) {
      h.removeAll([
        for (final p in sp.marksWords ? widget.projects!.gharibBooks : [sp]) p.id,
      ]);
      store.set('hidden', jsonEncode([...h]));
    }
  });

  /// «الكتاب»: to the books of the ghareeb in «المحتوى» ← «اللغة».
  @override
  final _booksKey = GlobalKey();
  void _toBooks() {
    setState(() => _cxOpen = 'lugha');
    widget.onTab(SettingsTab.content);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final at = _booksKey.currentContext;
      if (at != null && mounted) Scrollable.ensureVisible(at);
    });
  }

  /// What the kind that works shows under its switch: the ghareeb its book, tajweed its ways and its hukums.
  List<Widget> _markOwn(String mark) {
    if (mark == 'gharib') {
      final book = _markService(mark);
      return [if (book != null) _BookRow(name: book.bookName, colors: c, onTap: _toBooks)];
    }
    if (mark != 'tj') return const [];
    final scheme = store.get('tjscheme', '');
    void turn(String id) => setState(() => _picks.contains(id) ? _picks.remove(id) : _picks.add(id));
    return [
      FutureBuilder<List<TjScheme>>(
        future: _tjSchemes ??= widget.content.tajweedSchemes(),
        builder: (context, schemes) {
          // (not read: asked for again the next time the settings are painted)
          if (schemes.hasError) _tjSchemes = null;
          return _TajweedScheme(
            key: scheme.isEmpty ? null : _rulesKey,
            schemes: schemes,
            colors: c,
            chosen: scheme,
            title: _name('tjscheme', 'طريقة التلوين', room: 32),
            info: _info.contains('tjscheme') ? _TajweedScheme.explanation : null,
            open: _picks.contains('tjscheme'),
            onOpen: () => turn('tjscheme'),
            onChosen: (id) {
              _picks.remove('tjscheme');
              _change(() => store.set('tjscheme', id));
            },
            off: schemes.data?.where((x) => x.id == scheme).firstOrNull?.off(store.get('tjsoff', '{}')) ?? const {},
            onOff: (off) {
              final sc = schemes.data?.where((x) => x.id == scheme).firstOrNull;
              if (sc != null) _change(() => store.set('tjsoff', sc.withOff(store.get('tjsoff', '{}'), off)));
            },
          );
        },
      ),
      // (a printed mushaf's way colours what that mushaf colours: the hukums are chosen only for the app's own colours)
      if (scheme.isEmpty)
        FutureBuilder<TajweedRules>(
          key: _rulesKey,
          future: _tjRules ??= widget.content.tajweedRules(),
          builder: (context, rules) {
            // (not read: asked for again the next time the settings are painted)
            if (rules.hasError) _tjRules = null;
            return _TajweedRules(
              rules: rules,
              colors: c,
              chosen: rules.data?.chosen(store.get('tjrules', 'null')) ?? const {},
              openTopics: {
                for (final k in _tjOpen)
                  if (k.startsWith('t:')) k.substring(2),
              },
              openKinds: {
                for (final k in _tjOpen)
                  if (k.startsWith('c:')) k.substring(2),
              },
              title: _name('tjrules', 'الأحكام الملوّنة', room: 32),
              info: _info.contains('tjrules') ? _TajweedRules.explanation : null,
              open: _picks.contains('tjrules'),
              onFold: () => turn('tjrules'),
              onChosen: (now) => _change(() => store.set('tjrules', TajweedRules.keep(now))),
              onOpen: (k) => setState(() => _tjOpen.contains(k) ? _tjOpen.remove(k) : _tjOpen.add(k)),
            );
          },
        ),
    ];
  }

  List<Widget> _look() {
    // (a kind whose service was switched off in «المحتوى» marks nothing: its switch says so, and turning it on brings the
    // service back)
    final sp = _markService(wordMark), mark = sp != null && _hidden.contains(sp.id) ? '' : wordMark;
    return [
      _pick(
        'theme',
        'المظهر',
        first: true,
        chosen: widget.theme,
        choices: const [_Choice('auto', 'تلقائي'), _Choice('light', 'نهاري'), _Choice('dark', 'ليلي')],
        onPick: (v) {
          widget.onTheme(v);
          setState(() {});
        },
        info: const ['«تلقائي» يتبع إعداد جهازك: ليلي إذا كان جهازك على الوضع الداكن، ونهاري إذا لم يكن.'],
      ),
      // (the top bar's own page opens from here, no longer a tab: Ahmad, 28 Dec 2026)
      _way(
        'bar',
        settingsTabNames[SettingsTab.bar]!,
        'اختيار الأزرار',
        onTap: () => widget.onTab(SettingsTab.bar),
        info: const ['تختار الأزرار التي تظهر في الشريط العلوي وترتيبها، وتعيد الشريط إلى أصله. وفيها صورة تبيّن الدخول إلى ملء الشاشة والخروج منه.'],
      ),
      _frame(
        id: 'statbar',
        first: false,
        parts: [
          Text('شريط الحالة في ملء الشاشة', style: _ui.copyWith(fontSize: 14, height: 1.45, fontWeight: FontWeight.w600)),
          Segments(
            key: const ValueKey('seg-statbar'),
            colors: c,
            names: const ['إظهار شريط الحالة', 'إخفاء شريط الحالة'],
            pressed: store.get('statbar', 'show') == 'hide' ? 1 : 0,
            onPress: (n) => _change(() => store.set('statbar', n == 1 ? 'hide' : 'show')),
          ),
          _note('عند إخفائه تظهر الساعة بين اسم السورة ورقم الجزء.', below: 2),
        ],
      ),
      KeyedSubtree(
        key: _marksKey,
        child: _MarksCard(key: const ValueKey('opt-wmark'), on: mark, colors: c, onTurn: _turnMark, under: _markOwn(mark)),
      ),
      _tile(
        'waqf',
        'مرشد',
        on: _on('waqf', false),
        onTurn: (v) => _change(() => _set('waqf', v)),
        info: const [
          'مرشد الوقف والابتداء بناءً على وقوف المصحف المعلّم للشيخ محمود خليل الحصري رحمه الله.',
          'تأخذ كل جملة لونًا، فاقرأ حتى ينتهي اللون. وحيث يغمق اللون فذلك موضع إعادة: تقف على آخر الكلمات الغامقة، ثم تعود إلى أولها وتكمل حتى ينتهي اللون. وفي التسميع تبقى كلمتك تُظلَّل فوقها بصوتك. ويختفي ما دمت تستمع إلى تلاوة، ويبقى إذا كنت تقرأ بعينك أو تسمّع للتطبيق. إرشاد من تلاوته، لا حكم.',
        ],
      ),
      _tile(
        'topics',
        'التفصيل الموضوعي',
        on: _on('topics', false),
        onTurn: (v) => _change(() {
          _set('topics', v);
          if (v && wordMark.isNotEmpty) store.set('wmark', ''); // subject shading takes the page: word marking steps aside
        }),
        info: const [
          'يقسّم كل سورة إلى مقاطع بحسب موضوعها: كل مقطع يُظلَّل بلون يتناوب مع الذي بعده، وقبل أول كلمة فيه خط صغير. وإذا شغّلت «مرشد» معه صار المقطع خطًّا ملوّنًا تحت كلماته، ليبقى تظليل المرشد ظاهرًا. وعناوين المقاطع في محتوى الصفحة (اضغط رقم الصفحة).',
        ],
      ),
      _pick(
        'tpi',
        'وضوح ألوان التفصيل الموضوعي',
        chosen: store.get('tpi', '2'),
        choices: const [_Choice('1', 'هادئ'), _Choice('2', 'واضح'), _Choice('3', 'قوي')],
        onPick: (v) => _change(() => store.set('tpi', v)),
        info: const ['درجة وضوح ألوان التفصيل الموضوعي في الصفحة: هادئ أو واضح أو قوي.'],
      ),
      _tile(
        'ayat',
        'تمييز الآيات في التفاسير',
        on: _on('ayat', true),
        onTurn: (v) => _change(() => _set('ayat', v)),
        info: const ['الآيات المقتبسة داخل نصوص التفاسير وغيرها من المحتوى تُميَّز عن بقية الكلام.'],
      ),
      _tile(
        'nhl',
        'تمييز ما علّقت عليه',
        on: _on('nhl', true),
        onTurn: (v) => _change(() => _set('nhl', v)),
        info: const ['الآية أو الكلمة تُظلَّل، والسورة يُظلَّل اسمها في مطلعها، والصفحة يُظلَّل رقمها. واللون تختاره مع كل تعليق أو لكل وسم.'],
      ),
    ];
  }

  /// «القارئ المفضل»: the reciter every opening of the app begins with, chosen from the list of reciters.
  Widget _favourite() {
    if (!_recRead) scheduleMicrotask(_recLoad);
    const none = Reciter(id: '', name: 'آخر قارئ استمعت إليه', timed: false);
    final fav = store.get('favrec', ''), list = _recList;
    String timed(Reciter r) => r.id.isEmpty ? '' : _recTimed(r);
    final now = fav.isEmpty ? none : list?.where((r) => r.id == fav).firstOrNull ?? (list == null ? null : none);
    return _frame(
      id: 'favrec',
      first: false,
      parts: [
        _name('favrec', 'القارئ المفضل'),
        ReciterButton(
          key: const ValueKey('set-favrec'),
          reciter: now,
          timed: now == null ? '' : timed(now),
          colors: c,
          onTap: () {
            if (list != null) widget.onReciters?.call([none, ...list], now!.id, timed, (id) => _change(() => store.set('favrec', id)));
          },
        ),
        if (list == null && _recNoList) _note('تعذّر جلب قائمة القرّاء. تحقق من الاتصال ثم أعد فتح الإعدادات.', key: const ValueKey('favrec-note')),
        if (_info.contains('favrec'))
          _explain(const [
            'يبدأ به التطبيق كلما فتحته: في الاستماع والحفظ وتلقين «فاتح» بالصوت. وإن اخترت قارئًا آخر أثناء الاستماع بقي معك حتى تغلق التطبيق، ثم يعود المفضل. وإن لم تختر مفضلًا بدأ بآخر قارئ استمعت إليه.',
          ]),
      ],
    );
  }

  List<Widget> _recite() => [
    _note('زر «تسميع» في الشريط العلوي يشغّل اللاقط ويتابع قراءتك في المصحف.', below: 6),
    if (widget.recitations != null) _favourite(),
    _tile(
      'tshide',
      'إخفاء الكلمات حتى تُقرأ',
      on: _on('tshide', true),
      onTurn: (v) => _change(() => _set('tshide', v)),
      info: const ['في التسميع تختفي كلمات الصفحة، وتظهر كل كلمة حين تقرؤها، لتختبر حفظك. وزر العين في شريط التسميع يُظهرها ويخفيها متى شئت.'],
    ),
    _tile(
      'tsmark',
      'إخفاء أرقام الآيات أيضًا',
      on: _on('tsmark', false),
      onTurn: (v) => _change(() => _set('tsmark', v)),
      info: const ['مع إخفاء الكلمات تختفي أرقام الآيات أيضًا، فلا تدلّك على نهاية الآية.'],
    ),
    _tile(
      'tsstrict',
      'التسميع الصارم',
      on: _on('tsstrict', false),
      onTurn: (v) => _change(() {
        _set('tsstrict', v);
        if (v) _set('tshide', true); // (nothing is shown before it is read: the words are hidden)
      }),
      info: const [
        'لا تتقدّم المتابعة حتى تقرأ الكلمة التي أنت عندها: إن تجاوزت كلمة، ولو واحدة، بقي موضعك عندها ولم يظهر ما بعدها، ونبّهك التطبيق لترجع إليها. ولا تظهر كلمة قبل أن تقرأها: الكلمات مخفية، ولا تلقين للكلمة التالية. في التسميع المعتاد تمرّ كلمة أو كلمتان لم يلتقطهما التطبيق، لأن أكثر ذلك أصوات فاتت النموذج؛ أما هنا فقد يقف بك عند كلمة قرأتها ولم يلتقطها جيدًا، فأعدها بوضوح.',
      ],
    ),
    _tile(
      'tshint',
      'تلقين الكلمة التالية',
      on: _on('tshint', true),
      onTurn: (v) => _change(() => _set('tshint', v)),
      info: const ['إذا سكتّ ست ثوانٍ أو خرجت عن موضعك والكلمات مخفية، ظهرت الكلمة التالية لحظة ثم اختفت، كما يلقّن الشيخ. لا يعمل مع التسميع الصارم.'],
    ),
    _tile(
      'tsvoice',
      'تلقين «فاتح» بصوت القارئ',
      on: _on('tsvoice', false),
      onTurn: (v) => _change(() => _set('tsvoice', v)),
      info: const [
        'في «فاتح»: إذا سكت الإمام وسط قراءته أسمعه التطبيق بصوت قارئ الجملة التي تبدأ بالكلمة التالية، وإن سكت في آخر آية فأول جملة من الآية التالية. يعمل والآيات ظاهرة أو مخفية، فينفع المكفوف أيضًا. لا يلقّن بعد تكبيرة حتى يقرأ الإمام، ولا يلقّن الموضع الواحد مرتين، ولا يُحسب صوت القارئ قراءةً للإمام. القارئ هو الذي اخترته للاستماع إن كانت تلاوته مزمّنة بالكلمة، وإلا أول قارئ مزمّن بالكلمة. ويحسن أن تسمعه في سمّاعة أذن.',
      ],
    ),
    // (the silence before it, only while it is on)
    if (_on('tsvoice', false))
      _pick(
        'tsvoicew',
        'السكوت قبل التلقين بالصوت',
        chosen: tsVoiceWait(store),
        choices: const [_Choice('3', '٣ ثوانٍ'), _Choice('5', '٥ ثوانٍ'), _Choice('8', '٨ ثوانٍ')],
        onPick: (v) => _change(() => store.set('tsvoicew', v)),
        info: const ['كم ثانية يسكت الإمام وسط قراءته قبل أن يُسمعه التطبيق الجملة التالية بصوت القارئ.'],
      ),
    _tile(
      'tsfb',
      'مواضع المراجعة بعد كل آية',
      on: _on('tsfb', true),
      onTurn: (v) => _change(() => _set('tsfb', v)),
      info: const ['بعد كل آية تقرؤها كاملة من أولها إلى آخرها مرة واحدة، يشير النموذج الآلي إلى مواضع قد تحتاج مراجعة. إرشاد لا حكم، والمرجع فيه شيخك.'],
    ),
    _tile(
      'tsrec',
      'تسجيل جلساتي على هذا الجهاز',
      on: _on('tsrec', false),
      onTurn: (v) => _change(() => _set('tsrec', v)),
      info: const [
        'يُحفظ تسجيل كل جلسة تسميع أو قراءة بصوتك على هذا الجهاز، فتسمعه أو تنزّله من «الجلسات» في «مساحتي»، وتسجيلات الختمة الصوتية من «الختمة» ← «صوتية» ومن خطتها أيضًا.',
        'التسجيل ملف m4a بجودة ٩٦ كيلوبت في الثانية (نحو ٠٫٧ ميغابايت للدقيقة)؛ وفي المتصفحات التي لا تكتب m4a يُحفظ بصيغة webm أو ogg بالجودة نفسها. ولحفظ التسجيلات في نسختك الاحتياطية على Google Drive فعّل خيارها في قسم «بياناتي».',
      ],
    ),
    _group('share', 'التصدّق بتلاوتي لتحسين نموذج التسميع', [
      _note(
        'تستطيع أن تسمح لـ Quran Lab بأخذ نسخة من تلاوتك لتدريب نموذجها المفتوح. القرار لك وحدك، وتديره مكتبة Quran Lab نفسها: تفعّله أو توقفه، وترى ما شاركته، وتحذفه متى شئت. لا يُرسل شيء قبل موافقتك.',
        above: 2,
      ),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: Semantics(
          button: true,
          child: GestureDetector(
            key: const ValueKey('share-go'),
            onTap: widget.onShare == null ? () => widget.onToast(SettingsSheet.later) : _share,
            child: Container(
              height: 33,
              padding: const EdgeInsets.symmetric(horizontal: 13),
              decoration: BoxDecoration(color: c.accent, borderRadius: BorderRadius.circular(8)),
              child: Center(
                widthFactor: 1,
                child: Text(
                  'خيارات مشاركة التلاوة',
                  style: _ui.copyWith(fontSize: 13, height: 19 / 13, fontWeight: FontWeight.w600, color: c.panel),
                ),
              ),
            ),
          ),
        ),
      ),
      // (where the app says what came of it: empty until then)
      if (_shareNote.isEmpty) const SizedBox(height: 2) else Semantics(liveRegion: true, child: _note(_shareNote, above: 2)),
    ]),
    _note('سجل جلساتك وختمتك في «نشاطي» من الفهرس. وإعدادات التلقين والقرّاء في نافذة «الحفظ».'),
  ];

  /// The sections whose own parts of the app are not built yet say so in a line.
  // ---------- «بياناتي» ----------

  late final _author = TextEditingController(text: widget.mine.author);
  late final _authorFocus = FocusNode()..addListener(_authorLeft);
  String _authorKept = '';

  /// The name is kept when its field is left (the browser's «change»), or by «تم» on the keyboard.
  void _authorLeft() {
    if (_authorFocus.hasFocus) {
      _authorKept = widget.mine.author;
      return;
    }
    final name = _author.text.trim();
    if (name == _authorKept) return;
    widget.mine.author = name;
    _authorKept = name;
    widget.onToast(name.isNotEmpty ? 'حُفظ اسمك: $name' : 'أُزيل الاسم من التعليقات.');
  }

  /// A button of «بياناتي» whose part waits for a later step of the trial: dimmed, and a press says so.
  Widget _soon(String name, {bool main = false, Key? key}) => Semantics(
    key: key,
    button: true,
    label: name,
    hint: SettingsSheet.later,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => widget.onToast(SettingsSheet.later),
      child: Opacity(
        opacity: .45,
        child: PlainButton(name, colors: c, main: main, onTap: null),
      ),
    ),
  );

  /// A small button of the list (27 high), or the red «حذف».
  Widget _small(String name, VoidCallback? onTap, {bool del = false, bool off = false, Key? key, String? label}) => Semantics(
    key: key,
    button: true,
    label: label ?? name,
    hint: off ? SettingsSheet.later : null,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: off ? () => widget.onToast(SettingsSheet.later) : onTap,
      child: Opacity(
        opacity: off ? .45 : 1,
        child: GroundOnPoint(
          color: del ? _red : c.paper,
          line: del ? _red : c.line,
          radius: 8,
          height: 27,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Center(
            widthFactor: 1,
            child: ExactText(
              name,
              style: _ui.copyWith(fontSize: 12.5, color: del ? const Color(0xFFFFFFFF) : c.ink, fontWeight: del ? FontWeight.w600 : FontWeight.w400),
              lineHeight: 19,
              hug: true,
              onPoint: true,
              oneLine: true,
            ),
          ),
        ),
      ),
    ),
  );

  /// The red of «حذف» (the web's #c62828): the word says what it does, the colour only adds to it.
  static const _red = Color(0xFFC62828);

  Future<void> _copy(String text) async {
    try {
      await Clipboard.setData(ClipboardData(text: text));
      widget.onToast('نُسخ النص.');
    } catch (_) {
      widget.onToast('تعذّر النسخ.');
    }
  }

  /// A mark or a note as plain writing (the web app's itemText()).
  Future<String> _itemText(String k) async {
    final mine = widget.mine, meta = widget.meta;
    for (final (kind, _, name) in Mine.markKinds) {
      if (kind != k) continue;
      final m = mine.marks[k]!, a = (m['key'] as String).split(':'), page = (m['page'] as num).toInt();
      var t = '';
      try {
        t = await widget.content.ayahPlain(page, m['key'] as String);
      } catch (_) {}
      return 'علامة $name: ${meta.surahName(int.parse(a[0]))} · الآية ${a[1]} · الصفحة $page${t.isEmpty ? '' : '\n﴿$t﴾'}\nوُضعت ${fmtDate(((m['t'] as num?) ?? 0).toInt())}';
    }
    final v = mine.notes[k]!, a = k.split(':');
    var ayah = '';
    if ((a[0] == 'ayah' || a[0] == 'word') && v['page'] is num) {
      try {
        ayah = await widget.content.ayahPlain((v['page'] as num).toInt(), '${a[1]}:${a[2]}');
      } catch (_) {}
    }
    return noteText(k, v, ayah: ayah, surahName: meta.surahName, author: mine.author);
  }

  /// «نسخ الكل»: every mark and note (the web app's allText()).
  Future<String> _allText() async {
    final out = ['علاماتي وتعليقاتي · تطبيق مبين للقرآن الكريم', 'صُدّرت ${fmtDate(DateTime.now().millisecondsSinceEpoch)}', ''];
    for (final (kind, _, _) in Mine.markKinds) {
      if (widget.mine.marks.containsKey(kind)) out.addAll([await _itemText(kind), '']);
    }
    for (final k in sortedNotes(widget.mine.notes)) {
      out.addAll(['────────', await _itemText(k), '']);
    }
    return out.join('\n');
  }

  /// «حذف» of a note in the list: asked first, as on the web, then taken away everywhere.
  Future<void> _delete(String k) async {
    final where = noteWhere(widget.meta, k, widget.mine.notes[k]!);
    if (!await askYesNo(context, c, 'حذف تعليقك على $where؟', 'حذف')) return;
    widget.mine.setNote(k, null);
    setState(() {});
    widget.onChanged();
    widget.onToast('حُذف التعليق.');
  }

  /// «حذف» of a mark in the list, asked first, too (Ahmad, 24 Dec 2026).
  Future<void> _deleteMark(String kind, String title) async {
    if (!await askYesNo(context, c, 'حذف $title؟', 'حذف')) return;
    widget.mine.setMark(kind);
    if (mounted) setState(() {});
    widget.onChanged();
    widget.onToast('حُذفت $title.');
  }

  /// A row of the list: its sign, its name in the naskh, a line of what and when, the note's own words, and its buttons.
  Widget _mineRow({required String key, required Widget badge, required String title, required String sub, String text = '', required List<Widget> acts, Widget? del, required bool first}) =>
      Container(
        key: ValueKey('mine-$key'),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          border: first ? null : Border(top: BorderSide(color: c.line)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            badge,
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ExactText(
                    title,
                    style: TextStyle(fontFamily: 'Amiri', fontSize: 17, fontWeight: FontWeight.w700, color: c.ink),
                    lineHeight: 30,
                  ),
                  ExactText(sub, style: _ui.copyWith(fontSize: 12, color: c.muted), lineHeight: 18),
                  if (text.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    ExactText(
                      text.length > 140 ? '${text.substring(0, 140)}…' : text,
                      style: TextStyle(fontFamily: 'Amiri', fontSize: 15.5, color: c.ink),
                      lineHeight: 27.9,
                    ),
                  ],
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(child: Wrap(spacing: 6, runSpacing: 6, children: acts)),
                      ?del,
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _flag(String kind, String letter) => Padding(
    padding: const EdgeInsets.only(top: 3),
    child: Container(
      constraints: const BoxConstraints(minWidth: 17),
      height: 17,
      padding: const EdgeInsets.symmetric(horizontal: 3),
      decoration: BoxDecoration(
        color: kind == 'page' ? const Color(0xFFC0392B) : PagePainter.markColours[kind]!,
        borderRadius: const BorderRadius.only(topLeft: Radius.circular(9), topRight: Radius.circular(9), bottomRight: Radius.circular(9)),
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

  // ---------- «بياناتي»: the copies elsewhere ----------

  String _mineNote = '';
  void _sayMine(String t) {
    if (mounted) setState(() => _mineNote = t);
  }

  String get _today => DateTime.now().toIso8601String().substring(0, 10);

  /// «حفظ نسخة احتياطية»: the whole of what the reader made, in a file where they choose (backupSave).
  Future<void> _backupSave() async {
    final text = const JsonEncoder.withIndent(' ').convert(widget.mine.exportObj());
    if (await widget.files!.save('mobin.app-backup-$_today.json', utf8.encode(text), 'application/json')) _sayMine('نُزّلت النسخة الاحتياطية.');
  }

  /// «استرجاع من ملف»: a backup of this app taken in, the newer of each item winning (backupLoad).
  Future<void> _backupLoad() async {
    final bytes = await widget.files!.pick();
    if (bytes == null) return;
    try {
      final d = jsonDecode(utf8.decode(bytes));
      if (d is! Map<String, dynamic> || d['app'] != 'iqra-quran-app') throw const FormatException('shape');
      final got = widget.mine.merge(d, fromFile: true);
      widget.mine.savedFrom();
      widget.mine.listeners.toList().forEach((f) => f());
      var said = got.n > 0 ? 'استُرجع ${ar(got.n)} عنصرًا من الملف.' : 'الملف لا يحوي شيئًا أحدث مما على هذا الجهاز.';
      if (got.prefs > 0) said += ' استُرجعت الإعدادات، ويُعاد فتح التطبيق الآن لتظهر.';
      _sayMine(said);
      widget.onChanged();
      if (got.prefs > 0) _closing.add(Timer(const Duration(milliseconds: 1800), () => widget.onRestored?.call()));
    } catch (_) {
      _sayMine('تعذّرت قراءة الملف. اختر ملف نسخة احتياطية من هذا التطبيق.');
    }
  }

  /// «تصدير نصي»: every mark and note as text, in a file.
  Future<void> _textSave() async {
    if (await widget.files!.save('mobin.app-notes-$_today.txt', utf8.encode(await _allText()), 'text/plain')) _sayMine('نُزّل الملف النصي.');
  }

  /// A row of buttons as the web app's .acts (6 apart, wrapping).
  Widget _acts(List<Widget> children) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: Wrap(spacing: 6, runSpacing: 6, children: children),
  );

  Widget _whoLine(String lead, String who, Key key) => Padding(
    key: key,
    padding: const EdgeInsets.only(top: 2),
    child: ExactText('$lead\u2068$who\u2069', style: _ui.copyWith(fontSize: 12, color: c.muted), lineHeight: 18),
  );

  List<Widget> _driveParts() {
    final d = widget.drive;
    if (d == null) {
      return [
        _note('غير مربوط. بياناتك على هذا الجهاز فقط.', above: 2),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: _soon('ربط Google Drive', main: true, key: const ValueKey('dr-link')),
        ),
      ];
    }
    final linked = d.linked, at = d.syncedAt;
    final status = d.message.isNotEmpty && (d.busy || d.bad || linked)
        ? d.message
        : linked
        ? (at > 0 ? 'آخر مزامنة: ${fmtDate(at)}' : 'مربوط.')
        : 'غير مربوط. بياناتك على هذا الجهاز فقط.';
    return [
      _note(status, above: 2, bad: d.bad, key: const ValueKey('dr-status')),
      if (d.who.isNotEmpty) _whoLine('عن طريق الحساب: ', d.who, const ValueKey('dr-who')),
      _acts([
        if (!linked) PlainButton('ربط Google Drive', key: const ValueKey('dr-link'), colors: c, main: true, onTap: () => d.sync(interactive: true)),
        if (linked) PlainButton('مزامنة الآن', key: const ValueKey('dr-sync'), colors: c, main: true, onTap: () => d.sync(interactive: true)),
        if (linked) PlainButton('إلغاء الربط', key: const ValueKey('dr-unlink'), colors: c, onTap: d.unlink),
      ]),
    ];
  }

  List<Widget> _qidParts() {
    final q = widget.qid;
    if (q == null) {
      return [
        _note('غير مربوط.', above: 2),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: _soon('الدخول بحساب Quran.com', main: true, key: const ValueKey('qid-link')),
        ),
      ];
    }
    final on = q.linked, at = q.syncedAt, asks = q.asks;
    final status = q.message.isNotEmpty ? q.message : (on ? (at > 0 ? 'آخر مزامنة مع Quran.com: ${fmtDate(at)}، ${fmtTime(at)}' : 'مربوط.') : 'غير مربوط.');
    return [
      _note(status, above: 2, bad: q.bad, key: const ValueKey('qid-status')),
      if (q.who.isNotEmpty) _whoLine('الحساب: ', q.who, const ValueKey('qid-who')),
      _acts([
        if (!on) PlainButton('الدخول بحساب Quran.com', key: const ValueKey('qid-link'), colors: c, main: true, onTap: q.signIn),
        if (on) PlainButton('مزامنة الآن', key: const ValueKey('qid-sync'), colors: c, main: true, onTap: () => q.sync(interactive: true)),
        if (on) PlainButton('الخروج من الحساب', key: const ValueKey('qid-unlink'), colors: c, onTap: q.unlink),
      ]),
      if (asks.isNotEmpty) ...[
        _note('هذه العلامات في موضع هنا وفي موضع آخر في Quran.com. اختر لكل منها ما يبقى في التطبيقين:'),
        for (final x in asks) ...[
          ExactText(
            'علامة ${Mine.markKinds.firstWhere((y) => y.$1 == x['k']).$3}: هنا ${q.where(x['here'] as String)}، وفي Quran.com ${q.where(x['there'] as String)}.',
            style: _ui.copyWith(fontSize: 14),
            lineHeight: 21,
          ),
          _acts([
            PlainButton('أبقِ ${q.where(x['here'] as String)}', key: ValueKey('qid-keep-${x['k']}'), colors: c, onTap: () => q.resolve(x['k'] as String, true)),
            PlainButton('خذ ${q.where(x['there'] as String)}', key: ValueKey('qid-take-${x['k']}'), colors: c, onTap: () => q.resolve(x['k'] as String, false)),
          ]),
        ],
      ],
    ];
  }

  List<Widget> _mine() {
    final mine = widget.mine, meta = widget.meta, marks = mine.marks, notes = mine.notes;
    final rows = <Widget>[];
    String when(Map<String, dynamic> m) => fmtDate(((m['t'] as num?) ?? 0).toInt());
    for (final (kind, letter, name) in Mine.markKinds) {
      final m = marks[kind];
      if (m == null) continue;
      final key = m['key'] as String, a = key.split(':'), page = (m['page'] as num).toInt();
      rows.add(
        _mineRow(
          key: kind,
          first: rows.isEmpty,
          badge: _flag(kind, letter),
          title: 'علامة $name',
          sub: '${meta.surahName(int.parse(a[0]))} · الآية ${ar(a[1])} · الصفحة ${ar(page)} · وُضعت ${when(m)}',
          acts: [
            _small('فتح', () => widget.onJump(page, key)),
            _small('مشاركة', widget.onShareItem == null ? null : () => widget.onShareItem!(kind), off: widget.onShareItem == null),
            _small('نسخ', () async => _copy(await _itemText(kind))),
          ],
          del: _small('حذف', () => _deleteMark(kind, 'علامة $name'), del: true, key: ValueKey('del-$kind'), label: 'حذف علامة $name'),
        ),
      );
    }
    if (marks['page'] case final m?) {
      final page = (m['page'] as num).toInt();
      rows.add(
        _mineRow(
          key: 'page',
          first: rows.isEmpty,
          badge: _flag('page', '▮'),
          title: 'علامة الصفحة',
          sub: 'الصفحة ${ar(page)} · ${meta.pageSurah(page)} · وُضعت ${when(m)}',
          acts: [_small('فتح', () => widget.onJump(page, null)), _small('نسخ', () => _copy('علامة الصفحة: الصفحة $page · ${meta.pageSurah(page)}'))],
          del: _small('حذف', () => _deleteMark('page', 'علامة الصفحة'), del: true, key: const ValueKey('del-page'), label: 'حذف علامة الصفحة'),
        ),
      );
    }
    for (final k in sortedNotes(notes)) {
      final v = notes[k]!, where = noteWhere(meta, k, v);
      rows.add(
        _mineRow(
          key: k,
          first: rows.isEmpty,
          badge: Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Container(
              height: 22,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                border: Border.all(color: c.line),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Center(
                widthFactor: 1,
                child: Text(
                  _levelNames[k.split(':')[0]] ?? '',
                  style: _ui.copyWith(fontSize: 12, height: 18 / 12, color: c.muted),
                ),
              ),
            ),
          ),
          title: where,
          sub: 'الصفحة ${ar(v['page'] ?? '')} · ${noteDates(v)}',
          text: '${v['t'] ?? ''}',
          acts: [
            _small('فتح', () => widget.onNote(k)),
            _small('مشاركة', widget.onShareItem == null ? null : () => widget.onShareItem!(k), off: widget.onShareItem == null),
            _small('نسخ', () async => _copy(await _itemText(k))),
          ],
          // «حذف» on every note, red, at the row's far end: a word, not a bin (Ahmad, 18 Dec 2026)
          del: _small('حذف', () => _delete(k), del: true, key: ValueKey('del-$k'), label: 'حذف التعليق على $where'),
        ),
      );
    }
    return [
      _frame(
        id: 'author',
        first: true,
        parts: [
          _name('author', 'اسمي في التعليقات التي أنشرها', room: 22),
          Padding(padding: const EdgeInsets.only(bottom: 4), child: _authorBox()),
          if (_info.contains('author')) _explain(['يظهر اسمك توقيعًا تحت التعليقات التي تنشرها أو تشاركها. اتركه فارغًا إن لم ترد ذلك.']),
        ],
      ),
      // (in «بياناتي» a group keeps the browser's older margin above it, 8, and the rows are 10 apart)
      _spaced(
        _group('drive', 'المزامنة عبر Google Drive', [
          ..._driveParts(),
          _note('تُحفظ علاماتك وتعليقاتك ونشاطك في مجلد خاص بالتطبيق داخل حسابك، ولا يطّلع التطبيق على بقية ملفاتك.', above: 2),
          _tile(
            'recbk',
            'حفظ تسجيلات تلاوتي في النسخة الاحتياطية على Drive',
            first: true,
            on: _on('recbk', false),
            onTurn: (v) => _change(() => _set('recbk', v)),
            info: const [
              'تنبيه: رفع التسجيلات وتنزيلها يستغرق وقتًا ويستهلك من باقة الإنترنت (نحو ٠٫٧ ميغابايت لكل دقيقة تلاوة)، فالأفضل أن تكون المزامنة على شبكة واي فاي. والنسخة الاحتياطية في ملف لا تشمل التسجيلات.',
            ],
          ),
          const SizedBox(height: 2),
        ]),
      ),
      _spaced(
        _group('qid', 'المزامنة مع حساب Quran.com', [
          ..._qidParts(),
          _note(
            'تُزامَن علامات الحفظ والقراءة والمراجعة مع «مواضع القراءة» الثلاثة في حسابك على Quran.com وتطبيقاته، فتجد موضعك فيها كما تركته هنا، وتجد هنا ما غيّرته هناك. ولا يُرسل غيرها.',
            above: 2,
          ),
        ]),
      ),
      _spaced(
        _group('backup', 'النسخ الاحتياطي والتصدير المحلي (على جهازك)', [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: widget.files == null
                ? [
                    _soon('حفظ نسخة احتياطية'),
                    _soon('استرجاع من ملف'),
                    _soon('تصدير نصي'),
                    PlainButton('نسخ الكل', key: const ValueKey('mine-copy'), colors: c, onTap: () async => _copy(await _allText())),
                  ]
                : [
                    PlainButton('حفظ نسخة احتياطية', key: const ValueKey('mine-save'), colors: c, onTap: _backupSave),
                    PlainButton('استرجاع من ملف', key: const ValueKey('mine-load'), colors: c, onTap: _backupLoad),
                    PlainButton('تصدير نصي', key: const ValueKey('mine-text'), colors: c, onTap: _textSave),
                    PlainButton('نسخ الكل', key: const ValueKey('mine-copy'), colors: c, onTap: () async => _copy(await _allText())),
                  ],
          ),
          if (_mineNote.isNotEmpty) _note(_mineNote, above: 2, key: const ValueKey('mine-note')) else const SizedBox(height: 2),
        ]),
      ),
      _spaced(
        _group('list', 'مواضع علاماتي وتعليقاتي', [
          _note('${ar(marks.length)} علامة · ${ar(notes.length)} تعليقًا', above: 2),
          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: ExactText('لا علامات ولا تعليقات بعد.', style: _ui.copyWith(fontSize: 14, color: c.muted), lineHeight: 21),
            )
          else
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows),
        ]),
      ),
    ];
  }

  Widget _spaced(Widget group) => Padding(padding: const EdgeInsets.only(top: 8), child: group);

  static const _levelNames = {'word': 'الكلمة', 'ayah': 'الآية', 'surah': 'السورة', 'page': 'الصفحة'};

  /// The name's field: 36 high, the name in the app's face of 15, «اكتب اسمك» while it is empty.
  Widget _authorBox() => Container(
    height: 36,
    // (the engine keeps three points at the writing's end for the mark of where one writes)
    padding: const EdgeInsets.fromLTRB(10, 0, 7, 0),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: c.paper,
      border: Border.all(color: c.line),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Semantics(
      label: 'اسمي في التعليقات التي أنشرها',
      child: Stack(
        children: [
          if (_author.text.isEmpty)
            Positioned.fill(
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 3),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: ExactText('اكتب اسمك', style: _ui.copyWith(fontSize: 15, color: const Color(0xFF757575)), lineHeight: 22, hug: true),
                    ),
                  ),
                ),
              ),
            ),
          TextField(
            key: const ValueKey('set-author'),
            controller: _author,
            focusNode: _authorFocus,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _authorFocus.unfocus(),
            textInputAction: TextInputAction.done,
            keyboardType: TextInputType.name,
            autofillHints: const [AutofillHints.name],
            maxLength: 60,
            maxLengthEnforcement: MaxLengthEnforcement.enforced,
            cursorColor: c.ink,
            style: _ui.copyWith(fontSize: 15, height: 22 / 15),
            decoration: const InputDecoration.collapsed(hintText: null).copyWith(counterText: ''),
          ),
        ],
      ),
    ),
  );

  List<Widget> _later(SettingsTab t) => [_note('قسم «${settingsTabNames[t]}» ${SettingsSheet.later}')];

  @override
  Widget build(BuildContext context) {
    Widget corner(String sign, String label, VoidCallback onTap, {required double size, Color? color, FontWeight? weight, Key? key}) => Semantics(
      key: key,
      button: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border.all(color: c.line),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            sign,
            style: _ui.copyWith(fontSize: size, height: 1, color: color ?? c.ink, fontWeight: weight),
          ),
        ),
      ),
    );
    Widget tab(SettingsTab t) {
      final on = _tabOf == t, name = settingsTabNames[t]!;
      return Semantics(
        key: _tabKeys[t],
        button: true,
        selected: on,
        label: name,
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => widget.onTab(t),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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

    final rows = switch (widget.tab) {
      SettingsTab.mushaf => _mushaf(),
      SettingsTab.bar => [
        Row(
          children: [
            PlainButton('→ ${settingsTabNames[SettingsTab.look]}', key: const ValueKey('bar-out'), colors: c, height: 36, onTap: () => widget.onTab(SettingsTab.look)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(settingsTabNames[SettingsTab.bar]!, style: _ui.copyWith(fontSize: 14, height: 1.5, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
        BarTab(colors: c, store: store, onChanged: widget.onChanged, onToast: widget.onToast, onOpen: widget.onTool ?? (_) {}),
      ],
      SettingsTab.look => _look(),
      SettingsTab.recite => _recite(),
      SettingsTab.mine => _mine(),
      SettingsTab.content when widget.projects != null => _content(),
      SettingsTab.news => newsSection(
        c,
        version: widget.version,
        onAbout: widget.onAbout,
        update: widget.update,
        onUpdate: widget.onUpdate,
        most: _newsMost,
        onMore: () => setState(() => _newsMost += newsMore),
      ),
      SettingsTab.contact when widget.web != null => [
        ContactForm(
          colors: c,
          store: store,
          web: widget.web!,
          page: widget.page,
          author: widget.mine.author,
          openLink: widget.openLink ?? (_) {},
          group: _group,
          gmail: widget.drive != null && widget.drive!.linked ? () async => widget.drive!.who.isEmpty ? null : widget.drive!.who : null,
        ),
      ],
      final t => _later(t),
    };
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      label: 'الإعدادات',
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
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text('الإعدادات', style: _ui.copyWith(fontSize: 18, height: 1.5, fontWeight: FontWeight.w600)),
                  ),
                  if (widget.onShareApp != null) ...[
                    const SizedBox(width: 10),
                    PlainButton('شارك التطبيق', key: const ValueKey('set-share'), colors: c, accent: true, height: 34, onTap: widget.onShareApp),
                  ],
                  const SizedBox(width: 10),
                  corner('؟', 'تلميحات هذا القسم', widget.onHelp ?? () => widget.onToast(SettingsSheet.noTour), size: 17, color: c.accent, weight: FontWeight.w700, key: const ValueKey('set-help')),
                  const SizedBox(width: 10),
                  corner('×', 'إغلاق الإعدادات', widget.onClose, size: 18, key: const ValueKey('set-close')),
                ],
              ),
            ),
            Container(
              key: _tabsKey,
              height: 40,
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: c.line)),
              ),
              child: SingleChildScrollView(
                controller: _tabs,
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    for (final t in SettingsTab.values)
                      if (t != SettingsTab.bar) ...[if (t.index > 0) const SizedBox(width: 2), tab(t)],
                  ],
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                key: PageStorageKey('settings-${widget.tab.name}'),
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
                // (what a browser sets on a whole point of what scrolls is counted from here)
                child: PointOrigin(
                  pixelRatio: MediaQuery.devicePixelRatioOf(context),
                  viewport: double.infinity,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (n, w) in rows.indexed) ...[
                        if (n > 0) SizedBox(height: const {SettingsTab.content, SettingsTab.mine, SettingsTab.news, SettingsTab.contact}.contains(widget.tab) ? 10 : 6),
                        w,
                      ],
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
}

/// A setting's card: a white ground with a line round it. A browser sets its upper and lower edges each on a whole
/// point of what scrolls, so a card under an explanation of a broken height (lines 21.25 apart) is as sharp as the
/// first. (What is in the card is set on whole points piece by piece, each from its own place: never the whole content
/// at once, which would move a piece twice.)
Widget _card(MobinColors c, {Key? key, required EdgeInsets padding, double minHeight = 0, required Widget child}) => EdgesOnPoint(
  key: key,
  ground: (canvas, box) {
    final edge = RRect.fromRectAndRadius(box, const Radius.circular(12));
    canvas.drawRRect(edge, Paint()..color = c.panel);
    canvas.drawDRRect(edge, edge.deflate(1), Paint()..color = c.line);
  },
  child: ConstrainedBox(
    constraints: BoxConstraints(minHeight: minHeight),
    child: Padding(
      // (the line round the card takes a point of every side)
      padding: padding + const EdgeInsets.all(1),
      child: child,
    ),
  ),
);

/// A switch one slides, in place of a tick box: 44 by 26, its knob at the start when off and at the end when on.
class _Switch extends StatelessWidget {
  const _Switch({required this.on, required this.colors});
  final bool on;
  final MobinColors colors;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 150),
    width: 44,
    height: 26,
    decoration: BoxDecoration(color: on ? colors.accent : colors.line, borderRadius: BorderRadius.circular(999)),
    child: AnimatedAlign(
      duration: const Duration(milliseconds: 150),
      alignment: on ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
      child: Container(
        width: 20,
        height: 20,
        margin: const EdgeInsets.symmetric(horizontal: 3),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: colors.paper,
          boxShadow: const [BoxShadow(color: Color.fromRGBO(0, 0, 0, .3), offset: Offset(0, 1), blurRadius: 1.73)],
        ),
      ),
    ),
  );
}

/// A small box to tick with its word after it, as a browser draws one.
class _Tick extends StatelessWidget {
  const _Tick({super.key, required this.label, required this.on, required this.colors, required this.onTurn, this.size = 15, this.accent = false});
  final String label;
  final bool on;

  /// The word's size; and whether the box is filled with the app's colour (accent-color), not the browser's blue.
  final double size;
  final bool accent;
  final MobinColors colors;
  final ValueChanged<bool> onTurn;

  @override
  Widget build(BuildContext context) => Semantics(
    checked: on,
    label: label,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onTurn(!on),
      child: SizedBox(
        height: 22,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(width: 3),
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: CustomPaint(size: const Size(13, 13), painter: _TickBox(on, colors.dark, accent ? colors.accent : null)),
            ),
            const SizedBox(width: 4),
            Text(
              ' $label',
              style: TextStyle(fontFamily: 'IBM Plex Sans Arabic', fontSize: size, height: 22 / size, color: colors.ink),
            ),
          ],
        ),
      ),
    ),
  );
}

class _TickBox extends CustomPainter {
  const _TickBox(this.on, this.dark, [this.fill]);
  final bool on, dark;
  final Color? fill;

  @override
  void paint(Canvas canvas, Size size) {
    final box = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(2.5));
    if (!on) {
      canvas.drawRRect(box, Paint()..color = dark ? const Color(0xFF3B3B3B) : const Color(0xFFFFFFFF));
      canvas.drawRRect(
        box.deflate(.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..color = dark ? const Color(0xFF858585) : const Color(0xFF767676),
      );
      return;
    }
    canvas.drawRRect(box, Paint()..color = fill ?? (dark ? const Color(0xFF99C8FF) : const Color(0xFF0075FF)));
    canvas.drawPath(
      Path()
        ..moveTo(3, 6.7)
        ..lineTo(5.4, 9.2)
        ..lineTo(10, 3.8),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.7
        ..color = dark ? const Color(0xFF3B3B3B) : const Color(0xFFFFFFFF),
    );
  }

  @override
  bool shouldRepaint(_TickBox old) => old.on != on || old.dark != dark || old.fill != fill;
}

/// The choices of a setting side by side in one frame, each the same width; the chosen one is filled. A name too long
/// for its share takes a second line; a single word too long for it runs past its own edge, as in the web app.
class Segments extends StatelessWidget {
  const Segments({super.key, required this.colors, required this.names, required this.pressed, required this.onPress, this.rounded = false});
  final MobinColors colors;
  final List<String> names;
  final int pressed;
  final ValueChanged<int> onPress;

  /// Buttons of their own (the hints): each keeps its rounded corners inside the frame.
  final bool rounded;

  @override
  Widget build(BuildContext context) {
    final c = colors, scaler = MediaQuery.textScalerOf(context);
    TextStyle style(bool on) => TextStyle(fontFamily: 'IBM Plex Sans Arabic', fontSize: 13, height: 1.3, color: on ? c.panel : c.ink);
    // (measured in the very style it is drawn in, the leading shared evenly over and under: the engine keeps what it
    // laid out first for a piece of writing, so a measure in another leading would set the drawn line by its own)
    final measured = DefaultTextStyle.of(context).style.merge(style(false));
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {}, // (a press between the choices is not a press on the row)
      child: Padding(
        padding: const EdgeInsets.only(top: 2, bottom: 4),
        child: LayoutBuilder(
          builder: (context, box) {
            final n = names.length, cell = (box.maxWidth - 2 - (n - 1)) / n, room = cell - 12;
            final line = 16.9 * scaler.scale(13) / 13;
            var lines = 1;
            final wide = <bool>[];
            for (final name in names) {
              final p = TextPainter(
                text: TextSpan(text: name, style: measured),
                textDirection: TextDirection.rtl,
                textScaler: scaler,
              );
              var longest = 0.0;
              for (final w in name.split(' ')) {
                p
                  ..text = TextSpan(text: w, style: measured)
                  ..layout();
                if (p.width > longest) longest = p.width;
              }
              p
                ..text = TextSpan(text: name, style: measured)
                ..layout(maxWidth: longest > room ? double.infinity : room);
              wide.add(longest > room);
              final count = p.computeLineMetrics().length;
              if (count > lines) lines = count;
              p.dispose();
            }
            final height = lines * line + 12 < 36 ? 36.0 : lines * line + 12;
            return Container(
              decoration: BoxDecoration(
                border: Border.all(color: c.line),
                borderRadius: BorderRadius.circular(8),
              ),
              clipBehavior: Clip.antiAlias,
              child: Row(
                children: [
                  for (var k = 0; k < n; k++) ...[
                    if (k > 0) Container(width: 1, height: height, color: c.line),
                    Expanded(
                      child: Semantics(
                        button: true,
                        selected: k == pressed,
                        label: names[k],
                        excludeSemantics: true,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => onPress(k),
                          child: Container(
                            height: height,
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            decoration: BoxDecoration(color: k == pressed ? c.accent : c.paper, borderRadius: rounded ? BorderRadius.circular(8) : null),
                            alignment: Alignment.center,
                            child: wide[k]
                                ? OverflowBox(
                                    maxWidth: double.infinity,
                                    alignment: AlignmentDirectional.centerStart,
                                    child: Text(names[k], softWrap: false, style: style(k == pressed)),
                                  )
                                : ExactText(names[k], style: style(k == pressed), lineHeight: 16.9, align: TextAlign.center, onPoint: true),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.box, this.path, this.color);
  final Rect box;
  final Path path;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final k = math.min(size.width / box.width, size.height / box.height);
    canvas
      ..translate(size.width / 2, size.height / 2)
      ..scale(k)
      ..translate(-box.center.dx, -box.center.dy)
      ..drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.path != path || old.color != color;
}

/// A dashed line across the top, 1 thick: dashes of 3 with 2 between, spread so that the line ends on a dash.
class _Dashes extends CustomPainter {
  const _Dashes(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final count = ((size.width + 2) / 5).round(), gap = count > 1 ? (size.width - count * 3) / (count - 1) : 0.0;
    final paint = Paint()..color = color;
    for (var k = 0; k < count; k++) {
      canvas.drawRect(Rect.fromLTWH(k * (3 + gap), 0, 3, 1), paint);
    }
  }

  @override
  bool shouldRepaint(_Dashes old) => old.color != color;
}

/// The letter of the «i» button: a slanted serif i (the outline of Noto Serif's semi-bold italic, which Android shows
/// for the web app's "Georgia, serif"), drawn so that it is the same on every device.
class _LetterI extends CustomPainter {
  const _LetterI(this.color);
  final Color color;

  static final Path _shape = Path()
    ..moveTo(173.6, 10)
    ..quadraticBezierTo(123.1, 10, 95.7, -17.7)
    ..quadraticBezierTo(68.3, -45.4, 68.3, -90)
    ..quadraticBezierTo(68.3, -106.6, 70.7, -128.8)
    ..quadraticBezierTo(73.2, -151, 77.6, -175.8)
    ..quadraticBezierTo(81.9, -200.7, 86.6, -223.4)
    ..lineTo(125.6, -408.6)
    ..quadraticBezierTo(128.2, -419.7, 129.6, -430.3)
    ..quadraticBezierTo(131, -440.8, 131, -445.2)
    ..quadraticBezierTo(131, -472.2, 117.3, -479.7)
    ..quadraticBezierTo(103.6, -487.2, 75, -487.2)
    ..lineTo(58.9, -487.2)
    ..lineTo(68.5, -536)
    ..lineTo(282.9, -536)
    ..lineTo(214.3, -212.5)
    ..quadraticBezierTo(211, -197.2, 207.7, -179)
    ..quadraticBezierTo(204.3, -160.8, 202.1, -142.8)
    ..quadraticBezierTo(199.9, -124.8, 199.9, -110.8)
    ..quadraticBezierTo(199.9, -87.7, 209, -75.6)
    ..quadraticBezierTo(218.1, -63.6, 234.1, -63.6)
    ..quadraticBezierTo(250.5, -63.6, 265.4, -70.1)
    ..quadraticBezierTo(280.3, -76.7, 298.1, -87.7)
    ..lineTo(319.8, -55.6)
    ..quadraticBezierTo(296.5, -32.9, 259.4, -11.4)
    ..quadraticBezierTo(222.2, 10, 173.6, 10)
    ..close()
    ..moveTo(230.2, -629.8)
    ..quadraticBezierTo(200.2, -629.8, 180.4, -644.5)
    ..quadraticBezierTo(160.6, -659.3, 160.6, -689.1)
    ..quadraticBezierTo(160.6, -715.1, 171.5, -732.2)
    ..quadraticBezierTo(182.4, -749.2, 200.5, -757.9)
    ..quadraticBezierTo(218.7, -766.6, 241, -766.6)
    ..quadraticBezierTo(270, -766.6, 291, -752.5)
    ..quadraticBezierTo(311.9, -738.3, 311.9, -706.6)
    ..quadraticBezierTo(311.9, -680, 299.8, -662.9)
    ..quadraticBezierTo(287.7, -645.9, 269.3, -637.8)
    ..quadraticBezierTo(250.8, -629.8, 230.2, -629.8)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    // 12 points of writing on a line of 12, in the middle of the circle: the letter is 335 wide of a thousand, and its
    // line stands 10.66 below the top of that line of writing.
    canvas
      ..translate(size.width / 2 - 335 * .012 / 2, size.height / 2 - 6 + 10.66)
      ..scale(.012)
      ..drawPath(_shape, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_LetterI old) => old.color != color;
}

/// The browser's slider (input type=range, from right to left in Arabic): a track 8 high on a 16 line, filled in the
/// accent from its start (the right) to the knob, and a knob of 15 in the accent; 2 of margin round it.
class _ZoomSlider extends StatelessWidget {
  const _ZoomSlider({required this.value, required this.colors, required this.onPick});
  final double value;
  final MobinColors colors;
  final ValueChanged<double> onPick;

  static const _w = 64.0, _knob = 15.0;
  double _at(double x) => 1.2 + ((_w - _knob / 2 - x) / (_w - _knob)).clamp(0.0, 1.0) * 1.8;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(2),
    child: GestureDetector(
      key: const ValueKey('zoom'),
      behavior: HitTestBehavior.opaque,
      onTapUp: (d) => onPick(_at(d.localPosition.dx)),
      onHorizontalDragEnd: (_) {},
      onHorizontalDragUpdate: (d) => onPick(_at(d.localPosition.dx)),
      child: CustomPaint(size: const Size(_w, 16), painter: _Range((value - 1.2) / 1.8, colors.accent)),
    ),
  );
}

class _Range extends CustomPainter {
  const _Range(this.t, this.accent);
  final double t;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final track = RRect.fromRectAndRadius(Rect.fromLTWH(0, size.height / 2 - 4, size.width, 8), const Radius.circular(4));
    final x = size.width - 7.5 - t * (size.width - 15);
    canvas.drawRRect(track, Paint()..color = const Color(0xFFEFEFEF));
    canvas.drawRRect(
      track.deflate(.25),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .5
        ..color = const Color(0xFFB2B2B2),
    );
    canvas.save();
    canvas.clipRRect(track);
    canvas.drawRect(Rect.fromLTRB(x, 0, size.width, size.height), Paint()..color = accent);
    canvas.restore();
    canvas.drawCircle(Offset(x, size.height / 2), 7.5, Paint()..color = accent);
  }

  @override
  bool shouldRepaint(_Range old) => old.t != t || old.accent != accent;
}
