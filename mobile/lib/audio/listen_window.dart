// «استماع»: a window of its own over the place's window (the web app's #lisbox and recitationCard): the reciter, the
// speed and the repeating, then what to hear (the ayah, from here to the end of the surah, the surah, the page), and
// two switches: go on to the next surah, and remember these settings so the button plays at once.
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/meta.dart';
import '../data/place.dart';
import '../data/store.dart';
import '../ui/colors.dart';
import '../ui/exact_text.dart';
import '../ui/icons.dart';
import '../ui/on_point.dart';
import '../ui/window.dart';
import 'player.dart';
import 'recitations.dart';
import 'reciter_list.dart';

/// One of the window's buttons: what it says, what it plays ([surah], [from] to [to]) or, with [hifz], the
/// memorising it opens; the [kind] kept as the reader's last choice.
class ListenEntry {
  const ListenEntry(this.label, this.surah, this.from, this.to, {this.main = false, this.off = false, this.why = '', this.kind = '', this.hifz = false});
  final String label, why, kind;
  final int surah, from, to;
  final bool main, off, hifz;
}

/// The ayat a page holds of each of its surahs, in their order.
Map<int, (int, int)> pagePieces(Meta meta, int page) {
  final p = meta.page(page);
  final first = p.first.split(':').map(int.parse).toList(), last = p.last.split(':').map(int.parse).toList();
  return {for (final s in p.surahs) s: (s == first[0] ? first[1] : 1, s == last[0] ? last[1] : meta.surahs[s]!.ayahs)};
}

/// What may be heard of a place with a reciter, and whether a recitation without moments is in the way.
(List<ListenEntry>, bool) listenEntries({required Level level, required Place place, required Meta meta, required Reciter reciter}) {
  final s = place.surah, n = meta.surahs[s]!.ayahs, off = !reciter.timedIn(s);
  if (level == Level.page) {
    final all = pagePieces(meta, place.page).entries.toList();
    final untimed = all.any((e) => !reciter.timedIn(e.key));
    if (all.length == 1) {
      final su = all[0].key;
      final (a, b) = all[0].value;
      final m = meta.surahs[su]!.ayahs, offS = !reciter.timedIn(su), end = b >= m;
      return (
        [
          ListenEntry('استمع إلى الصفحة', su, a, b, main: !offS, off: offS, kind: 'page'),
          ListenEntry('استمع من أول الصفحة إلى آخر السورة', su, a, m, off: offS || end, why: end ? 'الصفحة تنتهي بآخر السورة.' : '', kind: 'toEnd'),
          ListenEntry('استمع إلى السورة كاملة', su, 1, m, main: offS, kind: 'surah'),
        ],
        untimed,
      );
    }
    return (
      [
        for (final (i, e) in all.indexed)
          ListenEntry(
            e.value.$1 == 1 && e.value.$2 >= meta.surahs[e.key]!.ayahs ? 'استمع إلى ${meta.surahName(e.key)}' : 'استمع إلى ما في الصفحة من ${meta.surahName(e.key)}',
            e.key,
            e.value.$1,
            e.value.$2,
            main: i == 0 && reciter.timedIn(e.key),
            off: !reciter.timedIn(e.key),
            kind: i == 0 ? 'page' : '',
          ),
      ],
      untimed,
    );
  }
  if (level == Level.ayah || level == Level.word) {
    final a = int.parse(place.ayah!.split(':')[1]), last = a >= n, lastWhy = last ? 'هذه آخر آية في السورة.' : '';
    return (
      [
        ListenEntry('استمع إلى الآية', s, a, a, main: !off, off: off, kind: 'ayah'),
        // (at the surah's last ayah nothing comes after it: the two buttons stay, dimmed, and say why)
        ListenEntry('استمع من هنا إلى آخر السورة', s, a, n, off: off || last, why: lastWhy, kind: 'toEnd'),
        ListenEntry('استمع إلى السورة كاملة', s, 1, n, main: off, kind: 'surah'),
        ListenEntry('احفظ ابتداءً من هذه الآية', s, a, a + 4 > n ? n : a + 4, off: off || last, why: lastWhy, hifz: true),
      ],
      off,
    );
  }
  return ([ListenEntry('استمع إلى السورة', s, 1, n, main: true, kind: 'surah'), ListenEntry('احفظ من هذه السورة', s, 1, n < 5 ? n : 5, off: off, hifz: true)], off);
}

