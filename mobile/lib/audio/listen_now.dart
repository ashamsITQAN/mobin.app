// «استماع» in the top bar (the web app's #lisnow; Ahmad, 28 Dec 2026): a window that chooses a reciter, what to hear
// (the page, from the page on, the surah, or another surah), how many times and whether to go on, then «تشغيل». The
// reciter is the one chosen everywhere else; what is heard, the count and the going on are this window's own (lnow),
// so listening to one ayah from its window keeps its own repeat.
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/meta.dart';
import '../data/store.dart';
import '../ui/colors.dart';
import '../ui/exact_text.dart';
import '../ui/icons.dart';
import '../ui/on_point.dart';
import '../ui/window.dart';
import 'listen_window.dart' show OpenChoices, OpenReciters;
import 'player.dart';
import 'recitations.dart';
import 'reciter_list.dart';
import 'span.dart';

enum ListenWhat { page, from, surah, other }

String _timesWord(int n) => n == 1 ? 'مرة واحدة' : (n == 2 ? 'مرتين' : (n <= 10 ? '${ar(n)} مرات' : '${ar(n)} مرة'));

class ListenNow extends StatefulWidget {
  const ListenNow({
    super.key,
    required this.page,
    required this.meta,
    required this.colors,
    required this.recital,
    required this.onReciters,
    required this.onChoices,
    required this.onPlay,
    required this.onClose,
  });

  /// The open page.
  final int page;
  final Meta meta;
  final MobinColors colors;
  final Recital recital;
  final OpenReciters onReciters;
  final OpenChoices onChoices;

  /// «تشغيل»: the window closes, then what was chosen starts.
  final void Function(VoidCallback start) onPlay;
  final VoidCallback onClose;

  @override
  State<ListenNow> createState() => _ListenNowState();
}

class _ListenNowState extends State<ListenNow> {
  ListenWhat _want = ListenWhat.surah;
  int _count = 1;
  bool _next = false, _failed = false;
  late int _other;
  List<Reciter>? _list;
  Map<String, List<int>> _fine = const {};
  final _times = TextEditingController(), _timesFocus = FocusNode();

  // how long what is chosen lasts, once the recitation has said it; and what it was asked for
  num _ms = 0;
  String _asked = '';

  Meta get _meta => widget.meta;
  Store get _store => widget.recital.store;
  Recitations get _recitations => widget.recital.recitations;

  /// The surah of the open page: the last that has begun.
  int get _here => (_meta.surahs.keys.where((s) => _meta.surahs[s]!.page <= widget.page).toList()..sort()).lastOrNull ?? 1;

  Reciter? get _reciter => _list?.where((r) => r.id == widget.recital.hz.reciter).firstOrNull;

  /// A page can be heard only where its recitation has moments.
  bool get _can => _reciter == null || Span.from(_meta, widget.page).timedFor(_meta, _reciter!);
  ListenWhat get _what => !_can && (_want == ListenWhat.page || _want == ListenWhat.from) ? ListenWhat.surah : _want;
  Span? get _span => switch (_what) {
    ListenWhat.page => Span.page(_meta, widget.page),
    ListenWhat.from => Span.from(_meta, widget.page),
    _ => null,
  };
  int get _surah => _what == ListenWhat.other ? _other : _here;

  @override
  void initState() {
    super.initState();
    try {
      final o = jsonDecode(_store.get('lnow', '{}')) as Map<String, dynamic>;
      _count = timesOf(o['times'] ?? 1);
      _next = o['next'] == true;
      _want = ListenWhat.values.where((w) => w.name == o['what']).firstOrNull ?? _want;
    } catch (_) {}
    final asked = widget.recital.asked;
    _other = asked != null && asked.listen ? asked.surah : _here; // the surah being listened to, or else the open page's
    _times.text = ar(_count);
    _timesFocus.addListener(() {
      if (_timesFocus.hasFocus) {
        _times.selection = TextSelection(baseOffset: 0, extentOffset: _times.text.length);
      } else {
        _written();
      }
    });
    _read();
  }

  @override
  void dispose() {
    _times.dispose();
    _timesFocus.dispose();
    super.dispose();
  }

  Future<void> _read() async {
    try {
      final list = await _recitations.reciters();
      if (!mounted) return;
      if (list.isNotEmpty && !list.any((r) => r.id == widget.recital.hz.reciter)) widget.recital.keep(widget.recital.hz.copyWith(reciter: list[0].id));
      setState(() => _list = list);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
      return;
    }
    _measure();
    try {
      final fine = await _recitations.fineSurahs();
      if (mounted) setState(() => _fine = fine);
    } catch (_) {
      // (the lines then say «على مستوى الآية» only)
    }
  }

