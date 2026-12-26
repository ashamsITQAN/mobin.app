// «الحفظ بالتكرار المتقاطع»: the window where a memorising session is set (the web app's #hifz): the passage and the
// reciter, how many times each stage is repeated and the kind of repetition, how the learner recites back, the named
// sets of these settings, and under them how long the session will take and the button that starts it. With it, the
// window that explains the method (#hzguide).
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' show ClipOp;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/meta.dart';
import '../data/store.dart';
import '../ui/colors.dart';
import '../ui/exact_text.dart';
import '../ui/on_point.dart';
import '../ui/window.dart';
import 'listen_window.dart' show OpenChoices, OpenReciters;
import 'player.dart';
import 'recitations.dart';
import 'reciter_list.dart';
import 'tikrar.dart';

/// An example of each kind of repetition, with three passages (commas: a middle dot looks like the Arabic zero).
const hifzKinds = {
  TikrarKind.plain: '١، ٢، ٣', TikrarKind.cumulative: '١، ٢، ٣، ثم ١–٣', TikrarKind.linked: '١، ٢، ١–٢، ٣، ١–٣، ثم ١–٣', TikrarKind.deep: '١، ٢، ١–٢، ٣، ٢–٣، ١–٣، ثم ١–٣',
  TikrarKind.chained: '١، ٢، ١–٢، ٣، ٢–٣، ثم ١–٣', // (Tikrar 2.1, «تراكمي بالربط»: Ahmad, 26 Dec 2026)
};

/// What a named set keeps: the settings of the repetition, not the passage.
const _setKeys = ['reciter', 'unit', 'r1', 'r2', 'r3', 'link', 'mode', 'gap', 'speed', 'hide'];

class HifzWindow extends StatefulWidget {
  const HifzWindow({
    super.key,
    required this.meta,
    required this.colors,
    required this.recital,
    this.preset,
    required this.onStart,
    required this.onReciters,
    required this.onChoices,
    required this.onToast,
    required this.onHelp,
    required this.onClose,
  });
  final Meta meta;
  final MobinColors colors;
  final Recital recital;

  /// The passage the window opens on (from «احفظ ابتداءً من هذه الآية»); none: the one kept.
  final ({int surah, int from, int to})? preset;

  /// «ابدأ الحفظ», or «استمع إلى السورة» for a recitation without moments: the session asked for.
  final ValueChanged<Hz> onStart;
  final OpenReciters onReciters;
  final OpenChoices onChoices;
  final ValueChanged<String> onToast;
  final VoidCallback onHelp, onClose;

  @override
  State<HifzWindow> createState() => HifzWindowState();
}

class HifzWindowState extends State<HifzWindow> {
  late Hz _hz;
  List<Reciter>? _list;
  Map<String, List<int>> _fineOf = const {};
  bool _noList = false;

  // the estimate under the form
  String _est = '';
  bool _ready = false, _untimed = false;
  bool? _phrases; // whether this recitation has the reciter's own stops (none: not known yet)
  int _asked = 0;

  // the named sets
  List<Map<String, dynamic>> _sets = [];
  int? _set;

  final _from = TextEditingController(), _to = TextEditingController(), _r1 = TextEditingController(), _r2 = TextEditingController(), _r3 = TextEditingController(), _name = TextEditingController();
  final _nameFocus = FocusNode();
  late final _boxes = {'from': _from, 'to': _to, 'r1': _r1, 'r2': _r2, 'r3': _r3};
  final _focus = <String, FocusNode>{};

  Store get _store => widget.recital.store;
  int get _max => widget.meta.surahs[_hz.surah]!.ayahs;

  /// The settings as they stand, and the line under the form (for the tests).
  Hz get settings => _hz;
  String get estimateNow => _est;
  bool get ready => _ready;

  @override
  void initState() {
    super.initState();
    try {
      _sets = [for (final x in jsonDecode(_store.get('hzsets', '[]')) as List) Map<String, dynamic>.from(x as Map)];
    } catch (_) {
      // (none kept, or not in a shape that can be read)
    }
    _hz = widget.recital.hz;
    if (!widget.meta.surahs.containsKey(_hz.surah)) _hz = _hz.copyWith(surah: 1);
    if (widget.preset case final p?) _hz = _hz.copyWith(surah: p.surah, from: p.from, to: p.to);
    for (final k in _boxes.keys) {
      final f = _focus[k] = FocusNode();
      f.addListener(() {
        if (f.hasFocus) {
          // (typing replaces the old number)
          _boxes[k]!.selection = TextSelection(baseOffset: 0, extentOffset: _boxes[k]!.text.length);
        } else {
          _read();
          _write();
          _estimate();
        }
      });
    }
    _write();
    _open();
  }