/// How many times what is chosen is heard («التكرار»; off is once).
int listenTimes(Store store) => timesOf(store.get('lrep', '1'));

/// The session a button of the window asks for.
Hz listenOf(Hz kept, Store store, ListenEntry e) => kept.copyWith(surah: e.surah, from: e.from, to: e.to, mode: 'listen', hide: false, listen: true, times: listenTimes(store), run: 1);

/// The speeds of listening.
const listenSpeeds = [('0.75', '٠٫٧٥×'), ('1', '١×'), ('1.25', '١٫٢٥×'), ('1.5', '١٫٥×')];

/// A list to choose one of, opened over the window by the screen that holds it.
typedef OpenChoices = void Function(String title, List<(String, String)> choices, String chosen, ValueChanged<String> onPick, {Set<String> off});

/// The list of reciters, opened the same way.
typedef OpenReciters = void Function(List<Reciter> list, String chosen, String Function(Reciter r) timed, ValueChanged<String> onPick);

class ListenWindow extends StatefulWidget {
  const ListenWindow({
    super.key,
    required this.place,
    required this.level,
    required this.meta,
    required this.colors,
    required this.recital,
    required this.onPlay,
    required this.onHifz,
    required this.onReciters,
    required this.onChoices,
    required this.onRemember,
    required this.onClose,
  });
  final Place place;
  final Level level;
  final Meta meta;
  final MobinColors colors;
  final Recital recital;

  /// A button was pressed: what it plays, or the memorising it opens.
  final ValueChanged<ListenEntry> onPlay, onHifz;
  final OpenReciters onReciters;
  final OpenChoices onChoices;

  /// «تذكّر إعداداتي» was switched.
  final VoidCallback onRemember;
  final VoidCallback onClose;

  @override
  State<ListenWindow> createState() => ListenWindowState();
}

class ListenWindowState extends State<ListenWindow> {
  List<Reciter>? _list;
  Map<String, List<int>> _fine = const {};
  bool _failed = false;
  final _times = TextEditingController(), _timesFocus = FocusNode();

  Store get _store => widget.recital.store;
  bool get _repeat => listenTimes(_store) > 1;

  @override
  void initState() {
    super.initState();
    if (_repeat) _store.set('lrepn', '${listenTimes(_store)}');
    _times.text = ar(listenTimes(_store));
    _timesFocus.addListener(() {
      if (_timesFocus.hasFocus) {
        _times.selection = TextSelection(baseOffset: 0, extentOffset: _times.text.length);
      } else {
        _count();
      }
    });
    _read();
  }

  Future<void> _read() async {
    final r = widget.recital.recitations;
    try {
      final list = await r.reciters();
      if (!mounted) return;
      // (a reciter kept from before that the list no longer holds gives way to its first)
      if (list.isNotEmpty && !list.any((x) => x.id == widget.recital.hz.reciter)) widget.recital.keep(widget.recital.hz.copyWith(reciter: list[0].id));
      setState(() => _list = list);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
      return;
    }
    try {
      final fine = await r.fineSurahs();
      if (mounted) setState(() => _fine = fine);
    } catch (_) {
      // (the lines then say «على مستوى الآية» only)
    }
  }

  @override
  void dispose() {
    _times.dispose();
    _timesFocus.dispose();
    super.dispose();
  }

  Reciter? get _reciter {
    for (final r in _list ?? const <Reciter>[]) {
      if (r.id == widget.recital.hz.reciter) return r;
    }
    return null;
  }

  String _timed(Reciter r) => timedDownTo(r, _fine[r.id] ?? const [], (s) => widget.meta.surahs[s]!.name);

  void _setRepeat(bool on) {
    _store.set('lrep', on ? '${timesOf(_store.get('lrepn', '2')) < 2 ? 2 : timesOf(_store.get('lrepn', '2'))}' : '1');
    setState(() => _times.text = ar(listenTimes(_store)));
  }

  /// The count written is taken: under two, the repeating is switched off.
  void _count() {
    if (!_repeat) return;
    final v = timesOf(_times.text);
    if (v < 2) return _setRepeat(false);
    _store.set('lrepn', '$v');
    _store.set('lrep', '$v');
    if (_times.text != ar(v)) _times.text = ar(v);
  }

