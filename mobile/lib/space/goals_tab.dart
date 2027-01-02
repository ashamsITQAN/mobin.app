// «الخطط والأهداف» in «مساحتي»: the plans (a khatma on the calendar, each day its wird), the form of a new one, the
// goals and the form of a new goal, as the web app draws them (public/index.html: planView, planForm, planOpen, goalRow,
// spaceRows("goals")).
part of 'space_window.dart';

/// The browser's own blue of a tick box and a round choice that has no colour of the app's (Chrome's #0075ff).
const _chromeBlue = Color(0xFF0075FF);

mixin _GoalsTab on State<SpaceWindow> {
  MobinColors get c;
  TextStyle get _ui;
  Widget _card(List<Widget> children);
  Widget? _recsOver(String box, Ayat? rows, List<Map<String, dynamic>> all, int a, int b, String title);

  /// The ayat and the sittings in hand while the tab is drawn (the recorded khatma's recordings of a wird).
  Ayat? _goalRows;
  List<Map<String, dynamic>> _goalSessions = const [];
  Widget _head(String title);
  Widget _smallLine(String words);
  Widget _main(String name, VoidCallback onTap, {Key? key});

  Mine get _mine => widget.mine;
  Mushaf get _m => Mushaf.of(widget.meta);
  int get _now => (widget.now ?? DateTime.now()).millisecondsSinceEpoch;

  void _say(String words) => widget.onToast?.call(words);

  // ---------- a plan ----------

  final _calendars = <String>{}; // the plans whose calendar is open

  /// A plain or main button of a plan (8 14 around its words).
  Widget _planBtn(String name, VoidCallback onTap, {bool main = false, Key? key}) => Semantics(
    key: key,
    button: true,
    label: name,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: main ? c.accent : null,
          border: Border.all(color: main ? c.accent : c.line),
          borderRadius: BorderRadius.circular(8),
        ),
        child: ExactText(
          name,
          style: _ui.copyWith(fontSize: main ? 15 : 13, color: main ? c.paper : c.ink, fontWeight: main ? FontWeight.w600 : FontWeight.w400),
          lineHeight: main ? 22 : 19,
          hug: true,
          oneLine: true,
        ),
      ),
    ),
  );

  /// A small button (3 10 around its words of 13).
  Widget _tiny(String name, VoidCallback onTap, {Key? key, String? label}) => Semantics(
    key: key,
    button: true,
    label: label ?? name,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 27,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          border: Border.all(color: c.line),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Center(widthFactor: 1, child: ExactText(name, style: _ui.copyWith(fontSize: 13), lineHeight: 19, hug: true, oneLine: true)),
      ),
    ),
  );

  /// A line with a tick box before its words (the browser's own box, 13 square, in its blue).
  Widget _tickLine(String words, bool on, ValueChanged<bool> onTurn, {Key? key}) => Semantics(
    key: key,
    checked: on,
    label: words.trim(),
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onTurn(!on),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(4, 3, 3, 3),
            child: _TickBox(on: on, size: 13, colour: _chromeBlue),
          ),
          const SizedBox(width: 8),
          Flexible(child: ExactText(words, style: _ui.copyWith(fontSize: 14), lineHeight: 21)),
        ],
      ),
    ),
  );

  String _clock(String at) {
    final p = at.split(':'), h = int.tryParse(p[0]) ?? 6, m = p.length > 1 ? p[1] : '00';
    final h12 = h % 12 == 0 ? 12 : h % 12;
    return '${ar(h12.toString().padLeft(2, '0'))}:${ar(m)} ${h < 12 ? 'ص' : 'م'}';
  }

  Future<void> _pickTime(Map<String, dynamic> pl) async {
    final rem = pl['rem'] is Map<String, dynamic> ? pl['rem'] as Map<String, dynamic> : null;
    final at = '${rem?['at'] ?? '06:00'}'.split(':');
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: int.tryParse(at[0]) ?? 6, minute: int.tryParse(at.length > 1 ? at[1] : '0') ?? 0),
    );
    if (t == null || !mounted) return;
    final v = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    if (rem != null) {
      rem['at'] = v;
      _mine.plansChanged(now: _now);
      widget.onPlans?.call();
    } else {
      pl['remAt'] = v; // (kept for the moment the reminder is turned on, as the web's field keeps its value)
    }
    setState(() {});
  }

  Future<void> _remind(Map<String, dynamic> pl, bool on) async {
    final ev = planEvery(pl), at = '${(pl['rem'] as Map?)?['at'] ?? pl['remAt'] ?? '06:00'}';
    if (on && widget.onAskReminders != null && !await widget.onAskReminders!()) {
      _say('لم يُسمح بالإشعارات. فعّلها لهذا التطبيق من إعدادات الهاتف.');
      return;
    }
    pl['rem'] = {'on': on, 'at': at};
    pl.remove('remAt');
    _mine.plansChanged(now: _now);
    widget.onPlans?.call();
    setState(() {});
    if (on) _say('سيصلك التذكير ${ev > 1 ? 'يوم الورد' : 'كل يوم'} الساعة $at على هذا الجهاز.');
  }

  /// One of the steps after «ابدأ الخطة»: its place, its question, its words and its two buttons. True for the main one,
  /// false for the other, null when it is left.
  Future<bool?> _remStep(String place, String title, String words, String yes, String no) {
    final btn = _ui.copyWith(fontSize: 15, fontWeight: FontWeight.w600);
    Widget button(BuildContext context, String name, bool main) => Expanded(
      child: Semantics(
        button: true,
        label: name,
        excludeSemantics: true,
        child: GestureDetector(
          key: ValueKey(main ? 'rem-step-yes' : 'rem-step-no'),
          behavior: HitTestBehavior.opaque,
          onTap: () => Navigator.of(context).pop(main),
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: main ? c.accent : null,
              border: Border.all(color: main ? c.accent : c.line),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              name,
              textAlign: TextAlign.center,
              style: btn.copyWith(color: main ? c.paper : c.ink),
            ),
          ),
        ),
      ),
    );
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      barrierColor: const Color(0x66000000),
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: Center(
            child: Material(
              type: MaterialType.transparency,
              child: Container(
                key: const ValueKey('rem-step'),
                width: 360,
                margin: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: c.panel,
                  border: Border.all(color: c.line),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(place, style: _ui.copyWith(fontSize: 13, color: c.muted)),
                      const SizedBox(height: 8),
                      Text(title, style: _ui.copyWith(fontSize: 18, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 8),
                      Text(words, style: _ui.copyWith(fontSize: 15, height: 1.7)),
                      const SizedBox(height: 14),
                      Row(children: [button(context, yes, true), const SizedBox(width: 8), button(context, no, false)]),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The wird's notification as the steps after «ابدأ الخطة» (Ahmad, 2 Jan 2027; the web's remSteps): «هل تريد الإشعار؟»,
  /// then the time the reader chooses, then the phone's leave to send, passed over where the app has it already. The plan
  /// has begun before the first step, so leaving at any of them loses nothing.
  Future<void> _remSteps(String id, String at0) async {
    Map<String, dynamic>? plan() => _mine.plans.where((x) => '${x['id']}' == id).firstOrNull; // (a sync may bring the plans anew meanwhile)
    final daily = planEvery(plan()!) == 1, p = at0.split(':');
    var t = TimeOfDay(hour: int.tryParse(p[0]) ?? 6, minute: int.tryParse(p.length > 1 ? p[1] : '0') ?? 0);
    while (true) {
      final want = await _remStep('بدأت خطتك ✓', daily ? 'هل تريد الإشعار بالورد اليومي؟' : 'هل تريد إشعارًا يوم كل ورد؟', 'يصلك في الوقت الذي تختاره، وفيه موضع وردك من المصحف.', 'نعم', 'لا، شكرًا');
      if (want != true || !mounted) return;
      final got = await showTimePicker(context: context, initialTime: t, helpText: daily ? 'متى يصلك الإشعار كل يوم؟' : 'متى يصلك الإشعار يوم الورد؟', confirmText: 'التالي', cancelText: 'رجوع');
      if (!mounted) return;
      if (got == null) continue; // (back to the question)
      t = got;
      break;
    }
    final at = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    var may = widget.onAskReminders == null || await (widget.onRemindersAllowed?.call() ?? Future.value(false)), refused = false;
    while (!may) {
      if (!mounted) return;
      final go = refused
          ? await _remStep(
              'الإشعار: الخطوة الأخيرة',
              'الإشعارات ممنوعة لمبين على هذا الهاتف',
              'افتح إعدادات الهاتف ← التطبيقات ← مبين ← الإشعارات، واسمح بها، ثم ارجع واضغط «سمحتُ بها».',
              'سمحتُ بها',
              'ليس الآن',
            )
          : await _remStep('الإشعار: الخطوة الأخيرة', 'فعّل الإشعارات على هاتفك', 'موعدك ${_clock(at)}. اضغط الزر، ثم اختر «السماح» حين يسألك هاتفك.', 'تفعيل الإشعارات', 'ليس الآن');
      if (go != true) return;
      may = await widget.onAskReminders!();
      refused = true;
    }
    final pl = plan();
    if (pl == null || !mounted) return;
    pl['rem'] = {'on': true, 'at': at};
    _mine.plansChanged(now: _now);
    widget.onPlans?.call();
    setState(() {});
    _say('سيصلك التذكير ${daily ? 'كل يوم' : 'يوم الورد'} الساعة ${_clock(at)} على هذا الجهاز.');
  }

  Future<void> _deletePlan(Map<String, dynamic> pl) async {
    if (!await askYesNo(context, c, 'حذف «${planKindName('${pl['kind']}')}» وجدولها؟', 'حذف')) return;
    _mine.deletePlan(pl, now: _now);
    widget.onPlans?.call();
    setState(() {});
  }

  void _markWird(Map<String, dynamic> pl, int i, bool done) {
    final said = _mine.planMark(pl, i, done, now: _now);
    if (said != null) _say(said);
    widget.onPlans?.call();
    setState(() {});
  }

  Widget _planView(Map<String, dynamic> pl, {bool first = false}) {
    final kind = '${pl['kind']}', segs = planSegsOf(pl), n = segs.length, cur = planCur(pl), ev = planEvery(pl), id = '${pl['id']}';
    final done = planDone(pl).length, start = (pl['start'] as num).toInt();
    final (_, status) = planStatus(pl, _now);
    final rem = pl['rem'] is Map ? pl['rem'] as Map : null, remOn = rem?['on'] == true, remAt = '${rem?['at'] ?? pl['remAt'] ?? '06:00'}';
    final small = _ui.copyWith(fontSize: 12.5);
    final got = (kind == 'voice' || kind == 'rev') && pl['gi'] == cur && pl['got'] is List && (pl['got'] as List).isNotEmpty
        ? (pl['got'] as List).fold<int>(0, (t, r) => t + ((r as List)[1] as num).toInt() - (r[0] as num).toInt() + 1)
        : 0;
    const how = {
      'voice': 'يُعدّ الورد تامًّا وحده حين تقرأ آياته كلها بصوتك والتطبيق يتابعك والكلمات ظاهرة، في جلسة أو أكثر.',
      'rev': 'يُعدّ الورد تامًّا وحده حين تسمّع آياته كلها من حفظك والكلمات مخفية، في جلسة أو أكثر.',
      'mem': 'يُفتح الورد في نافذة الحفظ بإعدادات التكرار والقارئ التي اخترتها هناك، ويُعدّ تامًّا حين تنتهي جلسته.',
    };
    const go = {'listen': 'استمع إلى الورد', 'hifz': 'سمّع الورد من حفظك', 'rev': 'راجع الورد من حفظك', 'voice': 'اقرأ الورد بصوتك', 'mem': 'احفظ الورد'};
    final open = _calendars.contains(id);
    final parts = <Widget>[
      Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Expanded(
            child: ExactText('${planKindName(kind)}: ${planName(_m, pl)}', style: _ui.copyWith(fontSize: 15, fontWeight: FontWeight.w700), lineHeight: 22),
          ),
          const SizedBox(width: 8),
          if ((pl['n'] as num? ?? 0) > 0) ExactText('ختمات تمّت: ${ar(pl['n'] as num)}', style: small, lineHeight: 19, hug: true),
        ],
      ),
      ExactText('بدأت ${fmtDate(start)} · تمّ ${ar(done)} من ${ar(n)}', style: small, lineHeight: 19),
      Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Container(
          height: 7,
          decoration: BoxDecoration(color: c.line, borderRadius: BorderRadius.circular(4)),
          clipBehavior: Clip.antiAlias,
          alignment: AlignmentDirectional.centerStart,
          child: FractionallySizedBox(
            widthFactor: n == 0 ? 0 : done / n,
            child: Container(color: c.accent),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 4),
        child: ExactText(
          'الورد ${ar(cur + 1)} من ${ar(n)} · $status',
          style: _ui.copyWith(fontSize: 15, fontWeight: FontWeight.w600, color: c.accent),
          lineHeight: 22,
        ),
      ),
      if (cur >= 0) ExactText(_m.segText(segs[cur]), style: _ui.copyWith(fontSize: 15), lineHeight: 22),
      if (got > 0 && cur >= 0) ExactText('قرأت من هذا الورد ${ar(got)} من ${ayatN(segs[cur][1] - segs[cur][0] + 1)}.', style: small, lineHeight: 19),
      if (how[kind] case final h?) ExactText(h, style: small, lineHeight: 19),
      // the recorded khatma: what was kept of the reader's voice over the current wird (and over each wird of the calendar)
      if (kind == 'voice' && cur >= 0) ?_recsOver('plan-$id', _goalRows, _goalSessions, segs[cur][0], segs[cur][1], 'تسجيلاتك في هذا الورد'),
      Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _planBtn(go[kind] ?? 'اذهب إلى بداية الورد', () => widget.onPlanGo?.call(pl, cur), main: true, key: ValueKey('plan-go-$kind')),
            _planBtn('أنهيت الورد ✓', () => _markWird(pl, cur, true), key: ValueKey('plan-ok-$kind')),
            _planBtn('حذف الخطة', () => _deletePlan(pl), key: ValueKey('plan-del-$kind')),
          ],
        ),
      ),
      if (kind == 'read')
        _tickLine(' ظلّل الورد في المصحف حتى تنهيه', pl['hl'] != false, (v) {
          pl['hl'] = v;
          _mine.plansChanged(now: _now);
          widget.onPlans?.call();
          setState(() {});
        }, key: ValueKey('plan-hl-$kind')),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _tickLine(ev > 1 ? ' ذكّرني يوم الورد الساعة' : ' ذكّرني بالورد كل يوم الساعة', remOn, (v) => _remind(pl, v), key: ValueKey('plan-rem-$kind')),
          Semantics(
            button: true,
            label: 'وقت التذكير',
            value: _clock(remAt),
            excludeSemantics: true,
            child: GestureDetector(
              key: ValueKey('plan-at-$kind'),
              onTap: () => _pickTime(pl),
              child: Container(
                height: 34,
                padding: const EdgeInsets.symmetric(horizontal: 9),
                decoration: BoxDecoration(
                  color: c.paper,
                  border: Border.all(color: c.line),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ExactText(_clock(remAt), style: _ui.copyWith(fontSize: 15), lineHeight: 22, hug: true, oneLine: true),
                    const SizedBox(width: 12),
                    CustomPaint(size: const Size(14, 14), painter: _ClockSign(c.ink)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      // the calendar: each wird with its day, Umm al-Qura and Gregorian, and whether it is done (a word and a sign)
      Semantics(
        button: true,
        expanded: open,
        label: 'جدول الختمة بالتاريخ الهجري (أم القرى) والميلادي',
        excludeSemantics: true,
        child: GestureDetector(
          key: ValueKey('plan-cal-$kind'),
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => open ? _calendars.remove(id) : _calendars.add(id)),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                CustomPaint(size: const Size(11, 21), painter: _Disclosure(c.accent, open)),
                const SizedBox(width: 5),
                Expanded(
                  child: ExactText('جدول الختمة بالتاريخ الهجري (أم القرى) والميلادي', style: _ui.copyWith(fontSize: 14, color: c.accent), lineHeight: 21),
                ),
              ],
            ),
          ),
        ),
      ),
      if (open)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, sg) in segs.indexed) ...[
                if (i > 0) const SizedBox(height: 6),
                Opacity(
                  opacity: planDone(pl)['$i'] != null ? .75 : 1,
                  child: Container(
                    key: ValueKey('wird-$kind-$i'),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      border: Border.all(color: i == cur ? c.accent : c.line),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              ExactText('الورد ${ar(i + 1)}${i == cur ? ' (الحالي)' : ''}', style: _ui.copyWith(fontSize: 15, fontWeight: FontWeight.w700), lineHeight: 22),
                              const SizedBox(height: 2),
                              ExactText(fmtDate(start + i * ev * day), style: small.copyWith(color: c.muted), lineHeight: 19),
                              const SizedBox(height: 2),
                              ExactText(_m.segText(sg), style: small.copyWith(color: c.muted), lineHeight: 19),
                              if (kind == 'voice') ?_recsOver('plan-$id-$i', _goalRows, _goalSessions, sg[0], sg[1], 'تسجيلاتك فيه'),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        _tiny(
                          planDone(pl)['$i'] != null ? '✓ تمّ' : '○ لم يتمّ',
                          () => _markWird(pl, i, planDone(pl)['$i'] == null),
                          key: ValueKey('wird-done-$kind-$i'),
                          label: 'الورد ${i + 1}: ${planDone(pl)['$i'] != null ? 'تمّ، اضغط لإلغاء ذلك' : 'لم يتمّ، اضغط إذا أنهيته'}',
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
    ];
    return Container(
      key: ValueKey('plan-$kind'),
      // (8 around: under the card's title, whose 6 falls together with it, 2 more)
      margin: EdgeInsets.only(top: first ? 2 : 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        border: Border.all(color: c.line),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, p) in parts.indexed) ...[if (i > 0) const SizedBox(height: 6), p],
        ],
      ),
    );
  }

  // ---------- the form of a new plan ----------

  bool _planFormOpen = false;
  String _pKind = 'read', _pTpl = 'week', _pUnit = 'page', _pMUnit = 'page', _pDir = 'start';
  int _pEvery = 1, _rFrom = 78, _rTo = 114;
  DateTime? _pStart;
  bool _pHl = true;
  final _pDays = TextEditingController(text: '15');

  Widget _formRow(String label, Widget field) => Row(
    children: [
      ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 70),
        child: ExactText(label, style: _ui.copyWith(fontSize: 14, color: c.muted), lineHeight: 21, hug: true),
      ),
      const SizedBox(width: 10),
      Expanded(child: field),
    ],
  );

  Widget _select(String label, List<(String, String)> choices, String chosen, ValueChanged<String> onPick, {Key? key}) => KeyedSubtree(
    key: key,
    child: ChoiceBox(
      shown: choices.firstWhere((x) => x.$1 == chosen, orElse: () => choices.first).$2,
      label: label,
      colors: c,
      height: 36,
      start: 8,
      onTap: () => widget.onChoices?.call(label, choices, chosen, (v) => setState(() => onPick(v))),
    ),
  );

  /// A round choice in its frame: the browser's own round box, the words beside it, the frame in the accent when chosen.
  Widget _radioCard(String value, String chosen, String title, String? sub, ValueChanged<String> onPick, {required String group}) {
    final on = value == chosen;
    return Semantics(
      key: ValueKey('$group-$value'),
      inMutuallyExclusiveGroup: true,
      checked: on,
      label: sub == null ? title : '$title، $sub',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => onPick(value)),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: on ? c.accent.withValues(alpha: .06) : null,
            border: Border.all(color: on ? c.accent : c.line),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(5, 3, 3, 0),
                child: _Radio(on: on),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ExactText(title, style: _ui.copyWith(fontSize: 15, fontWeight: FontWeight.w700), lineHeight: 22),
                    if (sub != null) ExactText(sub, style: _ui.copyWith(fontSize: 12.5, color: c.muted), lineHeight: 19),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _numBox(TextEditingController box, String label, {double? width, Key? key}) => Container(
    key: key,
    width: width,
    height: 36,
    padding: const EdgeInsetsDirectional.fromSTEB(8, 0, 5, 0),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: c.panel,
      border: Border.all(color: c.line),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Semantics(
      label: label,
      child: TextField(
        controller: box,
        keyboardType: TextInputType.number,
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.left,
        cursorColor: c.ink,
        style: _ui.copyWith(fontSize: 15, height: 22 / 15),
        decoration: const InputDecoration.collapsed(hintText: null),
      ),
    ),
  );

  String _dayText(DateTime d) => ar('${d.day}/${d.month}/${d.year}');

  Widget _planForm() {
    final kind = _pKind, byUnit = planByUnit.contains(kind), start = _pStart ?? DateTime.fromMillisecondsSinceEpoch(_now);
    final surahs = [for (final e in (widget.meta.surahs.entries.toList()..sort((a, b) => a.key - b.key))) ('${e.key}', '${ar(e.key)}. ${e.value.name}')];
    final rows = <Widget>[
      _formRow('الختمة', _select('نوع الختمة', [for (final k in planKinds) (k.$1, k.$2)], kind, (v) => _pKind = v, key: const ValueKey('plan-kind'))),
      if (kind == 'rev') ...[
        ExactText('ما تحفظه وتريد مراجعته:', style: _ui.copyWith(fontSize: 12.5), lineHeight: 19),
        _formRow('من سورة', _select('من سورة', surahs, '$_rFrom', (v) => _rFrom = int.parse(v))),
        _formRow('إلى سورة', _select('إلى سورة', surahs, '$_rTo', (v) => _rTo = int.parse(v))),
      ],
      if (!byUnit) ...[
        ExactText('القالب:', style: _ui.copyWith(fontSize: 12.5), lineHeight: 19),
        // (the templates: one block, 6 between them)
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, t) in planTemplates.indexed) ...[if (i > 0) const SizedBox(height: 6), _radioCard(t.$1, _pTpl, t.$2, t.$3, (v) => _pTpl = v, group: 'plan-tpl')],
          ],
        ),
        if (_pTpl == 'custom')
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: _numBox(_pDays, 'عدد أيام الختمة', width: 4.5 * 15 + 18, key: const ValueKey('plan-days')),
          ),
      ],
      if (byUnit) ...[
        ExactText('المقدار في كل ورد:', style: _ui.copyWith(fontSize: 12.5), lineHeight: 19),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, u) in (kind == 'mem' ? memUnits : planUnits).indexed) ...[
              if (i > 0) const SizedBox(height: 6),
              kind == 'mem' ? _radioCard(u.$1, _pMUnit, u.$2, null, (v) => _pMUnit = v, group: 'plan-munit') : _radioCard(u.$1, _pUnit, u.$2, null, (v) => _pUnit = v, group: 'plan-unit'),
            ],
          ],
        ),
        _formRow('الورد', _select('كل كم يوم ورد', [for (final e in planEveries) ('${e.$1}', e.$2)], '$_pEvery', (v) => _pEvery = int.parse(v))),
        if (kind == 'mem') _formRow('البداية', _select('من أين يبدأ الحفظ', const [('start', 'من أول المصحف (الفاتحة فالبقرة)'), ('end', 'من آخر المصحف (جزء عمّ أولًا)')], _pDir, (v) => _pDir = v)),
      ],
      _formRow(
        'تبدأ يوم',
        Semantics(
          button: true,
          label: 'يوم البداية',
          value: _dayText(start),
          excludeSemantics: true,
          child: GestureDetector(
            key: const ValueKey('plan-start'),
            onTap: () async {
              final d = await showDatePicker(context: context, initialDate: start, firstDate: DateTime(2020), lastDate: DateTime(2100));
              if (d != null && mounted) setState(() => _pStart = d);
            },
            child: Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 9),
              decoration: BoxDecoration(
                color: c.paper,
                border: Border.all(color: c.line),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Expanded(child: ExactText(_dayText(start), style: _ui.copyWith(fontSize: 15), lineHeight: 22, oneLine: true)),
                  CustomPaint(size: const Size(14, 15), painter: _CalendarSign(c.ink)),
                ],
              ),
            ),
          ),
        ),
      ),
      if (kind == 'read') _tickLine(' ظلّل الورد في المصحف حتى تنهيه', _pHl, (v) => setState(() => _pHl = v), key: const ValueKey('plan-form-hl')),
      _main('ابدأ الخطة', _startPlan, key: const ValueKey('plan-start-go')),
      if (_mine.plans.isNotEmpty)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: _tiny('إلغاء', () => setState(() => _planFormOpen = false), key: const ValueKey('plan-form-cancel')),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, r) in rows.indexed) ...[if (i > 0) const SizedBox(height: 8), r],
      ],
    );
  }

  Future<void> _startPlan() async {
    final k = _pKind, byUnit = planByUnit.contains(k), tpl = byUnit ? 'unit' : _pTpl, pages = widget.meta.pages.length;
    final d = tpl == 'custom' ? (double.tryParse(_westernDigits(_pDays.text)) ?? 0).round() : 0, un = k == 'mem' ? _pMUnit : _pUnit;
    if (tpl == 'custom' && !(d >= 1 && d <= pages)) {
      _say('اكتب عدد الأيام من ١ إلى ${ar(pages)}.');
      return;
    }
    final before = _mine.planOf(k)?['rem'], id = 'p${_now.toRadixString(36)}';
    if (_mine.planOf(k) != null && !await askYesNo(context, c, 'لديك ختمة من هذا النوع. تحلّ هذه محلها؟', 'نعم', danger: false)) return;
    final s = _pStart ?? DateTime.fromMillisecondsSinceEpoch(_now), start = DateTime(s.year, s.month, s.day).millisecondsSinceEpoch;
    var segs = planSegs(_m, tpl, d, un);
    final extra = <String, dynamic>{};
    if (k == 'rev') {
      final s1 = _rFrom < _rTo ? _rFrom : _rTo, s2 = _rFrom < _rTo ? _rTo : _rFrom;
      final range = [_m.surahFirst[s1]!, _m.surahFirst[s2]! + widget.meta.surahs[s2]!.ayahs - 1];
      segs = planClip(segs, range);
      extra['range'] = range;
    }
    if (k == 'mem') {
      if (_pDir == 'end') segs = planBack(_m, segs);
      extra['dir'] = _pDir;
    }
    _mine.addPlan({
      'id': id,
      'kind': k,
      'tpl': tpl,
      'days': d,
      'start': start,
      'segs': segs,
      'done': <String, dynamic>{},
      'hl': k == 'read' && _pHl,
      'n': 0,
      if (byUnit) ...{'unit': un, 'every': _pEvery},
      ...extra,
    }, now: _now);
    stats?.ev('kn');
    widget.onPlans?.call();
    setState(() => _planFormOpen = false);
    if (mounted) await _remSteps(id, '${before is Map ? before['at'] ?? '06:00' : '06:00'}');
  }

  static String _westernDigits(String s) => s.replaceAllMapped(RegExp('[٠-٩]'), (m) => '${m[0]!.codeUnitAt(0) - 0x660}');

  // ---------- goals ----------

  /// A goal's row: its words and period, its tick (a task) or how far it has come with a bar, and, in this tab, «حذف الهدف».
  Widget _goalRow(Map<String, dynamic> gl, {required bool withDel, required bool first}) {
    final (done, have, want) = goalState(gl, _mine.activity, _now);
    final id = '${gl['id']}';
    final task = gl['kind'] == 'task';
    return Container(
      key: ValueKey('goal-$id'),
      padding: const EdgeInsets.symmetric(vertical: 5),
      decoration: BoxDecoration(
        border: first
            ? null
            : Border(
                top: BorderSide(color: Color(0x00000000)), // (room for the dashed line drawn over it)
              ),
      ),
      foregroundDecoration: first ? null : _DashedTop(c.line),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: goalTitle(gl),
                        style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
                      ),
                      TextSpan(
                        text: ' · ${goalPeriod(gl)}',
                        style: TextStyle(fontSize: 12.5, color: c.muted),
                      ),
                    ],
                  ),
                  style: _ui.copyWith(height: 1.5),
                ),
              ),
              const SizedBox(width: 8),
              if (task)
                Semantics(
                  checked: done,
                  label: 'تمّت: ${gl['title'] ?? ''}',
                  excludeSemantics: true,
                  child: GestureDetector(
                    key: ValueKey('goal-tick-$id'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      _mine.tickGoal(id, !done, now: _now);
                      setState(() {});
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(3),
                      child: _TickBox(on: done, size: 20, colour: c.accent),
                    ),
                  ),
                )
              else
                ExactText(done ? '✓ تمّ (${ar(have)})' : '${ar(have)} من ${ar(want)}', style: _ui.copyWith(fontSize: 13), lineHeight: 19, hug: true, oneLine: true),
            ],
          ),
          if (!task)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: CustomPaint(size: const Size.fromHeight(8), painter: _Progress(have / (want == 0 ? 1 : want), c)),
            ),
          if (withDel)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: _tiny('حذف الهدف', () {
                  _mine.deleteGoal(id, now: _now);
                  setState(() {});
                }, key: ValueKey('goal-del-$id')),
              ),
            ),
        ],
      ),
    );
  }

  final _gTitle = TextEditingController(), _gN = TextEditingController(text: '10');
  String _gPer = 'day', _gHow = 'task';

  void _addGoal(Map<String, dynamic> gl) {
    _mine.addGoal(gl, now: _now);
    setState(() {});
  }

  List<Widget> _goals(Ayat? rows, List<Map<String, dynamic>> sessions) {
    _goalRows = rows;
    _goalSessions = sessions;
    final plans = _mine.plans, goals = _mine.goals;
    final small = _ui.copyWith(fontSize: 12.5);
    return [
      _card([
        _head('الخطط: ختمات مجدولة على التقويم، لكل يوم وردها'),
        for (final (i, pl) in plans.indexed) _planView(pl, first: i == 0),
        if (plans.isEmpty) _smallLine('لا خطط بعد. اختر ختمة وقالبها، فيُقسَّم المصحف على الأيام ويظهر لك كل يوم موضع بداية الورد ونهايته.'),
        if (plans.isNotEmpty) const SizedBox(height: 8),
      ]),
      if (plans.isNotEmpty && !_planFormOpen)
        _card([_main('+ أنشئ خطة جديدة', () => setState(() => _planFormOpen = true), key: const ValueKey('plan-new'))])
      else if (plans.isNotEmpty)
        _card([ExactText('خطة جديدة', style: _ui.copyWith(fontSize: 16, fontWeight: FontWeight.w700), lineHeight: 24), const SizedBox(height: 10), _planForm()])
      else
        _card([_head('خطة جديدة'), _planForm()]),
      _card([
        _head('الأهداف: مقدار تبلغه كل يوم أو أسبوع، دون خطة مجدولة'),
        for (final (i, gl) in goals.indexed) _goalRow(gl, withDel: true, first: i == 0),
        if (goals.isEmpty) _smallLine('لا أهداف بعد.'),
      ]),
      _card([
        _head('هدف جديد'),
        _smallLine('أهداف جاهزة بضغطة:'),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final (t, gl) in const [
              ('ورد يومي: ٢٠ آية تلاوة', {'kind': 'read', 'n': 20, 'per': 'day'}),
              ('حفظ ٥ آيات كل يوم', {'kind': 'hifz', 'n': 5, 'per': 'day'}),
              ('مراجعة ١٠٠ آية كل أسبوع', {'kind': 'hifz', 'n': 100, 'per': 'week'}),
              ('ضبط المتشابه (مهمة يومية)', {'kind': 'task', 'title': 'ضبط المتشابه', 'per': 'day'}),
            ])
              _tiny('+ $t', () => _addGoal({...gl}), key: ValueKey('goal-ready-$t')),
          ],
        ),
        const SizedBox(height: 10),
        ExactText('أو هدف خاص بك تكتبه بنفسك:', style: small, lineHeight: 19),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _goalTitleBox(),
            SizedBox(width: 92, child: _select('المدة', const [('day', 'كل يوم'), ('week', 'كل أسبوع'), ('month', 'كل شهر')], _gPer, (v) => _gPer = v, key: const ValueKey('goal-per'))),
            SizedBox(
              width: 248,
              child: _select(
                'كيف يُتابَع الهدف',
                const [('task', 'أؤشّر عليه بنفسي'), ('read', 'يُحسب من تلاوتي بالنظر (آيات)'), ('hifz', 'يُحسب من تسميعي من الحفظ (آيات)')],
                _gHow,
                (v) => _gHow = v,
                key: const ValueKey('goal-how'),
              ),
            ),
            if (_gHow != 'task')
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ExactText('عدد الآيات ', style: _ui.copyWith(fontSize: 13), lineHeight: 19, hug: true),
                  const SizedBox(width: 6),
                  _numBox(_gN, 'عدد الآيات', width: 4.5 * 15 + 18, key: const ValueKey('goal-n')),
                ],
              ),
            _main('أضف هدفي', () {
              final t = _gTitle.text.trim(), k = _gHow;
              if (t.isEmpty && k == 'task') {
                _say('اكتب هدفك أولًا.');
                return;
              }
              final n = (double.tryParse(_westernDigits(_gN.text)) ?? 0).round();
              _addGoal(k == 'task' ? {'kind': 'task', 'title': t, 'per': _gPer} : {'kind': k, 'n': n.clamp(1, 6236), 'per': _gPer, if (t.isNotEmpty) 'title': t});
              _say('أُضيف هدفك.');
            }, key: const ValueKey('goal-add')),
          ],
        ),
      ]),
      _card([
        _smallLine(
          'تقدّم أهداف التلاوة والتسميع يُحسب من جلساتك مع اللاقط (زر التسميع): «تلاوة بالنظر» والآيات ظاهرة، و«تسميع من الحفظ» والآيات مخفية. والمهمة التي تكتبها تؤشّر عليها بنفسك. يبدأ الأسبوع يوم السبت.',
        ),
      ]),
    ];
  }

  Widget _goalTitleBox() => Container(
    height: 34,
    padding: const EdgeInsetsDirectional.fromSTEB(8, 0, 5, 0),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: c.panel,
      border: Border.all(color: c.line),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Stack(
      children: [
        if (_gTitle.text.isEmpty)
          Positioned.fill(
            child: IgnorePointer(
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: ExactText('اكتب هدفك، مثال: مراجعة سورة الكهف', style: _ui.copyWith(fontSize: 15, color: const Color(0xFF757575)), lineHeight: 22, hug: true, oneLine: true),
              ),
            ),
          ),
        Semantics(
          label: 'نص هدفي',
          child: TextField(
            key: const ValueKey('goal-title'),
            controller: _gTitle,
            maxLength: 60,
            onChanged: (_) => setState(() {}),
            cursorColor: c.ink,
            style: _ui.copyWith(fontSize: 15, height: 22 / 15),
            decoration: const InputDecoration.collapsed(hintText: null).copyWith(counterText: ''),
          ),
        ),
      ],
    ),
  );
}