  @override
  void dispose() {
    for (final c in [_from, _to, _r1, _r2, _r3, _name]) {
      c.dispose();
    }
    for (final f in _focus.values) {
      f.dispose();
    }
    _nameFocus.dispose();
    super.dispose();
  }

  void _keep() => widget.recital.keep(_hz);

  Future<void> _open() async {
    setState(() => _est = 'جارٍ جلب قائمة القرّاء من فنار…');
    final r = widget.recital.recitations;
    try {
      final list = await r.reciters();
      if (!mounted) return;
      if (list.isNotEmpty && !list.any((x) => x.id == _hz.reciter)) _hz = _hz.copyWith(reciter: list[0].id);
      _keep();
      setState(() => _list = list);
    } catch (_) {
      if (mounted) {
        setState(() {
          _noList = true;
          _est = 'تعذّر الاتصال بفنار لجلب القرّاء. تحقق من الاتصال ثم أعد فتح النافذة.';
        });
      }
      return;
    }
    r
        .fineSurahs()
        .then((f) {
          if (mounted) setState(() => _fineOf = f);
        })
        .catchError((_) {});
    _estimate();
  }

  /// A number as it is written in a box (Arabic figures too), within its bounds; the lowest when nothing is written.
  int _n(String k, int lo, int hi) {
    final v = int.tryParse(westernDigits(_boxes[k]!.text)) ?? 0;
    return math.max(lo, math.min(hi, v == 0 ? lo : v));
  }

  /// The boxes are read into the settings, and the settings kept.
  void _read() {
    final from = _n('from', 1, _max);
    _hz = _hz.copyWith(from: from, to: math.max(from, _n('to', 1, _max)), r1: _n('r1', 0, 50), r2: _n('r2', 0, 50), r3: _n('r3', 0, 50));
    _keep();
  }

  /// The settings are written into the boxes, the passage held within its surah.
  void _write() {
    final from = math.min(_hz.from, _max);
    _hz = _hz.copyWith(from: from, to: math.max(from, math.min(_hz.to, _max)));
    for (final (k, v) in [('from', _hz.from), ('to', _hz.to), ('r1', _hz.r1), ('r2', _hz.r2), ('r3', _hz.r3)]) {
      if (_boxes[k]!.text != '$v') _boxes[k]!.text = '$v';
    }
  }

  void _change(Hz c) {
    setState(() => _hz = c);
    _read();
    _write();
    _estimate();
  }

  Future<void> _estimate() async {
    final mine = ++_asked, c = _hz;
    setState(() {
      _ready = false;
      _untimed = false;
      _est = c.reciter.isEmpty ? 'اختر القارئ.' : 'جارٍ حساب مدة الجلسة…';
    });
    if (c.reciter.isEmpty) return;
    final Track t;
    final Fine? fine;
    try {
      (t, fine) = await (widget.recital.recitations.track(c.reciter, c.surah), widget.recital.recitations.fine(c.reciter, c.surah)).wait;
    } catch (_) {
      if (mounted && mine == _asked) setState(() => _est = 'تعذّر جلب توقيت هذه التلاوة. تحقق من الاتصال أو اختر قارئًا آخر.');
      return;
    }
    if (!mounted || mine != _asked) return;
    if (t.at == null) {
      setState(() {
        _untimed = true;
        _est = Recitations.untimed;
      });
      return;
    }
    var now = _hz;
    if (fine == null && now.unit == 0) {
      // (the reciter's own stops are not known for this recitation: back to one ayah)
      now = now.copyWith(unit: 1);
      _hz = now;
      _keep();
    }
    final steps = SessionPlan(now, t, fine).steps(now.tikrar);
    setState(() {
      _phrases = fine != null;
      if (steps.isEmpty) {
        _est = 'اجعل أحد أعداد التكرار أكبر من صفر.';
        return;
      }
      final reps = steps.fold(0, (n, s) => n + s.reps);
      final left = remainingMs([for (final x in steps) TikrarStep(x.kind, 0, 0, x.reps, x.st, x.en)], now.tikrar);
      _est = '${ar(steps.length)} خطوة · ${ar(reps)} مرة · نحو ${clockWords(left)}${now.manual ? ' غير زمن ترديدك' : ''}';
      _ready = true;
    });
  }