  void _press(ListenEntry e) {
    _count();
    if (e.kind.isNotEmpty) _store.set('lact', e.kind);
    FocusManager.instance.primaryFocus?.unfocus();
    (e.hifz ? widget.onHifz : widget.onPlay)(e);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.colors, ui = TextStyle(fontFamily: windowFace, color: c.ink, fontWeight: FontWeight.w400);
    final place = widget.place, level = widget.level;
    final sub = switch (level) {
      Level.word || Level.ayah => '${widget.meta.surahName(place.surah)} · الآية ${ar(place.ayah!.split(':')[1])}',
      Level.surah => widget.meta.surahName(place.surah),
      Level.page => 'الصفحة ${ar(place.page)}',
    };
    final rec = _reciter;
    final (entries, untimed) = rec == null ? (const <ListenEntry>[], false) : listenEntries(level: level, place: place, meta: widget.meta, reciter: rec);
    Widget label(String words) => ExactText(words, style: ui.copyWith(fontSize: 13, color: c.muted), lineHeight: 19, hug: true, onPoint: true, oneLine: true);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final speed = _store.get('lspeed', '1');
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      label: 'استماع',
      explicitChildNodes: true,
      child: Container(
        decoration: windowFrame(c),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            WindowTop(
              lead: SizedBox(
                height: 27,
                child: Row(
                  children: [
                    MobinIcon.listen.draw(22, c.accent, stroke: 2 * 22 / 24),
                    const SizedBox(width: 8),
                    ExactText(
                      'استماع',
                      style: ui.copyWith(fontSize: 18, color: c.accent, fontWeight: FontWeight.w600),
                      lineHeight: 27,
                      hug: true,
                    ),
                  ],
                ),
              ),
              sub: sub,
              colors: c,
              buttons: [CornerButton(key: const ValueKey('lis-close'), sign: '×', label: 'إغلاق', colors: c, onTap: widget.onClose)],
            ),
            Flexible(
              child: SingleChildScrollView(
                key: const ValueKey('lis-body'),
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
                child: _Origin(
                  children: [
                    const SizedBox(height: 4),
                    if (_failed)
                      ExactText('تعذّر الاتصال بفنار لجلب القرّاء. تحقق من الاتصال ثم أعد فتح النافذة.', style: ui.copyWith(fontSize: 13, color: c.muted), lineHeight: 19, onPoint: true)
                    else if (rec != null) ...[
                      // the reciter, on a row of its own
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          children: [
                            label('القارئ'),
                            const SizedBox(width: 8),
                            Expanded(
                              child: ReciterButton(
                                key: const ValueKey('lis-reciter'),
                                reciter: rec,
                                timed: _timed(rec),
                                colors: c,
                                onTap: () => widget.onReciters(_list!, rec.id, _timed, (id) {
                                  widget.recital.keep(widget.recital.hz.copyWith(reciter: id));
                                  if (mounted) setState(() {});
                                }),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      // the speed, and beside it the repeating: a switch and, while it is on, how many times
                      Wrap(
                        spacing: 18,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                label('السرعة'),
                                const SizedBox(width: 8),
                                SizedBox(
                                  width: 68,
                                  child: ChoiceBox(
                                    key: const ValueKey('lis-speed'),
                                    shown: listenSpeeds.firstWhere((x) => x.$1 == speed, orElse: () => listenSpeeds[1]).$2,
                                    label: 'سرعة الاستماع',
                                    colors: c,
                                    onTap: () => widget.onChoices('السرعة', listenSpeeds, speed, (v) {
                                      _store.set('lspeed', v);
                                      if (mounted) setState(() {});
                                    }),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                label('التكرار'),
                                const SizedBox(width: 8),
                                SwitchWord(on: _repeat, colors: c, minWidth: 0),
                                const SizedBox(width: 8),
                                Semantics(
                                  toggled: _repeat,
                                  label: _repeat ? 'التكرار مفعّل' : 'التكرار متوقف',
                                  hint: 'كرّر السماع: الآية أو الصفحة أو السورة',
                                  excludeSemantics: true,
                                  child: GestureDetector(
                                    key: const ValueKey('lis-repeat'),
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () {
                                      _setRepeat(!_repeat);
                                      if (_repeat) _timesFocus.requestFocus();
                                    },
                                    child: Padding(
                                      padding: const EdgeInsets.fromLTRB(4, 3, 3, 3),
                                      child: OnPoint(
                                        child: SlideSwitch(on: _repeat, colors: c, small: true),
                                      ),
                                    ),
                                  ),
                                ),
                                if (_repeat) ...[
                                  const SizedBox(width: 8),
                                  Semantics(
                                    label: 'عدد مرات التكرار',
                                    child: GroundOnPoint(
                                      width: 40,
                                      height: 30,
                                      alignment: Alignment.center,
                                      color: c.panel,
                                      line: c.accent,
                                      thick: (1.5 * dpr).floorToDouble() / dpr,
                                      radius: 8,
                                      child: TextField(
                                        key: const ValueKey('lis-times'),
                                        controller: _times,
                                        focusNode: _timesFocus,
                                        textAlign: TextAlign.center,
                                        keyboardType: TextInputType.number,
                                        textInputAction: TextInputAction.done,
                                        maxLength: 2,
                                        maxLengthEnforcement: MaxLengthEnforcement.enforced,
                                        onSubmitted: (_) => _count(),
                                        cursorColor: c.ink,
                                        style: ui.copyWith(fontSize: 15, height: 22 / 15),
                                        decoration: const InputDecoration.collapsed(hintText: null).copyWith(counterText: ''),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final e in entries)
                            PlainButton(
                              e.label,
                              key: ValueKey('lis-${e.hifz ? 'hifz' : (e.kind.isEmpty ? 'in-${e.surah}' : e.kind)}'),
                              colors: c,
                              main: e.main,
                              off: e.off,
                              why: e.why,
                              onTap: () => _press(e),
                            ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      _card(
                        'lis-next',
                        'استمرار التلاوة',
                        'عند نهاية السورة تبدأ السورة التالية تلقائيًّا، حتى آخر المصحف.',
                        _store.get('lnext', '0') == '1',
                        (on) => _store.set('lnext', on ? '1' : '0'),
                      ),
                      const SizedBox(height: 6),
                      if (untimed)
                        GroundOnPoint(
                          key: const ValueKey('lis-untimed'),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          line: c.gharib,
                          radius: 8,
                          child: ExactText(Recitations.untimed, style: ui.copyWith(fontSize: 13, color: c.gharib), lineHeight: 19, onPoint: true),
                        ),
                    ],
                    const SizedBox(height: 4 + 10 + 18),
                    _card(
                      'lis-remember',
                      'تذكّر إعداداتي',
                      'عند الضغط على «استماع» بعد ذلك يبدأ مباشرة بهذا القارئ والسرعة والتكرار وآخر ما اخترته هنا. ولتغييرها اضغط الزر الصغير بجوار «استماع».',
                      _store.get('lmem', '0') == '1',
                      (on) {
                        _store.set('lmem', on ? '1' : '0');
                        widget.onRemember();
                      },
                    ),
                    const SizedBox(height: 6),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// A switch with its name and a line that says what it does, on a card of its own (the web app's .pl-cont).
  Widget _card(String key, String name, String says, bool on, ValueChanged<bool> set) {
    final c = widget.colors, ui = TextStyle(fontFamily: windowFace, color: c.ink, fontWeight: FontWeight.w400);
    return Semantics(
      toggled: on,
      label: name,
      hint: says,
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey(key),
        behavior: HitTestBehavior.opaque,
        onTap: () {
          set(!on);
          setState(() {});
        },
        child: GroundOnPoint(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          color: c.tintSoft,
          line: c.line,
          radius: 14,
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ExactText(name, style: ui.copyWith(fontSize: 15, fontWeight: FontWeight.w700), lineHeight: 22, onPoint: true),
                    const SizedBox(height: 2),
                    ExactText(says, style: ui.copyWith(fontSize: 13, color: c.muted), lineHeight: 19.5, onPoint: true),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              SwitchWord(on: on, colors: c, minWidth: 0),
              const SizedBox(width: 14),
              const SizedBox(width: 14),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 3, 3, 3),
                child: OnPoint(
                  child: SlideSwitch(on: on, colors: c),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The window's content, its lines and boxes set on whole points as a browser sets them.
class _Origin extends StatelessWidget {
  const _Origin({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => PointOrigin(
    pixelRatio: MediaQuery.devicePixelRatioOf(context),
    viewport: double.infinity,
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
  );
}