/// The browser's tick box: a rounded square, white with a grey line when off, filled with a white tick when on.
class _TickBox extends StatelessWidget {
  const _TickBox({required this.on, required this.size, required this.colour});
  final bool on;
  final double size;
  final Color colour;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _TickPainter(on, colour));
}

class _TickPainter extends CustomPainter {
  const _TickPainter(this.on, this.colour);
  final bool on;
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(size.width * .16));
    if (!on) {
      canvas.drawRRect(r, Paint()..color = const Color(0xFFFFFFFF));
      canvas.drawRRect(
        r.deflate(.5),
        Paint()
          ..color = const Color(0xFF767676)
          ..style = PaintingStyle.stroke,
      );
      return;
    }
    canvas.drawRRect(r, Paint()..color = colour);
    final w = size.width;
    canvas.drawPath(
      Path()
        ..moveTo(w * .22, w * .52)
        ..lineTo(w * .42, w * .72)
        ..lineTo(w * .80, w * .30),
      Paint()
        ..color = const Color(0xFFFFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * .14
        ..strokeCap = StrokeCap.square,
    );
  }

  @override
  bool shouldRepaint(_TickPainter old) => old.on != on || old.colour != colour;
}

/// The browser's round choice, 13 across.
class _Radio extends StatelessWidget {
  const _Radio({required this.on});
  final bool on;