  void _set(VoidCallback change) {
    setState(change);
    _store.set('lnow', jsonEncode({'what': _want.name, 'times': _count, 'next': _next}));
    _measure();
  }

  void _setCount(int n) {
    _set(() => _count = n.clamp(1, 99));
    _times.text = ar(_count);
  }

  void _written() => _setCount(timesOf(_times.text));

  Future<void> _measure() async {
    final reciter = _reciter, span = _span, surah = _surah;
    if (reciter == null) return;
    final asked = '${reciter.id} ${span?.a}-${span?.b} $surah';
    if (asked == _asked) return;
    _asked = asked;
    _ms = 0;
    num ms = 0;
    try {
      if (span == null) {
        ms = (await _recitations.track(reciter.id, surah)).duration;
      } else {
        final (s0, a0) = _meta.ayahAt(span.a);
        final (s1, a1) = _meta.ayahAt(span.b);
        final all = [for (var s = s0; s <= s1; s++) s];
        final tracks = await Future.wait([for (final s in all) _recitations.track(reciter.id, s)]);
        for (final (i, s) in all.indexed) {
          final at = tracks[i].at!, a = s == s0 ? a0 : 1, b = s == s1 ? a1 : _meta.surahs[s]!.ayahs;
          ms += at[b]!.$2 - (withBasmala(s, a) ? 0 : at[a]!.$1);
        }
      }
    } catch (_) {
      return;
    }
    if (mounted && _asked == asked) setState(() => _ms = ms);
  }

  /// What «تشغيل» will do, in words, with how long it takes.
  String get _sum {
    if (_failed) return 'تعذّر الاتصال بفنار لجلب القرّاء. تحقق من الاتصال ثم أعد فتح النافذة.';
    if (_reciter == null) return '';
    final span = _span, speed = _store.get('lspeed', '1'), page = _what == ListenWhat.page, again = _count > 1 ? ' كذلك' : '';
    final last = span != null && !page ? span.lastSurah(_meta) : _surah;
    final it = span == null ? _meta.surahName(_surah) : (page ? span.name : 'التلاوة ${span.name} إلى آخر ${_meta.surahName(last)}');
    final then = !_next
        ? ''
        : page
        ? (widget.page < _meta.last ? '، ثم الصفحة ${ar(widget.page + 1)} وما بعدها$again' : '')
        : (_meta.surahs.containsKey(last + 1) ? '، ثم ${_meta.surahName(last + 1)} وما بعدها$again' : '');
    final long = _ms > 0 ? ' (${clockWords(_ms * _count / (num.tryParse(speed) ?? 1))})' : '';
    return 'تُسمع $it ${_timesWord(_count)}$long$then.${speed != '1' ? ' السرعة ${ar(speed.replaceAll('.', '٫'))}×.' : ''}';
  }

  void _play() {
    if (_timesFocus.hasFocus) _written();
    FocusManager.instance.primaryFocus?.unfocus();
    final recital = widget.recital, span = _span, surah = _surah, times = _count, next = _next;
    // (a page heard once and then the pages after it is the recitation from the page on: played as one, with no break
    // at each page)
    final heard = _what == ListenWhat.page && next && times == 1 ? Span.from(_meta, widget.page) : span;
    widget.onPlay(() => heard == null ? recital.listenSurah(surah, times: times, next: next) : recital.listenSpan(heard.asked(times: times, next: next)));
  }

  MobinColors get c => widget.colors;
  TextStyle get _ui => TextStyle(fontFamily: windowFace, color: c.ink, fontWeight: FontWeight.w400);

  Widget _label(String words, double top) => Padding(
    padding: EdgeInsets.only(top: top, bottom: 5),
    child: ExactText(words, style: _ui.copyWith(fontSize: 14, fontWeight: FontWeight.w600), lineHeight: 21),
  );