  // ---------- the named sets ----------
  void _applySet(String v) {
    final i = int.tryParse(v);
    setState(() => _set = i);
    if (i == null || i >= _sets.length) return;
    final x = _sets[i], now = _hz.toJson();
    for (final k in _setKeys) {
      if (x[k] != null && (k != 'reciter' || (_list ?? const []).any((r) => r.id == x[k]))) now[k] = x[k];
    }
    _name.text = '${x['name']}';
    final c = Hz.parse(jsonEncode(now));
    setState(() => _hz = _hz.copyWith(reciter: c.reciter, unit: c.unit, r1: c.r1, r2: c.r2, r3: c.r3, link: c.link, mode: c.mode, gap: c.gap, speed: c.speed, hide: c.hide));
    _write();
    _keep();
    _estimate();
    widget.onToast('طُبّق إعداد «${x['name']}».');
  }

  void _saveSet() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      widget.onToast('اكتب اسمًا للإعداد أولًا.');
      _nameFocus.requestFocus();
      return;
    }
    _read();
    final all = _hz.toJson(), x = <String, dynamic>{'name': name, for (final k in _setKeys) k: all[k]};
    var i = _sets.indexWhere((y) => y['name'] == name);
    if (i < 0) {
      _sets.add(x);
      i = _sets.length - 1;
    } else {
      _sets[i] = x;
    }
    _store.set('hzsets', jsonEncode(_sets));
    setState(() => _set = i);
    widget.onToast('حُفظ إعداد «$name».');
  }

  void _deleteSet() {
    final i = _set;
    if (i == null || i >= _sets.length) return;
    final x = _sets.removeAt(i);
    _store.set('hzsets', jsonEncode(_sets));
    _name.clear();
    setState(() => _set = null);
    widget.onToast('حُذف إعداد «${x['name']}».');
  }

  void _start({bool listen = false}) {
    FocusManager.instance.primaryFocus?.unfocus();
    _read();
    widget.onStart(listen ? _hz.copyWith(from: 1, to: _max, mode: 'listen', hide: false, listen: true) : _hz);
  }

  String _timed(Reciter r) => timedDownTo(r, _fineOf[r.id] ?? const [], (s) => widget.meta.surahs[s]!.name);

  static const _units = [('1', 'آية'), ('2', 'آيتان'), ('3', 'ثلاث آيات'), ('5', 'خمس آيات')];
  static const _links = [
    ('plain', 'اعتيادي: كل مقطع وحده ثم التالي'),
    ('cumulative', 'تراكمي: كل مقطع وحده ثم جمع الكل'),
    ('linked', 'بالوصل: يوصل الجديد من أول المقطع'),
    ('deep', 'عميق: يوصل الجديد بما قبله خطوة خطوة'),
    ('chained', 'تراكمي بالربط: يوصل الجديد بالذي قبله فقط ثم جمع الكل'),
  ];
  static const _modes = [('repeat', 'أستمع ثم أردّد'), ('turns', 'بالتناوب: أستمع ثم أقرأ والتطبيق يسمعني (قرآن لاب)'), ('listen', 'أستمع فقط')];
  static const _gaps = [('0.5', 'نصف طول المقطع'), ('1', 'بطول المقطع'), ('1.5', 'مرة ونصف'), ('2', 'ضعف طول المقطع'), ('manual', 'يدوية: أضغط «التالي»')];
  static const _speeds = [('0.75', 'أبطأ ٠٫٧٥'), ('1', 'عادية'), ('1.25', 'أسرع ١٫٢٥'), ('1.5', 'أسرع ١٫٥')];

  @override
  Widget build(BuildContext context) {
    final c = widget.colors, ui = TextStyle(fontFamily: windowFace, color: c.ink, fontWeight: FontWeight.w400);
    final meta = widget.meta, hz = _hz;
    final rec = (_list ?? const <Reciter>[]).where((r) => r.id == hz.reciter).firstOrNull;
    final jumla = ('g', _phrases == null ? 'جملة' : (_phrases! ? 'جملة (على وقوف القارئ)' : 'جملة (غير متاحة لهذه التلاوة)'));
    final units = [..._units, jumla];
    final unit = hz.unit == 0 ? 'g' : '${hz.unit}';
    String shown(List<(String, String)> of, String v) => of.firstWhere((x) => x.$1 == v, orElse: () => of.first).$2;
    Widget select(String key, String title, List<(String, String)> of, String v, ValueChanged<String> pick, {bool off = false, Set<String> without = const {}}) => ChoiceBox(
      key: ValueKey('hz-$key'),
      shown: shown(of, v),
      label: title,
      colors: c,
      start: 12,
      off: off,
      onTap: () => widget.onChoices(title, of, v, pick, off: without),
    );
    Widget number(String k, {bool off = false}) => Opacity(
      opacity: off ? .45 : 1,
      child: GroundOnPoint(
        color: c.paper,
        line: c.line,
        radius: 8,
        width: 76,
        height: 36,
        alignment: Alignment.center,
        // (the engine keeps three points at the end of a box for the marker: the figures stand in the middle all the same)
        padding: const EdgeInsets.only(left: 8, right: 5),
        child: TextField(
          key: ValueKey('hz-$k'),
          controller: _boxes[k],
          focusNode: _focus[k],
          enabled: !off,
          textAlign: TextAlign.center,
          textDirection: TextDirection.ltr,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.done,
          maxLength: 3,
          maxLengthEnforcement: MaxLengthEnforcement.enforced,
          // (a number being written is left as the reader writes it; it is held within its bounds on leaving the box)
          onChanged: (_) {
            _read();
            _estimate();
          },
          cursorColor: c.ink,
          style: ui.copyWith(fontSize: 15, height: 22 / 15),
          decoration: const InputDecoration.collapsed(hintText: null).copyWith(counterText: ''),
        ),
      ),
    );
    final maxWords = 'من ${ar(_max)}';
    // (the second column of the first box is as wide as the widest of what it holds: the surah's name, or the box of
    // the last ayah with the count beside it)
    final ofMax = (TextPainter(
      text: TextSpan(text: maxWords, style: DefaultTextStyle.of(context).style.merge(ui.copyWith(fontSize: 12))),
      textDirection: TextDirection.rtl,
    )..layout()).width;
    final first = math.max(117.0, 76 + 6 + ofMax);
    final sets = [(_sets.isEmpty ? 'لا إعدادات محفوظة بعد' : 'اختر إعدادًا…', ''), for (final (i, x) in _sets.indexed) ('${x['name']}', '$i')];
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      label: 'جلسة الحفظ',
      explicitChildNodes: true,
      child: Container(
        decoration: windowFrame(c),
        clipBehavior: Clip.antiAlias,
        child: _Whole(
          children: [
            WindowTop(
              title: 'الحفظ بالتكرار المتقاطع',
              sub: 'تلقين كل مقطع منفردًا، ثم وصله بما قبله، ثم سرد الكل.',
              colors: c,
              buttons: [
                CornerButton(key: const ValueKey('hz-help'), sign: '؟', label: 'كيف أستفيد من التكرار المتقاطع؟', colors: c, onTap: widget.onHelp),
                CornerButton(key: const ValueKey('hz-close'), sign: '×', label: 'إغلاق', colors: c, onTap: widget.onClose),
              ],
            ),
            Expanded(
              child: SingleChildScrollView(
                key: const ValueKey('hz-body'),
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
                child: PointOrigin(
                  pixelRatio: MediaQuery.devicePixelRatioOf(context),
                  viewport: double.infinity,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // the named sets: one is chosen, or the settings as they stand are kept under a name
                      LayoutBuilder(
                        builder: (context, box) {
                          final label = ExactText('إعداداتي المحفوظة', style: ui.copyWith(fontSize: 13, color: c.muted), lineHeight: 19, hug: true, onPoint: true, oneLine: true);
                          final choose = ChoiceBox(
                            key: const ValueKey('hz-set'),
                            shown: _set == null || _set! >= _sets.length ? sets[0].$1 : '${_sets[_set!]['name']}',
                            label: 'إعداداتي المحفوظة',
                            colors: c,
                            start: 12,
                            onTap: () => widget.onChoices('إعداداتي المحفوظة', [for (final (name, v) in sets) (v, name)], _set == null ? '' : '$_set', _applySet),
                          );
                          final name = GroundOnPoint(
                            color: c.paper,
                            line: c.line,
                            radius: 8,
                            height: 34,
                            alignment: Alignment.center,
                            padding: const EdgeInsets.only(right: 8, left: 5),
                            child: Stack(
                              children: [
                                if (_name.text.isEmpty)
                                  Positioned.fill(
                                    child: IgnorePointer(
                                      child: ExcludeSemantics(
                                        child: Align(
                                          alignment: Alignment.centerRight,
                                          child: ExactText(
                                            'اسم للإعداد الحالي',
                                            style: ui.copyWith(fontSize: 15, color: const Color(0xFF757575)),
                                            lineHeight: 22,
                                            hug: true,
                                            onPoint: true,
                                            oneLine: true,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                Semantics(
                                  label: 'اسم الإعداد',
                                  child: TextField(
                                    key: const ValueKey('hz-set-name'),
                                    controller: _name,
                                    focusNode: _nameFocus,
                                    onChanged: (_) => setState(() {}),
                                    onSubmitted: (_) => _saveSet(),
                                    textInputAction: TextInputAction.done,
                                    maxLength: 30,
                                    maxLengthEnforcement: MaxLengthEnforcement.enforced,
                                    textDirection: TextDirection.rtl,
                                    cursorColor: c.ink,
                                    style: ui.copyWith(fontSize: 15, height: 22 / 15),
                                    decoration: const InputDecoration.collapsed(hintText: null).copyWith(counterText: ''),
                                  ),
                                ),
                              ],
                            ),
                          );
                          final buttons = [
                            const SizedBox(width: 6),
                            PlainButton('حفظ', key: const ValueKey('hz-set-save'), colors: c, onTap: _saveSet),
                            if (_set != null) ...[const SizedBox(width: 6), PlainButton('حذف', key: const ValueKey('hz-set-del'), colors: c, onTap: _deleteSet)],
                          ];
                          // (on a wide window all of it stands on one row)
                          if (box.maxWidth >= 430) {
                            return Row(
                              children: [
                                label,
                                const SizedBox(width: 6),
                                Expanded(
                                  child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 210), child: choose),
                                ),
                                const SizedBox(width: 6),
                                Expanded(child: name),
                                ...buttons,
                              ],
                            );
                          }
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  label,
                                  const SizedBox(width: 6),
                                  Flexible(child: SizedBox(width: 210, child: choose)),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Expanded(child: name),
                                  ...buttons,
                                ],
                              ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 20),
                      _Box(
                        legend: 'المقطع',
                        colors: c,
                        second: first,
                        rows: [
                          (
                            'السورة',
                            select('surah', 'السورة', [for (final s in meta.surahs.values) ('${s.number}', '${ar(s.number)}. ${s.name}')], '${hz.surah}', (v) {
                              final s = int.parse(v);
                              _from.text = '1';
                              _to.text = '${meta.surahs[s]!.ayahs}';
                              _change(hz.copyWith(surah: s, from: 1, to: meta.surahs[s]!.ayahs));
                            }),
                          ),
                          ('من الآية', Align(alignment: AlignmentDirectional.centerStart, child: number('from'))),
                          (
                            'إلى الآية',
                            Row(
                              children: [
                                number('to'),
                                const SizedBox(width: 6),
                                ExactText(
                                  maxWords,
                                  key: const ValueKey('hz-max'),
                                  style: ui.copyWith(fontSize: 12, color: c.muted),
                                  lineHeight: 18,
                                  hug: true,
                                  onPoint: true,
                                  oneLine: true,
                                ),
                              ],
                            ),
                          ),
                          (
                            'مقدار ما يُلقَّن كل مرة',
                            select('unit', 'مقدار ما يُلقَّن كل مرة', units, unit, (v) => _change(hz.copyWith(unit: v == 'g' ? 0 : int.parse(v))), without: {if (_phrases != true) 'g'}),
                          ),
                        ],
                        under: [
                          ExactText('القارئ', style: ui.copyWith(fontSize: 14), lineHeight: 21, onPoint: true),
                          const SizedBox(height: 8),
                          ReciterButton(
                            key: const ValueKey('hz-reciter'),
                            reciter: rec,
                            timed: rec == null ? '' : _timed(rec),
                            colors: c,
                            onTap: () => widget.onReciters(_list!, hz.reciter, _timed, (id) => _change(_hz.copyWith(reciter: id))),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      _Box(
                        legend: 'عدد المرات',
                        colors: c,
                        second: 210,
                        rows: [
                          ('تلقين المقطع منفردًا', Align(alignment: AlignmentDirectional.centerStart, child: number('r1'))),
                          (
                            'وصله بما قبله',
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: number('r2', off: hz.link == TikrarKind.plain || hz.link == TikrarKind.cumulative),
                            ),
                          ),
                          (
                            'سرد الكل في الختام',
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: number('r3', off: hz.link == TikrarKind.plain),
                            ),
                          ),
                          ('نوع التكرار', select('link', 'نوع التكرار', _links, hz.link.name, (v) => _change(hz.copyWith(link: Hz.kindOf(v))))),
                        ],
                        under: [
                          // an example of the kind chosen
                          Transform.translate(
                            offset: const Offset(0, -2),
                            child: Semantics(
                              liveRegion: true,
                              label: 'مثال بثلاثة مقاطع: ${hifzKinds[hz.link]}',
                              excludeSemantics: true,
                              child: SizedBox(
                                height: 20.1,
                                child: OverflowBox(
                                  alignment: AlignmentDirectional.topStart,
                                  minHeight: 0,
                                  maxHeight: 22.1,
                                  child: Row(
                                    children: [
                                      ExactText('مثال بثلاثة مقاطع: ', style: ui.copyWith(fontSize: 13, color: c.muted), lineHeight: 22.1, hug: true, onPoint: true, oneLine: true),
                                      Flexible(
                                        child: ExactText(
                                          hifzKinds[hz.link]!,
                                          key: const ValueKey('hz-kind-eg'),
                                          style: ui.copyWith(fontSize: 13, fontWeight: FontWeight.w600),
                                          lineHeight: 22.1,
                                          hug: true,
                                          onPoint: true,
                                          oneLine: true,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      _Box(
                        legend: 'الترديد',
                        colors: c,
                        second: 210,
                        rows: [
                          ('الطريقة', select('mode', 'الطريقة', _modes, hz.mode, (v) => _change(hz.copyWith(mode: v)))),
                          ('مهلة الترديد بعد كل مرة', select('gap', 'مهلة الترديد بعد كل مرة', _gaps, hz.gap, (v) => _change(hz.copyWith(gap: v)), off: hz.mode != 'repeat')),
                          (
                            'إخفاء الآيات وقت الترديد',
                            Align(
                              alignment: AlignmentDirectional.centerEnd,
                              child: Semantics(
                                checked: hz.hide,
                                enabled: hz.mode != 'listen',
                                label: 'إخفاء الآيات وقت الترديد',
                                excludeSemantics: true,
                                child: GestureDetector(
                                  key: const ValueKey('hz-hide'),
                                  behavior: HitTestBehavior.opaque,
                                  onTap: hz.mode == 'listen' ? null : () => _change(hz.copyWith(hide: !hz.hide)),
                                  child: Opacity(
                                    opacity: hz.mode == 'listen' ? .45 : 1,
                                    child: Padding(
                                      padding: const EdgeInsets.fromLTRB(4, 3, 3, 3),
                                      child: OnPoint(
                                        child: CustomPaint(size: const Size(18, 18), painter: CheckSign(hz.hide, c)),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          ('سرعة التلاوة في الحفظ', select('speed', 'سرعة التلاوة في الحفظ', _speeds, hz.speed, (v) => _change(hz.copyWith(speed: v)))),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // how long the session will take, and the button that starts it
            Container(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: c.line)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Semantics(
                        liveRegion: true,
                        child: ExactText(
                          _noList ? 'تعذّر الاتصال بفنار لجلب القرّاء. تحقق من الاتصال ثم أعد فتح النافذة.' : _est,
                          key: const ValueKey('hz-est'),
                          style: ui.copyWith(fontSize: 12, color: c.muted),
                          lineHeight: 18,
                          onPoint: true,
                        ),
                      ),
                    ),
                  ),
                  if (_untimed) ...[const SizedBox(width: 8), PlainButton('استمع إلى السورة', key: const ValueKey('hz-listen'), colors: c, side: 14, onTap: () => _start(listen: true))],
                  const SizedBox(width: 8),
                  PlainButton('ابدأ الحفظ', key: const ValueKey('hz-start'), colors: c, main: true, side: 14, off: !_ready, onTap: _start),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The window's content, counted from the window's own top: what does not scroll (the foot) is set on whole points
/// of it, as a browser sets it.
class _Whole extends StatelessWidget {
  const _Whole({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => PointOrigin(
    pixelRatio: MediaQuery.devicePixelRatioOf(context),
    viewport: double.infinity,
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
  );
}

/// One of the form's boxes (a web page's fieldset): a line round it with its name set into the line at the top, and
/// rows of a name and what it sets; [under] takes the whole width beneath the rows.
class _Box extends StatelessWidget {
  const _Box({required this.legend, required this.colors, required this.second, required this.rows, this.under = const []});
  final String legend;
  final MobinColors colors;

  /// The width of the second column (what the names set).
  final double second;
  final List<(String, Widget)> rows;
  final List<Widget> under;

  @override
  Widget build(BuildContext context) {
    final c = colors, ui = TextStyle(fontFamily: windowFace, color: c.ink, fontWeight: FontWeight.w400);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final name = TextPainter(
      text: TextSpan(text: legend, style: DefaultTextStyle.of(context).style.merge(ui.copyWith(fontSize: 12))),
      textDirection: TextDirection.rtl,
    )..layout();
    final wide = name.width + 12;
    name.dispose();
    return Semantics(
      container: true,
      label: legend,
      child: EdgesOnPoint(
        ground: (canvas, box) {
          // the line begins at the middle of the name's height, and is broken where the name stands
          final top = box.top + (9 * dpr).roundToDouble() / dpr;
          final edge = RRect.fromRectAndRadius(Rect.fromLTRB(box.left, top, box.right, box.bottom), const Radius.circular(10));
          canvas.save();
          canvas.clipRect(Rect.fromLTWH(box.right - 13 - wide, box.top, wide, 18), clipOp: ClipOp.difference);
          canvas.drawDRRect(edge, edge.deflate(1), Paint()..color = c.line);
          canvas.restore();
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 19),
              child: ExcludeSemantics(
                child: ExactText(legend, style: ui.copyWith(fontSize: 12, color: c.muted), lineHeight: 18, onPoint: true, oneLine: true),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(13, 10, 13, 11),
              // (the names keep 84 at least, the width they have on a phone 390 wide: on a narrower one the choices give
              // way, else the names stood one word a line, «إخفاء / الآيات / وقت / الترديد» (Ahmad, 19 Dec))
              child: LayoutBuilder(
                builder: (context, box) {
                  final col = math.max(0.0, math.min(second, box.maxWidth - 12 - 84));
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (i, (words, what)) in rows.indexed) ...[
                        if (i > 0) const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(child: ExactText(words, style: ui.copyWith(fontSize: 14), lineHeight: 21, onPoint: true)),
                            const SizedBox(width: 12),
                            SizedBox(width: col, child: what),
                          ],
                        ),
                      ],
                      if (under.isNotEmpty) const SizedBox(height: 8),
                      ...under,
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// «كيف أستفيد من التكرار المتقاطع؟»: the method in a few words, an example, and the steps (the web app's #hzguide).
class HifzGuide extends StatelessWidget {
  const HifzGuide({super.key, required this.colors, required this.onClose});
  final MobinColors colors;
  final VoidCallback onClose;

  static const idea =
      'لا تحفظ الآيات متفرقة ثم تجمعها في النهاية، بل كلما حفظت مقطعًا جديدًا وصلته فورًا بما قبله، فيثبت الجديد ويُراجَع القديم في الوقت نفسه، ولا تنقطع عندك مواضع الانتقال بين الآيات.';
  static const example = [
    'الآية ١ وحدها، مرات (تلقين).',
    'الآية ٢ وحدها، مرات، ثم الآيتان ١–٢ معًا (وصل).',
    'الآية ٣ وحدها، مرات، ثم الآيات ١–٣ معًا (وصل).',
    'في الختام: سرد المقطع كله من أوله إلى آخره.',
  ];
  static const steps = [
    ('اختر المقطع:', ' السورة، ومن أي آية إلى أي آية، والقارئ.'),
    ('حدّد مقدار التلقين:', ' آية آية للمبتدئ أو للآيات الطويلة، وآيتان أو أكثر للآيات القصيرة.'),
    ('اضبط عدد المرات', ' لكل مرحلة: التلقين منفردًا، الوصل بما قبله، سرد الكل. زدها إن كان الحفظ جديدًا عليك، وضع صفرًا لمرحلة لا تريدها.'),
    (
      'اختر نوع التكرار:',
      ' «اعتيادي» يكرّر كل مقطع ثم ينتقل إلى التالي دون عودة. «تراكمي» يفعل ذلك ثم يجمع المقاطع كلها في الختام. «بالوصل» يوصل كل مقطع جديد من أول المقطع (١، ٢، ١–٢، ٣، ١–٣). «عميق» يوصل الجديد بما قبله خطوة خطوة حتى أول المقطع (٣، ثم ٢–٣، ثم ١–٣): أطولها وقتًا وأمتنها ربطًا. «تراكمي بالربط» يوصل كل مقطع جديد بالمقطع الذي قبله فقط (١–٢، ثم ٢–٣) ثم يجمع المقاطع كلها في الختام. ويظهر تحت القائمة مثال لما يختار.',
    ),
    (
      'اختر «أستمع ثم أردّد»:',
      ' يتلو القارئ ثم يترك لك مهلة لتردّد بصوتك. وإن اخترت في «الطريقة» «بالتناوب» سمعك التطبيق بنموذج قرآن لاب على جهازك، فإذا قرأت المقطع وسكتّ أكمل الشيخ، فتتناوبان القراءة. فعّل «إخفاء الآيات وقت الترديد» لتختبر نفسك من غير نظر.',
    ),
    ('اضغط «ابدأ الحفظ»', ' وتابع؛ المدة التقديرية للجلسة تظهر بجانب الزر.'),
  ];
  static const advice = 'نصائح: ابدأ بمقطع قصير (خمس آيات مثلًا)، وردّد بصوت مسموع لا في نفسك، ولا تنتقل إلى مقطع جديد حتى تسرد الحالي من غير نظر، وأعد جلسة الأمس قبل البدء بجديد اليوم.';

  @override
  Widget build(BuildContext context) {
    final c = colors, ui = TextStyle(fontFamily: windowFace, color: c.ink, fontWeight: FontWeight.w400, fontSize: 15);
    const bold = TextStyle(fontWeight: FontWeight.w700);
    Widget lines(List<InlineSpan> of, double line) => Text.rich(
      TextSpan(children: of),
      style: ui.copyWith(height: line / 15, leadingDistribution: TextLeadingDistribution.even),
      strutStyle: StrutStyle(fontFamily: windowFace, fontSize: 15, height: line / 15, leadingDistribution: TextLeadingDistribution.even, forceStrutHeight: true),
    );
    Widget list(List<List<InlineSpan>> items) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, item) in items.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 22,
                  child: Text(
                    '.${i + 1}',
                    textDirection: TextDirection.ltr,
                    textAlign: TextAlign.left,
                    style: ui.copyWith(height: 28.5 / 15, leadingDistribution: TextLeadingDistribution.even),
                    strutStyle: const StrutStyle(fontFamily: windowFace, fontSize: 15, height: 28.5 / 15, leadingDistribution: TextLeadingDistribution.even, forceStrutHeight: true),
                  ),
                ),
                Expanded(child: lines(item, 28.5)),
              ],
            ),
          ),
      ],
    );
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      label: 'كيف أستفيد من التكرار المتقاطع',
      explicitChildNodes: true,
      child: Container(
        decoration: windowFrame(c),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            WindowTop(
              title: 'الحفظ بالتكرار المتقاطع',
              sub: 'كيف تعمل الطريقة وكيف تستفيد منها',
              colors: c,
              buttons: [CornerButton(key: const ValueKey('hzg-close'), sign: '×', label: 'إغلاق', colors: c, onTap: onClose)],
            ),
            Expanded(
              child: SingleChildScrollView(
                key: const ValueKey('hzg-body'),
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    lines([const TextSpan(text: 'الفكرة:', style: bold), const TextSpan(text: ' $idea')], 22),
                    const SizedBox(height: 18),
                    lines([const TextSpan(text: 'مثال على ثلاث آيات:', style: bold)], 22),
                    const SizedBox(height: 14),
                    list([
                      for (final x in example) [TextSpan(text: x)],
                    ]),
                    const SizedBox(height: 20),
                    lines([const TextSpan(text: 'الخطوات:', style: bold)], 22),
                    const SizedBox(height: 14),
                    list([
                      for (final (head, rest) in steps) [TextSpan(text: head, style: bold), TextSpan(text: rest)],
                    ]),
                    const SizedBox(height: 20),
                    ExactText(advice, style: ui.copyWith(fontSize: 12, color: c.muted), lineHeight: 18),
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: c.line)),
              ),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: PlainButton('فهمت، لنبدأ', key: const ValueKey('hzg-ok'), colors: c, main: true, side: 14, onTap: onClose),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