  @override
  Widget build(BuildContext context) => CustomPaint(size: const Size.square(13), painter: _RadioPainter(on));
}

class _RadioPainter extends CustomPainter {
  const _RadioPainter(this.on);
  final bool on;

  @override
  void paint(Canvas canvas, Size size) {
    final o = size.center(Offset.zero), r = size.width / 2;
    canvas.drawCircle(o, r, Paint()..color = const Color(0xFFFFFFFF));
    canvas.drawCircle(
      o,
      r - .5,
      Paint()
        ..color = on ? _chromeBlue : const Color(0xFF767676)
        ..style = PaintingStyle.stroke,
    );
    if (on) canvas.drawCircle(o, r * .615, Paint()..color = _chromeBlue);
  }

  @override
  bool shouldRepaint(_RadioPainter old) => old.on != on;
}

/// The goal's bar (a browser's progress, in the accent): 8 high, its ground grey.
/// The browser's own <progress> in the accent (Chrome): a bar 4 high in the middle of its box, round at the ends, the
/// track light grey and the part done in the accent, each edged by a line half-way to the browser's grey.
class _Progress extends CustomPainter {
  const _Progress(this.part, this.c);
  final double part;
  final MobinColors c;

  @override
  void paint(Canvas canvas, Size size) {
    final grey = c.dark ? const Color(0xFF858585) : const Color(0xFF767676), track = c.dark ? const Color(0xFF3B3B3B) : const Color(0xFFEFEFEF);
    final bar = Rect.fromLTWH(0, (size.height - 4) / 2, size.width, 4);
    void draw(Rect r, Color fill) {
      final rr = RRect.fromRectAndRadius(r, const Radius.circular(2));
      canvas.drawRRect(rr, Paint()..color = Color.lerp(fill, grey, .5)!);
      canvas.drawRRect(rr.deflate(1), Paint()..color = fill);
    }

    draw(bar, track);
    final w = size.width * part.clamp(0, 1);
    // (from the start of the line: the right in this right-to-left app)
    if (w > 0) draw(Rect.fromLTRB(bar.right - math.max(w, 4), bar.top, bar.right, bar.bottom), c.accent);
  }