  /// One of the four: the chosen one by a tick and a heavier line, not by its colour alone.
  Widget _choice(ListenWhat what, String name, String says) {
    final on = _what == what, off = !_can && (what == ListenWhat.page || what == ListenWhat.from);
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: on,
      enabled: !off,
      label: name,
      hint: says,
      excludeSemantics: true,
      child: Opacity(
        opacity: off ? .45 : 1,
        child: GestureDetector(
          key: ValueKey('ln-${what.name}'),
          behavior: HitTestBehavior.opaque,
          onTap: off ? null : () => _set(() => _want = what),
          child: Container(
            padding: on ? const EdgeInsets.symmetric(horizontal: 11, vertical: 8) : const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: on ? c.tint : c.paper,
              border: Border.all(color: on ? c.accent : c.line, width: on ? 2 : 1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        name,
                        style: _ui.copyWith(fontSize: 15, height: 23 / 15, fontWeight: FontWeight.w700),
                      ),
                    ),
                    if (on)
                      Text(
                        '✓',
                        style: _ui.copyWith(fontSize: 14, height: 21 / 14, fontWeight: FontWeight.w700, color: c.accent),
                      ),
                  ],
                ),
                Text(
                  says,
                  style: _ui.copyWith(fontSize: 12.5, height: 18.75 / 12.5, color: c.muted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(String name, String says, {required List<Widget> end}) => Container(
    margin: const EdgeInsets.only(top: 9),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: c.tintSoft,
      border: Border.all(color: c.line),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ExactText(name, style: _ui.copyWith(fontSize: 15, fontWeight: FontWeight.w700), lineHeight: 22),
              if (says.isNotEmpty) ExactText(says, style: _ui.copyWith(fontSize: 13, color: c.muted), lineHeight: 19.5),
            ],
          ),
        ),
        const SizedBox(width: 14),
        ...end,
      ],
    ),
  );

  Widget _step(String key, String sign, String label, bool off, int by) => Semantics(
    button: true,
    enabled: !off,
    label: label,
    excludeSemantics: true,
    child: Opacity(
      opacity: off ? .4 : 1,
      child: GestureDetector(
        key: ValueKey(key),
        behavior: HitTestBehavior.opaque,
        onTap: off
            ? null
            : () {
                FocusManager.instance.primaryFocus?.unfocus();
                _setCount(_count + by);
              },
        child: Container(
          width: 42,
          height: 42,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: c.paper,
            border: Border.all(color: c.line),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(sign, style: _ui.copyWith(fontSize: 22, height: 1)),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final reciter = _reciter, low = MediaQuery.sizeOf(context).height <= 520;
    final page = _what == ListenWhat.page;
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      label: 'الاستماع إلى التلاوات',
      explicitChildNodes: true,
      child: Container(
        key: const ValueKey('lisnow'),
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
                    MobinIcon.listen.draw(24, c.accent, stroke: 2),
                    const SizedBox(width: 8),
                    ExactText(
                      'الاستماع إلى التلاوات',
                      style: _ui.copyWith(fontSize: 18, color: c.accent, fontWeight: FontWeight.w600),
                      lineHeight: 27,
                      hug: true,
                    ),
                  ],
                ),
              ),
              colors: c,
              buttons: [CornerButton(key: const ValueKey('ln-close'), sign: '×', label: 'إغلاق', colors: c, onTap: widget.onClose)],
            ),
            Flexible(
              child: SingleChildScrollView(
                key: const ValueKey('ln-body'),
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: PointOrigin(
                  pixelRatio: MediaQuery.devicePixelRatioOf(context),
                  viewport: double.infinity,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _label('القارئ', 0),
                      ReciterButton(
                        key: const ValueKey('ln-reciter'),
                        reciter: reciter,
                        timed: reciter == null ? '' : _timed(reciter),
                        colors: c,
                        onTap: () => widget.onReciters(_list!, reciter!.id, _timed, (id) {
                          widget.recital.keep(widget.recital.hz.copyWith(reciter: id));
                          if (mounted) setState(() {});
                          _measure();
                        }),
                      ),
                      _label('ماذا تسمع؟', 7),
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(child: _choice(ListenWhat.page, 'الصفحة الحالية', 'ص ${ar(widget.page)}')),
                            const SizedBox(width: 8),
                            Expanded(child: _choice(ListenWhat.from, 'من هذه الصفحة', 'إلى آخر ${_meta.surahName(Span.from(_meta, widget.page).lastSurah(_meta))}')),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(child: _choice(ListenWhat.surah, 'السورة الحالية', _meta.surahName(_here))),
                            const SizedBox(width: 8),
                            Expanded(child: _choice(ListenWhat.other, 'سورة أخرى', 'تختارها من القائمة')),
                          ],
                        ),
                      ),
                      if (_what == ListenWhat.other) ...[
                        const SizedBox(height: 8),
                        ChoiceBox(
                          key: const ValueKey('ln-pick'),
                          shown: '${ar(_other)}. ${_meta.surahs[_other]!.name}',
                          label: 'السورة',
                          colors: c,
                          height: 46,
                          size: 16,
                          line: 24,
                          onTap: () => widget.onChoices('السورة', [for (final s in _meta.surahs.keys.toList()..sort()) ('$s', '${ar(s)}. ${_meta.surahs[s]!.name}')], '$_other', (v) {
                            if (mounted) _set(() => _other = int.parse(v));
                          }),
                        ),
                      ],
                      if (!_can)
                        Padding(
                          key: const ValueKey('ln-untimed'),
                          padding: const EdgeInsets.fromLTRB(2, 8, 2, 0),
                          child: ExactText('هذه التلاوة غير مزمّنة: تُسمع منها السورة كاملة فقط، ولسماع الصفحة اختر قارئًا آخر.', style: _ui.copyWith(fontSize: 13, color: c.muted), lineHeight: 21),
                        ),
                      _row(
                        'مرات السماع',
                        _next && _count > 1 ? (page ? 'لكل صفحة' : 'لكل سورة') : '',
                        end: [
                          _step('ln-less', '−', 'أنقص مرة', _count <= 1, -1),
                          const SizedBox(width: 6),
                          Semantics(
                            label: 'مرات السماع',
                            child: Container(
                              width: 50,
                              height: 42,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: c.panel,
                                border: Border.all(color: c.accent, width: 1.5),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: TextField(
                                key: const ValueKey('ln-times'),
                                controller: _times,
                                focusNode: _timesFocus,
                                textAlign: TextAlign.center,
                                keyboardType: TextInputType.number,
                                textInputAction: TextInputAction.done,
                                maxLength: 2,
                                maxLengthEnforcement: MaxLengthEnforcement.enforced,
                                cursorColor: c.ink,
                                style: _ui.copyWith(fontSize: 19, height: 28 / 19, fontWeight: FontWeight.w600),
                                decoration: const InputDecoration.collapsed(hintText: null).copyWith(counterText: ''),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          _step('ln-more', '+', 'زد مرة', _count >= 99, 1),
                        ],
                      ),
                      Semantics(
                        toggled: _next,
                        label: 'السماع المستمر',
                        excludeSemantics: true,
                        child: GestureDetector(
                          key: const ValueKey('ln-next'),
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _set(() => _next = !_next),
                          child: _row(
                            'السماع المستمر',
                            'إذا انتهت ${page ? 'الصفحة' : 'السورة'} بدأت التي بعدها، حتى آخر المصحف.',
                            end: [
                              SwitchWord(on: _next, colors: c, minWidth: 0),
                              const SizedBox(width: 14),
                              SlideSwitch(on: _next, colors: c),
                            ],
                          ),
                        ),
                      ),
                      Container(
                        key: const ValueKey('ln-sum'),
                        constraints: BoxConstraints(minHeight: low ? 0 : 47.6),
                        margin: const EdgeInsets.fromLTRB(2, 9, 2, 4),
                        child: Semantics(
                          liveRegion: true,
                          child: ExactText(_sum, style: _ui.copyWith(fontSize: 14, color: c.muted), lineHeight: 23.8),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Container(
              padding: low ? const EdgeInsets.symmetric(horizontal: 16, vertical: 8) : const EdgeInsets.fromLTRB(16, 10, 16, 14),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: c.line)),
              ),
              child: Semantics(
                button: true,
                enabled: reciter != null,
                label: 'تشغيل',
                excludeSemantics: true,
                child: Opacity(
                  opacity: reciter == null ? .45 : 1,
                  child: GestureDetector(
                    key: const ValueKey('ln-play'),
                    behavior: HitTestBehavior.opaque,
                    onTap: reciter == null ? null : _play,
                    child: Container(
                      height: low ? 42 : 50,
                      decoration: BoxDecoration(color: c.accent, borderRadius: BorderRadius.circular(12)),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          CustomPaint(size: const Size(24, 24), painter: _PlaySign(c.panel)),
                          const SizedBox(width: 8),
                          Text(
                            'تشغيل',
                            style: _ui.copyWith(fontSize: 18, height: 1.5, color: c.panel, fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _timed(Reciter r) => timedDownTo(r, _fine[r.id] ?? const [], (s) => _meta.surahs[s]!.name);
}

/// The sign of playing (the web app's «M8 5v14l11-7z» in a square of 24).
class _PlaySign extends CustomPainter {
  const _PlaySign(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    Path()
      ..moveTo(8, 5)
      ..lineTo(8, 19)
      ..lineTo(19, 12)
      ..close(),
    Paint()..color = color,
  );

  @override
  bool shouldRepaint(_PlaySign old) => old.color != color;
}
