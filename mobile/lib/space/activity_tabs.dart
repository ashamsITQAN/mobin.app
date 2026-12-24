// «الجلسات» و«الختمة» و«خريطة الحفظ» و«الإحصاءات» in «مساحتي»: the reader's sittings of recitation, their khatmas,
// the map of what was recited from memory, and the counts of a period, as the web app draws them (public/index.html:
// paintActivity).
part of 'space_window.dart';

const _naskh = 'Amiri';

/// «٣ آيات» and its kin, as the web app counts them.
String ayatWord(int n) =>
    '${ar(n)} ${n > 10
        ? 'آية'
        : n > 2
        ? 'آيات'
        : n == 2
        ? 'آيتان'
        : 'آية'}';

/// «٨:٠٠ م» (the browser's ar-EG hour and minutes).
String fmtTime(int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms), h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '${ar(h)}:${ar(d.minute.toString().padLeft(2, '0'))} ${d.hour < 12 ? 'ص' : 'م'}';
}

int _acDay(int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  return d.year * 10000 + d.month * 100 + d.day;
}

int _spanCount(List r) => r.fold(0, (t, x) => t + ((x as List)[1] as num).toInt() - (x[0] as num).toInt() + 1);

mixin _ActivityTabs on State<SpaceWindow>, _GoalsTab {
  Widget _resume(String kind, MobinIcon icon, String name, AyahRow row, int g);
  int _resumeAt(String kind, Ayat rows, List<Map<String, dynamic>> sessions);

  String _logKind = 'all', _period = 'week', _kh = 'read';
  final _showKh = {'done': true, 'part': true, 'none': false};
  final _openFlags = <String>{};
  List<int>? _letters;
  bool _lettersAsked = false;

  int get _nowAc => (widget.now ?? DateTime.now()).millisecondsSinceEpoch;

  // ---------- the pieces ----------

  /// The web app's .seg: choices side by side in one frame, the chosen one filled.
  Widget _seg(List<(String, String)> choices, String chosen, ValueChanged<String> onPick, {String group = ''}) => Container(
    decoration: BoxDecoration(
      border: Border.all(color: c.line),
      borderRadius: BorderRadius.circular(8),
    ),
    clipBehavior: Clip.antiAlias,
    child: SizedBox(
      height: 33,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, (v, t)) in choices.indexed)
            Expanded(
              flex: 100 + t.length * 8, // (each as wide as its words and a share of the rest, as flex: 1 1 auto)
              child: Semantics(
                button: true,
                selected: v == chosen,
                label: t,
                excludeSemantics: true,
                child: GestureDetector(
                  key: ValueKey('seg-$group-$v'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => onPick(v)),
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: v == chosen ? c.accent : c.paper,
                      border: i > 0 ? BorderDirectional(start: BorderSide(color: c.line)) : null,
                    ),
                    child: ExactText(t, style: _ui.copyWith(fontSize: 13, color: v == chosen ? const Color(0xFFFFFFFF) : c.ink), lineHeight: 19, hug: true, oneLine: true),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );

  /// A muted note (p.note): 12 on lines of 18, 2 above it.
  Widget _note(String words) => Padding(
    padding: const EdgeInsets.only(top: 2),
    child: ExactText(words, style: _ui.copyWith(fontSize: 12, color: c.muted), lineHeight: 18),
  );

  /// A heading of the tab (h3): 14 above it, 6 under.
  Widget _h3(String words) => Padding(
    padding: const EdgeInsets.only(top: 14, bottom: 6),
    child: ExactText(
      words,
      style: _ui.copyWith(fontSize: 14, color: c.muted, fontWeight: FontWeight.w600),
      lineHeight: 21,
    ),
  );

  /// A row of the lists (.ac-list li).
  Widget _item(List<Widget> children, {Key? key}) => Container(
    key: key,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: c.paper,
      border: Border.all(color: c.line),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
  );

  /// A list's rows, 6 apart.
  Widget _items(List<Widget> rows) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, r) in rows.indexed) ...[if (i > 0) const SizedBox(height: 6), r],
    ],
  );

  /// A row's head: the name in the naskh at the start, a smaller word at the end.
  Widget _top(String name, Widget end) => Row(
    crossAxisAlignment: CrossAxisAlignment.baseline,
    textBaseline: TextBaseline.alphabetic,
    children: [
      Expanded(
        child: ExactText(
          name,
          style: _ui.copyWith(fontFamily: _naskh, fontSize: 17, fontWeight: FontWeight.w700),
          lineHeight: 30,
        ),
      ),
      const SizedBox(width: 10),
      end,
    ],
  );

  /// A muted small line of a row (12.5 in the row's lines of 22).
  Widget _muted(String words) => Transform.translate(
    offset: const Offset(0, 1),
    child: ExactText(words, style: _ui.copyWith(fontSize: 12.5, color: c.muted), lineHeight: 22),
  );

  Widget _btn(String name, VoidCallback onTap, {Key? key}) => Semantics(
    key: key,
    button: true,
    label: name,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 27,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: c.paper,
          border: Border.all(color: c.line),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Center(widthFactor: 1, child: ExactText(name, style: _ui.copyWith(fontSize: 12.5), lineHeight: 19, hug: true, oneLine: true)),
      ),
    ),
  );

  String _span(Ayat rows, List r) {
    String name(int g) => '${widget.meta.surahs[rows.rows[g].surah]!.name} ${ar(rows.rows[g].ayah)}';
    final a = ((r.first as List)[0] as num).toInt(), b = ((r.last as List)[1] as num).toInt();
    if (a >= rows.rows.length || b >= rows.rows.length) return '';
    return rows.rows[a].surah == rows.rows[b].surah ? '${name(a)}${b > a ? '–${ar(rows.rows[b].ayah)}' : ''}' : '${name(a)} – ${name(b)}';
  }

  // ---------- «الجلسات» ----------
  /// The sessions kept with a recording on this device, and the ones being heard now.
  Set<String> _recs = {};
  final _hearing = <String>{};
  Future<void> _readRecs() async {
    final got = await widget.soundFiles?.recordings() ?? <String>{};
    if (mounted) setState(() => _recs = got);
  }

  int _g(List r, bool end) => (((end ? r.last : r.first) as List)[end ? 1 : 0] as num).toInt();

  // (the web app's recName: the surah when it is whole, else its ayat)
  String _recName(Ayat rows, List r) {
    final a = rows.rows[_g(r, false)], b = rows.rows[_g(r, true)];
    bool whole(int g, bool end) {
      final n = g + (end ? 1 : -1);
      return n < 0 || n >= rows.rows.length || rows.rows[n].surah != rows.rows[g].surah;
    }

    final fa = whole(_g(r, false), false), fb = whole(_g(r, true), true);
    String sn(int s) => 'سورة ${widget.meta.surahs[s]!.name}';
    if (a.surah == b.surah) return fa && fb ? sn(a.surah) : (a.ayah == b.ayah ? '${sn(a.surah)} آية ${ar(a.ayah)}' : '${sn(a.surah)} من آية ${ar(a.ayah)} إلى آية ${ar(b.ayah)}');
    return fa && fb ? 'من ${sn(a.surah)} إلى ${sn(b.surah)}' : 'من ${sn(a.surah)} آية ${ar(a.ayah)} إلى ${sn(b.surah)} آية ${ar(b.ayah)}';
  }

  Future<void> _recShare(Ayat rows, Map<String, dynamic> x) async {
    final f = widget.soundFiles?.recording('${x['t']}');
    if (f == null || !await f.exists()) return widget.onToast?.call('لم يُعثر على التسجيل.');
    await widget.sender?.send(await f.readAsBytes(), '${_recName(rows, x['r'] as List)}.m4a', 'audio/mp4');
  }

  /// The order of the mushaf: where each sitting begins, then where it ends, then the oldest first.
  int _byMushaf(Map<String, dynamic> a, Map<String, dynamic> b) {
    final ra = a['r'] as List, rb = b['r'] as List;
    final d = _g(ra, false) - _g(rb, false), e = _g(ra, true) - _g(rb, true);
    return d != 0 ? d : (e != 0 ? e : ((a['t'] as num) - (b['t'] as num)).toInt());
  }

  // ---------- the recorded khatma's recordings ----------
  // Heard where the reader meets the khatma and not only in «الجلسات» (Ahmad, 25 Dec 2026: «الختمة المسجلة لا يمكن الاستماع
  // لمفرداتها إلا من تبويب الجلسات»): the sittings read aloud with the words shown that kept a recording on this device, in
  // the order of the mushaf (the web app's recKept, recOver and recBox). A box is a folded list of them: one is heard at
  // a time in the whole window, and the next of its list follows by itself when it ends.
  final _openRecs = <String>{};
  (String, String)? _recOn;

  List<Map<String, dynamic>> _recKept(Ayat rows, List<Map<String, dynamic>> all) => [
    for (final x in all)
      if (x['k'] == 'r' && _recs.contains('${x['t']}') && _g(x['r'] as List, true) < rows.rows.length) x,
  ]..sort(_byMushaf);

  List<Map<String, dynamic>> _recOver(List<Map<String, dynamic>> kept, int a, int b) => [
    for (final x in kept)
      if ((x['r'] as List).any((r) => ((r as List)[0] as num) <= b && (r[1] as num) >= a)) x,
  ];

  Widget _recBox(String box, Ayat rows, List<Map<String, dynamic>> list, String title) {
    final open = _openRecs.contains(box), words = '$title (${ar(list.length)})';
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: open,
            label: words,
            excludeSemantics: true,
            child: GestureDetector(
              key: ValueKey('recs-$box'),
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() {
                if (!open) {
                  _openRecs.add(box);
                } else {
                  _openRecs.remove(box);
                  if (_recOn?.$1 == box) _recOn = null;
                }
              }),
              child: Row(
                children: [
                  CustomPaint(size: const Size(13 * .55 + 6, 19), painter: _Disclosure(c.accent, open)),
                  Expanded(
                    child: ExactText(words, style: _ui.copyWith(fontSize: 13, color: c.accent), lineHeight: 19),
                  ),
                ],
              ),
            ),
          ),
          if (open)
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(22, 6, 0, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, x) in list.indexed) ...[if (i > 0) const SizedBox(height: 4), ..._recRow(box, rows, list, i, x)],
                ],
              ),
            ),
        ],
      ),
    );
  }

  List<Widget> _recRow(String box, Ayat rows, List<Map<String, dynamic>> list, int i, Map<String, dynamic> x) {
    final t = (x['t'] as num).toInt(), id = '$t';
    return [
      ExactText(
        _recName(rows, x['r'] as List),
        style: _ui.copyWith(fontFamily: _naskh, fontSize: 15, fontWeight: FontWeight.w700),
        lineHeight: 26,
      ),
      _muted('${fmtDate(t)}، ${fmtTime(t)} · ${spanOfTime((x['d'] as num? ?? 0).toInt())}'),
      const SizedBox(height: 2),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          _btn('تشغيل', () => setState(() => _recOn = (box, id)), key: ValueKey('recs-play-$box-$id')),
          _btn('مشاركة', () => _recShare(rows, x), key: ValueKey('recs-share-$box-$id')),
        ],
      ),
      if (_recOn == (box, id) && widget.sounds != null)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: SoundBar(
            key: ValueKey('recs-sound-$box-$id'),
            path: widget.soundFiles!.recording(id)!.path,
            sounds: widget.sounds!,
            colors: c,
            autoplay: true,
            onEnded: () {
              if (i + 1 < list.length && _recOn == (box, id)) setState(() => _recOn = (box, '${list[i + 1]['t']}'));
            },
          ),
        ),
    ];
  }

  /// The recordings kept over the ayat [a] to [b] as a box, or nothing when there is none (a wird of the plan).
  @override
  Widget? _recsOver(String box, Ayat? rows, List<Map<String, dynamic>> all, int a, int b, String title) {
    if (rows == null) return null;
    final list = _recOver(_recKept(rows, all), a, b);
    return list.isEmpty ? null : _recBox(box, rows, list, title);
  }

  List<Widget> _log(Ayat rows, List<Map<String, dynamic>> all) {
    // «التسجيلات»: only the sessions kept with a recording, in the order of the mushaf (where each begins, then where it
    // ends, then the oldest first), not by date (Ahmad, 15 Dec 2026)
    final shown = _logKind == 'rec'
        ? ([
            for (final x in all)
              if (_recs.contains('${x['t']}')) x,
          ]..sort(_byMushaf))
        : [
            for (final x in all)
              if (_logKind == 'all' || x['k'] == _logKind) x,
          ];
    return [
      _seg(const [('all', 'الكل'), ('h', 'تسميع'), ('r', 'قراءة'), ('rec', 'التسجيلات')], _logKind, (v) => _logKind = v, group: 'log'),
      // (10 above the list, and the window's own 10 between its parts)
      Padding(
        padding: const EdgeInsets.only(top: 10),
        child: _items([
          if (_logKind == 'rec' && shown.isNotEmpty) _item([_muted('مرتّبة بترتيب المصحف: بالسورة ثم الآية التي بدأت منها الجلسة.')]),
          if (shown.isEmpty)
            _item([
              ExactText(
                _logKind == 'rec'
                    ? 'لا تسجيلات محفوظة على هذا الجهاز بعد. فعّل «تسجيل جلساتي على هذا الجهاز» من الإعدادات ← «التسميع والتلاوة»، واقرأ في الجلسة آية كاملة على الأقل.'
                    : 'لا جلسات من هذا النوع بعد.',
                style: _ui.copyWith(fontSize: 15),
                lineHeight: 22,
              ),
            ]),
          for (final x in shown.take(300)) _session(rows, x),
        ]),
      ),
    ];
  }

  Widget _session(Ayat rows, Map<String, dynamic> x) {
    final r = x['r'] as List, n = _spanCount(r), t = (x['t'] as num).toInt(), id = '$t';
    final f = x['f'] is List ? (x['f'] as List).length : 0, fl = x['fl'] is List ? x['fl'] as List : const [];
    final words = StringBuffer('${ayatWord(n)} · ${spanOfTime((x['d'] as num? ?? 0).toInt())} · ${fmtDate(t)}، ${fmtTime(t)}');
    if ((x['w'] as num? ?? 0) > 0) words.write(' · ${ar(x['w'] as num)} تنبيه خروج عن الموضع');
    if ((x['h'] as num? ?? 0) > 0) words.write(' · لُقّنت ${ar(x['h'] as num)} مرة');
    if ((x['j'] as num? ?? 0) > 0) words.write(' · فُحصت ${ar(x['j'] as num)} آية، ومواضع للمراجعة: ${ar(f)}');
    final g0 = ((r.first as List)[0] as num).toInt();
    final open = _openFlags.contains(id);
    return _item(key: ValueKey('session-$id'), [
      _top(
        _span(rows, r),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
          decoration: BoxDecoration(
            border: Border.all(color: c.line),
            borderRadius: BorderRadius.circular(999),
          ),
          child: ExactText(x['k'] == 'h' ? 'تسميع' : 'قراءة', style: _ui.copyWith(fontSize: 12, color: c.muted), lineHeight: 18, hug: true, oneLine: true),
        ),
      ),
      _muted(words.toString()),
      const SizedBox(height: 6),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          _btn('افتح الموضع', () {
            if (g0 < rows.rows.length) widget.onJump(rows.rows[g0].page, rows.rows[g0].key);
          }, key: ValueKey('session-open-$id')),
          _btn('حذف', () {
            widget.mine.deleteSession(t);
            if (_recs.remove(id)) unawaited(widget.soundFiles?.recording(id)?.delete().catchError((Object _) => File('')));
            setState(() {});
          }, key: ValueKey('session-del-$id')),
          if (_recs.contains(id)) ...[
            if (!_hearing.contains(id)) _btn('تشغيل التسجيل', () => setState(() => _hearing.add(id)), key: ValueKey('session-play-$id')),
            _btn('مشاركة', () => _recShare(rows, x), key: ValueKey('session-share-$id')),
          ],
        ],
      ),
      if (_hearing.contains(id) && widget.sounds != null)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: SoundBar(key: ValueKey('session-sound-$id'), path: widget.soundFiles!.recording(id)!.path, sounds: widget.sounds!, colors: c, autoplay: true),
        ),
      if (fl.isNotEmpty) ...[
        const SizedBox(height: 6),
        Semantics(
          button: true,
          expanded: open,
          label: 'مواضع المراجعة في هذه الجلسة وسبب كل موضع (${ar(fl.length)})',
          excludeSemantics: true,
          child: GestureDetector(
            key: ValueKey('session-flags-$id'),
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => open ? _openFlags.remove(id) : _openFlags.add(id)),
            child: Row(
              children: [
                CustomPaint(size: const Size(13 * .55 + 6, 19), painter: _Disclosure(c.accent, open)),
                Expanded(
                  child: ExactText('مواضع المراجعة في هذه الجلسة وسبب كل موضع (${ar(fl.length)})', style: _ui.copyWith(fontSize: 13, color: c.accent), lineHeight: 19),
                ),
              ],
            ),
          ),
        ),
        if (open) ...[
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(22, 6, 0, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, e) in fl.indexed)
                  if (e is List && e.length >= 5) ...[if (i > 0) const SizedBox(height: 4), _flagRow(rows, e)],
              ],
            ),
          ),
          ExactText('هذه مواضع يشير إليها النموذج الآلي للمراجعة، وليست حكمًا على التلاوة؛ والمرجع فيها شيخك.', style: _ui.copyWith(fontSize: 12.5, color: c.muted), lineHeight: 22),
        ],
      ],
    ]);
  }

  Widget _flagRow(Ayat rows, List e) {
    final q = '${e[0]}'.split(':');
    final why = e[1] == 'word' ? 'قد تحتاج هذه الكلمة مراجعة: ما سُمع لا يوافقها تمامًا.' : 'قد يحتاج مراجعة · ${flagNames[e[1]] ?? e[1]}: سُمع «${e[3]}» وفي الآية «${e[2]}».';
    final row = q.length >= 2 ? rows.rows.where((r) => r.surah == int.tryParse(q[0]) && r.ayah == int.tryParse(q[1])).firstOrNull : null;
    return _item([
      Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '${e[4]}',
              style: const TextStyle(fontFamily: _naskh, fontSize: 17, fontWeight: FontWeight.w700),
            ),
            TextSpan(
              text: ' ${q.isNotEmpty ? widget.meta.surahName(int.tryParse(q[0]) ?? 1) : ''} ${q.length > 1 ? ar(q[1]) : ''} · الكلمة ${q.length > 2 ? ar(q[2]) : ''} — $why ',
              style: TextStyle(fontSize: 12.5, color: c.muted),
            ),
            if (row != null) WidgetSpan(alignment: PlaceholderAlignment.middle, child: _btn('اذهب', () => widget.onJump(row.page, row.key))),
          ],
        ),
        style: _ui.copyWith(height: 29 / 15),
      ),
    ]);
  }

  // ---------- «الإحصاءات» ----------
  List<Widget> _stats(Ayat rows, List<Map<String, dynamic>> all) {
    if (!_lettersAsked) {
      _lettersAsked = true;
      unawaited(
        widget.ayat.letters().then((v) {
          if (mounted && v != null) setState(() => _letters = v);
        }),
      );
    }
    final now = _nowAc, today = DateTime.fromMillisecondsSinceEpoch(now);
    final from = switch (_period) {
      'day' => DateTime(today.year, today.month, today.day).millisecondsSinceEpoch,
      'week' => now - 7 * day,
      'month' => now - 30 * day,
      'year' => now - 365 * day,
      _ => 0,
    };
    final inP = [
      for (final x in all)
        if ((x['t'] as num) >= from) x,
    ];
    final days = {for (final x in all) _acDay((x['t'] as num).toInt())};
    var streak = 0;
    for (var t = now; days.contains(_acDay(t)) || (streak == 0 && t == now && days.contains(_acDay(now - day))); t -= day) {
      if (days.contains(_acDay(t))) {
        streak++;
      } else if (t != now) {
        break;
      }
    }
    final cards = <(String, String)>[
      (spanOfTime(inP.fold<int>(0, (t, x) => t + (x['d'] as num? ?? 0).toInt())), 'زمن التلاوة'),
      (ar(inP.fold<int>(0, (t, x) => t + _spanCount(x['r'] as List))), 'آيات تمت تلاوتها'),
    ];
    final letters = _letters;
    if (letters != null) {
      var n = 0;
      for (final x in inP) {
        for (final r in x['r'] as List) {
          for (var g = ((r as List)[0] as num).toInt(); g <= (r[1] as num).toInt(); g++) {
            if (g < letters.length) n += letters[g];
          }
        }
      }
      cards.add((ar(n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',')).replaceAll(',', '٬'), 'حروف مقروءة'));
    }
    final act = widget.mine.activity;
    cards.addAll([
      (ar(inP.length), 'عدد الجلسات'),
      (ar(inP.where((x) => x['k'] == 'h').length), 'جلسات تسميع (مع الإخفاء)'),
      (ar(streak), 'أيام متتالية'),
      (ar(act['rn'] as num? ?? 0), 'ختمات التلاوة'),
      (ar((act['kh'] is Map ? (act['kh'] as Map)['n'] as num? : null) ?? 0), 'ختمات صوتية'),
      (ar(widget.mine.listening['n'] as num? ?? 0), 'ختمات السماع'),
    ]);
    final rep = <int, int>{};
    for (final x in inP) {
      for (final r in x['r'] as List) {
        for (var g = ((r as List)[0] as num).toInt(); g <= (r[1] as num).toInt() && g < rows.rows.length; g++) {
          rep[g] = (rep[g] ?? 0) + 1;
        }
      }
    }
    final most = [
      for (final e in rep.entries)
        if (e.value > 1) e,
    ]..sort((x, y) => y.value != x.value ? y.value - x.value : x.key - y.key);
    cards.add((ar(most.length), 'آيات تكررت قراءتها'));
    for (final (k, t) in const [('r', 'أطول جلسة قراءة'), ('h', 'أطول جلسة تسميع')]) {
      Map<String, dynamic>? long;
      for (final x in inP) {
        if (x['k'] == k && (long == null || (x['d'] as num) > (long['d'] as num))) long = x;
      }
      cards.add((long == null ? '—' : spanOfTime((long['d'] as num).toInt()), t));
    }
    final mins = <(int, int)>[
      for (var i = 6; i >= 0; i--) (now - i * day, (all.where((x) => _acDay((x["t"] as num).toInt()) == _acDay(now - i * day)).fold<int>(0, (t, x) => t + (x['d'] as num? ?? 0).toInt()) / 60).round()),
    ];
    final top = mins.fold(1, (m, x) => math.max(m, x.$2));
    String name(int g) => '${widget.meta.surahs[rows.rows[g].surah]!.name} ${ar(rows.rows[g].ayah)}';
    return [
      _seg(const [('day', 'اليوم'), ('week', 'الأسبوع'), ('month', 'الشهر'), ('year', 'السنة'), ('all', 'الكل')], _period, (v) => _period = v, group: 'period'),
      if (all.isEmpty) _empty('لا يوجد نشاط مسجَّل بعد. اضغط «تسميع» في الشريط العلوي واقرأ، فتُسجَّل الجلسة هنا عند انتهائها.'),
      _h3('في هذه المدة'),
      LayoutBuilder(
        builder: (context, box) {
          final cols = math.max(1, ((box.maxWidth + 8) / (150 + 8)).floor()), w = (box.maxWidth - 8 * (cols - 1)) / cols;
          return Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (v, t) in cards)
                Container(
                  width: w,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: c.paper,
                    border: Border.all(color: c.line),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ExactText(v, style: _ui.copyWith(fontSize: 22, fontWeight: FontWeight.w700), lineHeight: 33),
                      ExactText(t, style: _ui.copyWith(fontSize: 13, color: c.muted), lineHeight: 22),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: ExactText(
          'الآيات والحروف المحسوبة هنا هي ما تعرّف التطبيق على صوتك وأنت تقرؤه: في التسميع، أو في القراءة مع متابعة صوتك. ولا تُحسب القراءة بالنظر دون صوت، ولا الاستماع إلى قارئ.',
          style: _ui.copyWith(fontSize: 12, color: c.muted),
          lineHeight: 18,
        ),
      ),
      _h3('أكثر الآيات تكرارًا'),
      _items([
        for (final e in most.take(5))
          _item([
            _top(name(e.key), ExactText(e.value == 2 ? 'مرتان' : '${ar(e.value)} ${e.value <= 10 ? 'مرات' : 'مرة'}', style: _ui.copyWith(fontSize: 12.5, color: c.muted), lineHeight: 19, hug: true)),
            Align(alignment: AlignmentDirectional.centerStart, child: _btn('افتح الموضع', () => widget.onJump(rows.rows[e.key].page, rows.rows[e.key].key))),
          ]),
        if (most.isEmpty) _item([ExactText('لم تتكرر قراءة آية في هذه المدة.', style: _ui.copyWith(fontSize: 15), lineHeight: 22)]),
      ]),
      _h3('دقائق التلاوة في آخر سبعة أيام'),
      Container(
        height: 130,
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 6),
        decoration: BoxDecoration(
          color: c.paper,
          border: Border.all(color: c.line),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, (t, m)) in mins.indexed) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) {
                    final small = _ui.copyWith(fontSize: 11.5, color: c.muted);
                    final bar = math.max(2.0, ((box.maxHeight * (m / top) * .78)).roundToDouble());
                    return Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        ExactText(m > 0 ? '${ar(m)} د' : '—', style: small, lineHeight: 17, hug: true, oneLine: true),
                        const SizedBox(height: 3),
                        FractionallySizedBox(
                          widthFactor: .7,
                          child: Container(
                            height: bar,
                            decoration: BoxDecoration(
                              color: c.accent,
                              borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                            ),
                          ),
                        ),
                        const SizedBox(height: 3),
                        ExactText(_weekday(t), style: small, lineHeight: 17, hug: true, oneLine: true),
                      ],
                    );
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    ];
  }

  static String _weekday(int ms) => const ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'][DateTime.fromMillisecondsSinceEpoch(ms).weekday - 1];

  // ---------- «الختمة» and «خريطة الحفظ» ----------
  List<Widget> _khatma(Ayat rows, List<Map<String, dynamic>> all, {required bool map}) {
    final n = rows.rows.length, kk = map ? '' : _kh, m = Mushaf.of(widget.meta);
    final inKh = Uint8List(n), times = Uint16List(n);
    final byPlan = const ['read', 'rev', 'mem'].contains(kk), rp = byPlan ? widget.mine.planOf(kk) : null;
    final act = widget.mine.activity;
    List done;
    var khN = 0;
    if (kk == 'listen') {
      done = widget.mine.listening['done'] is List ? widget.mine.listening['done'] as List : const [];
      khN = (widget.mine.listening['n'] as num? ?? 0).toInt();
    } else if (byPlan) {
      final segs = rp == null ? const <List<int>>[] : planSegsOf(rp), d = rp == null ? const {} : planDone(rp);
      done = [
        for (final (i, s) in segs.indexed)
          if (d.containsKey('$i')) s,
      ];
      khN = kk == 'read' ? (act['rn'] as num? ?? 0).toInt() : (rp?['n'] as num? ?? 0).toInt();
    } else {
      final kh = act['kh'] is Map ? act['kh'] as Map : const {};
      done = kh['done'] is List ? kh['done'] as List : const [];
      khN = (kh['n'] as num? ?? 0).toInt();
    }
    final scope = kk == 'rev' && rp != null && rp['range'] is List ? [((rp['range'] as List)[0] as num).toInt(), ((rp['range'] as List)[1] as num).toInt()] : [0, n - 1];
    bool inScope(int g) => g >= scope[0] && g <= scope[1];
    final scopeN = scope[1] - scope[0] + 1;
    if (kk != 'hifz') {
      for (final r in done) {
        for (var g = ((r as List)[0] as num).toInt(); g <= (r[1] as num).toInt() && g < n; g++) {
          inKh[g] = 1;
        }
      }
    }
    if (map || kk == 'hifz') {
      for (final x in all) {
        if (x['k'] != 'h') continue;
        for (final r in x['r'] as List) {
          for (var g = ((r as List)[0] as num).toInt(); g <= (r[1] as num).toInt() && g < n; g++) {
            times[g]++;
          }
        }
      }
    }
    if (kk == 'hifz') {
      khN = times.fold(1 << 30, math.min);
      for (var g = 0; g < n; g++) {
        inKh[g] = times[g] > khN ? 1 : 0;
      }
    }
    final firstOf = <int, int>{};
    for (final (g, r) in rows.rows.indexed) {
      firstOf.putIfAbsent(r.surah, () => g);
    }
    final kept = !map && _kh == 'voice' ? _recKept(rows, all) : const <Map<String, dynamic>>[]; // (the recorded khatma's recordings)
    final out = <Widget>[];
    if (!map) {
      final cur = rp == null ? -1 : planCur(rp), now = cur >= 0 ? 'الورد الحالي ${m.segText(planSegsOf(rp!)[cur])}.' : '';
      final how = switch (kk) {
        'read' => rp != null ? 'تتقدّم ختمة التلاوة بأورادك في خطتك: كل ورد تقول إنك أنهيته. $now' : 'تتقدّم ختمة التلاوة بأوراد خطتك. لا خطة تلاوة بعد: ضعها من «الخطط والأهداف».',
        'voice' => 'الختمة الصوتية: تُحسب الآية حين تقرؤها بصوتك والتطبيق يتابعك والكلمات ظاهرة (زر «تسميع» دون إخفاء).',
        'listen' => 'تُحسب الآية مسموعة حين تشغّلها بأحد أزرار «استمع» وتُسمع إلى آخرها، ولو أقفلت الشاشة والتلاوة تعمل.',
        'hifz' => 'تُحسب الآية مسمَّعة حين تسمّعها من حفظك مع إخفاء الكلمات.',
        'rev' =>
          rp != null
              ? 'ختمة المراجعة تدور على ما تحفظه (${planName(m, rp)}). يتمّ الورد حين تسمّع آياته كلها من حفظك والكلمات مخفية. $now'
              : 'ختمة المراجعة تدور على ما تحفظه، وردًا بعد ورد والكلمات مخفية. لا خطة مراجعة بعد: ضعها من «الخطط والأهداف».',
        _ =>
          rp != null
              ? 'ختمة الحفظ تمشي في المصحف ${rp['dir'] == 'end' ? 'من آخره' : 'من أوله'} وردًا بعد ورد في نافذة الحفظ. يتمّ الورد حين تنتهي جلسة حفظه. $now'
              : 'ختمة الحفظ تمشي في المصحف وردًا بعد ورد بالتكرار والتلقين. لا خطة حفظ بعد: ضعها من «الخطط والأهداف».',
      };
      var read = 0;
      final perPage = <int, int>{}, donePage = <int, int>{};
      for (final (g, r) in rows.rows.indexed) {
        if (!inScope(g)) continue;
        read += inKh[g];
        perPage[r.page] = (perPage[r.page] ?? 0) + 1;
        if (inKh[g] == 1) donePage[r.page] = (donePage[r.page] ?? 0) + 1;
      }
      final pct = (read / scopeN * 100).round(), left = perPage.keys.fold<double>(0, (t, p) => t + 1 - (donePage[p] ?? 0) / perPage[p]!);
      final named = const {
        'read': 'الآيات المتلوّة',
        'voice': 'الآيات المقروءة بالصوت',
        'listen': 'الآيات المسموعة',
        'hifz': 'الآيات المسمَّعة',
        'rev': 'الآيات المراجَعة',
        'mem': 'الآيات المحفوظة في الخطة',
      }[kk]!;
      final leftText = (left * 10).round() / 10;
      final dl = [
        ('إجمالي الصفحات', ar(perPage.length)),
        ('الصفحات المتبقية', ar(leftText == leftText.roundToDouble() ? leftText.round().toString() : leftText.toString())),
        (named, '${ar(read)} من ${ar(scopeN)}'),
        ('الختمات المكتملة', ar(khN)),
      ];
      final big = _ui.copyWith(fontSize: 14.5);
      out.addAll([
        _note('هنا تُجمع ختماتك للقرآن: تلاوةً، وقراءةً بصوتك يتابعها التطبيق، وسماعًا، وتسميعًا، ومراجعةً لما تحفظه، وحفظًا. اختر نوع الختمة لترى ما قطعت منها وما بقي.'),
        _seg(const [('read', 'تلاوة'), ('voice', 'صوتية'), ('listen', 'سماع'), ('hifz', 'تسميع'), ('rev', 'مراجعة'), ('mem', 'حفظ')], _kh, (v) => _kh = v, group: 'kh'),
        Padding(padding: const EdgeInsets.only(top: 6), child: _note(how)),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: c.paper,
            border: Border.all(color: c.line),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Wrap(
            spacing: 16,
            runSpacing: 16,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Semantics(
                label: 'نسبة الختمة $pct٪',
                child: CustomPaint(
                  size: const Size.square(120),
                  painter: _Ring(read / scopeN, c),
                  child: SizedBox.square(
                    dimension: 120,
                    child: Center(
                      child: ExactText('${ar(pct)}٪', style: _ui.copyWith(fontSize: 24, fontWeight: FontWeight.w600), lineHeight: 36, hug: true, oneLine: true),
                    ),
                  ),
                ),
              ),
              // (the browser's dl: two columns as wide as their widest words, 16 apart, rows 4 apart)
              Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final (i, (t, _)) in dl.indexed) ...[if (i > 0) const SizedBox(height: 4), ExactText(t, style: big, lineHeight: 22, hug: true, oneLine: true)],
                    ],
                  ),
                  const SizedBox(width: 16),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final (i, (_, v)) in dl.indexed) ...[
                        if (i > 0) const SizedBox(height: 4),
                        ExactText(v, style: big.copyWith(fontWeight: FontWeight.w600), lineHeight: 22, hug: true, oneLine: true),
                      ],
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ]);
      final next = _resumeAt(_kh, rows, all);
      if (next >= 0 && next < n) {
        final r = SpaceWindowRes.of(_kh);
        out.add(Padding(padding: const EdgeInsets.only(top: 12), child: _resume(_kh, r.$1, r.$2, rows.rows[next], next)));
      }
      if (_kh == 'voice') {
        out.add(
          kept.isNotEmpty
              ? _recBox('kh', rows, kept, 'استمع إلى تسجيلات ختمتك بترتيب المصحف')
              : _note(
                  widget.keepsRecordings
                      ? 'لا تسجيلات لهذه الختمة على هذا الجهاز بعد. يُحفظ تسجيل كل جلسة تقرأ فيها بصوتك آية كاملة على الأقل، وتسمعه من هنا.'
                      : 'لا تسجيلات لهذه الختمة على هذا الجهاز. فعّل «تسجيل جلساتي على هذا الجهاز» من الإعدادات ← «التسميع والتلاوة» ليُحفظ صوتك وأنت تقرأ، فتسمعه من هنا.',
                ),
        );
      }
      out.addAll([
        _h3('الختمة بحسب السورة'),
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              for (final (k, t) in const [('done', 'مكتمل'), ('part', 'بدأت'), ('none', 'لم تبدأ')])
                Semantics(
                  checked: _showKh[k],
                  label: t,
                  excludeSemantics: true,
                  child: GestureDetector(
                    key: ValueKey('kh-show-$k'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() => _showKh[k] = !_showKh[k]!),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Padding(
                          padding: const EdgeInsetsDirectional.fromSTEB(4, 3, 3, 3),
                          child: _TickBox(on: _showKh[k]!, size: 13, colour: c.accent),
                        ),
                        ExactText(' $t', style: _ui.copyWith(fontSize: 13.5), lineHeight: 22, hug: true, oneLine: true),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ]);
    } else {
      out.add(_note('كل آية خانة في الشريط: الفارغة لم تُسمَّع، وتزداد قتامة الخانة كلما تكرر تسميعها مع إخفاء الكلمات (مرة، مرتان إلى ثلاث، أربع فأكثر).'));
    }
    final list = <Widget>[];
    for (final sn in widget.meta.surahs.keys.toList()..sort()) {
      final g0 = firstOf[sn];
      if (g0 == null) continue;
      final count = widget.meta.surahs[sn]!.ayahs;
      if (!map && (g0 + count - 1 < scope[0] || g0 > scope[1])) continue;
      var read = 0, heard = 0;
      final gaps = <List<int>>[];
      for (var a = 0; a < count && g0 + a < n; a++) {
        final ok = inKh[g0 + a] == 1;
        if (ok) read++;
        if (times[g0 + a] > 0) heard++;
        if (!ok) {
          if (gaps.isNotEmpty && gaps.last[1] == a) {
            gaps.last[1] = a + 1;
          } else {
            gaps.add([a + 1, a + 1]);
          }
        }
      }
      final name = widget.meta.surahs[sn]!.name;
      if (!map) {
        final state = read == count ? 'done' : (read > 0 ? 'part' : 'none');
        if (!_showKh[state]!) continue;
        list.add(
          _item(key: ValueKey('kh-surah-$sn'), [
            _top(name, ExactText('${ar((read / count * 100).round())}٪ (${ar(read)}/${ar(count)})', style: _ui.copyWith(fontSize: 12.5, color: c.muted), lineHeight: 19, hug: true)),
            _muted(read == count ? 'لم يبقَ شيء' : 'المتبقي: ${gaps.take(4).map((r) => r[0] == r[1] ? ar(r[0]) : '${ar(r[0])}–${ar(r[1])}').join('، ')}${gaps.length > 4 ? '…' : ''}'),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: SizedBox(
                height: 7,
                child: Stack(
                  children: [
                    Positioned.fill(child: ColoredBox(color: c.line)),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: FractionallySizedBox(
                        widthFactor: read / count,
                        heightFactor: 1,
                        child: ColoredBox(color: c.accent),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_recOver(kept, g0, g0 + count - 1) case final mineRec when mineRec.isNotEmpty) _recBox('kh-$sn', rows, mineRec, 'تسجيلاتك في هذه السورة'),
          ]),
        );
      } else {
        if (heard == 0) continue;
        list.add(
          _item(key: ValueKey('map-surah-$sn'), [
            _top(name, ExactText('سُمِّع ${ar(heard)} من ${ar(count)} آية', style: _ui.copyWith(fontSize: 12.5, color: c.muted), lineHeight: 19, hug: true)),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: SizedBox(height: 12, child: CustomPaint(painter: _Strip([for (var a = 0; a < count && g0 + a < n; a++) times[g0 + a]], c))),
            ),
          ]),
        );
      }
    }
    if (list.isEmpty) list.add(_item([ExactText(map ? 'لم تُسمَّع آيات مع إخفاء الكلمات بعد.' : 'لا توجد سور بهذه التصفية.', style: _ui.copyWith(fontSize: 15), lineHeight: 22)]));
    out.add(_items(list));
    return out;
  }

  Widget _empty(String words);
}

/// The icon and words of a way to carry on, by its kind.
class SpaceWindowRes {
  static (MobinIcon, String) of(String kind) {
    for (final (k, icon, name) in _SpaceWindowState._resumes) {
      if (k == kind) return (icon, name);
    }
    return (_SpaceWindowState._book, '');
  }
}

/// The khatma's ring: the whole in the line's colour, the part done in the accent from the top, round at its end.
class _Ring extends CustomPainter {
  const _Ring(this.part, this.c);
  final double part;
  final MobinColors c;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 120, o = size.center(Offset.zero), r = 50 * k;
    canvas.drawCircle(
      o,
      r,
      Paint()
        ..color = c.line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10 * k,
    );
    if (part <= 0) return;
    canvas.drawArc(
      Rect.fromCircle(center: o, radius: r),
      -math.pi / 2,
      2 * math.pi * part.clamp(0, 1),
      false,
      Paint()
        ..color = c.accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10 * k
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_Ring old) => old.part != part || old.c != c;
}

/// A surah's strip of the map: a cell for each ayah, from the start of the line, darker the more it was recited.
class _Strip extends CustomPainter {
  const _Strip(this.times, this.c);
  final List<int> times;
  final MobinColors c;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = c.line);
    if (times.isEmpty) return;
    final w = size.width / times.length;
    for (final (i, t) in times.indexed) {
      if (t == 0) continue;
      final a = t == 1
          ? .35
          : t <= 3
          ? .65
          : 1.0;
      // (right to left: the first ayah at the right)
      canvas.drawRect(Rect.fromLTWH(size.width - (i + 1) * w, 0, w, size.height), Paint()..color = Color.lerp(c.line, c.accent, a)!);
    }
  }

  @override
  bool shouldRepaint(_Strip old) => old.times != times || old.c != c;
}