  @override
  bool shouldRepaint(_Progress old) => old.part != part || old.c != c;
}

/// A dashed line over a goal that follows another.
class _DashedTop extends Decoration {
  const _DashedTop(this.colour);
  final Color colour;

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) => _DashedTopPainter(colour);
}

class _DashedTopPainter extends BoxPainter {
  _DashedTopPainter(this.colour);
  final Color colour;

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    final w = configuration.size?.width ?? 0, p = Paint()..color = colour;
    // (the solid line under it is covered by the ground's colour, then dashed: 3 on, 3 off)
    canvas.drawRect(Rect.fromLTWH(offset.dx, offset.dy, w, 1), Paint()..color = const Color(0x00000000));
    for (var x = 0.0; x < w; x += 6) {
      canvas.drawRect(Rect.fromLTWH(offset.dx + x, offset.dy, 3, 1), p);
    }
  }
}

/// The small triangle of a list that opens (▸ closed, ▾ open).
class _Disclosure extends CustomPainter {
  const _Disclosure(this.colour, this.open);
  final Color colour;
  final bool open;

  @override
  void paint(Canvas canvas, Size size) {
    final cy = size.height / 2, p = Paint()..color = colour;
    final path = open
        ? (Path()
            ..moveTo(0, cy - 3)
            ..lineTo(9, cy - 3)
            ..lineTo(4.5, cy + 4)
            ..close())
        // (closed, it points to where the line goes: to the left)
        : (Path()
            ..moveTo(size.width, cy - 4.5)
            ..lineTo(size.width, cy + 4.5)
            ..lineTo(size.width - 7, cy)
            ..close());
    canvas.drawPath(path, p);
  }

  @override
  bool shouldRepaint(_Disclosure old) => old.colour != colour || old.open != open;
}

/// A clock's face, as the browser draws in its field of a time.
class _ClockSign extends CustomPainter {
  const _ClockSign(this.colour);
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final o = size.center(Offset.zero), r = size.width / 2 - 1;
    final p = Paint()
      ..color = colour
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    canvas.drawCircle(o, r, p);
    canvas.drawLine(o, o.translate(0, -r * .6), p);
    canvas.drawLine(o, o.translate(r * .45, r * .3), p);
  }

  @override
  bool shouldRepaint(_ClockSign old) => old.colour != colour;
}

/// A calendar's leaf, as the browser draws in its field of a date.
class _CalendarSign extends CustomPainter {
  const _CalendarSign(this.colour);
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = colour;
    final body = Rect.fromLTWH(0, 2, size.width, size.height - 2);
    canvas.drawRect(Rect.fromLTWH(body.left, body.top, body.width, 3.5), p);
    canvas.drawRect(
      body.deflate(.8),
      Paint()
        ..color = colour
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    canvas.drawRect(Rect.fromLTWH(3, 0, 1.6, 3), p);
    canvas.drawRect(Rect.fromLTWH(size.width - 4.6, 0, 1.6, 3), p);
  }

  @override
  bool shouldRepaint(_CalendarSign old) => old.colour != colour;
}
