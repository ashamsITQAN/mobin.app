// «تواصل معنا» in the settings (the web app's #ct-form, paintContact and its sending): a request, a change or a fault,
// sent to the project's own worker, which answers with the message's own page (request.html#id.key) where the reply is
// read and the talk goes on. No email is sent: the sender's address is kept so the project can write to them. The
// messages sent from this device are listed under «رسائلي».
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../data/dates.dart';
import '../data/store.dart';
import '../ui/colors.dart';
import '../ui/exact_text.dart';
import '../ui/window.dart';

const statsUrl = 'https://mobin-stats.a-shams.workers.dev';
const siteUrl = 'https://mobin.app';

const ctHelp = {'dev': 'ميزة جديدة تودّ أن تراها في التطبيق.', 'edit': 'تغيير في شيء موجود: في طريقة عمله أو شكله أو نصوصه.', 'bug': 'شيء لا يعمل كما ينبغي. اذكر ما فعلته، وما توقّعته، وما حدث.'};
const ctTypes = {'dev': 'طلب تطوير', 'edit': 'طلب تعديل', 'bug': 'مشكلة'};
const _segNames = [('dev', 'طلب تطوير'), ('edit', 'طلب تعديل'), ('bug', 'مشكلة في التطبيق')];

/// The messages sent from this device, newest first (50 at most): {id, key, type, title, t}.
List<Map<String, dynamic>> myRequests(Store store) {
  try {
    final l = jsonDecode(store.get('myreqs', '[]'));
    return l is List ? [for (final x in l) Map<String, dynamic>.from(x as Map)] : [];
  } catch (_) {
    return [];
  }
}

class ContactForm extends StatefulWidget {
  const ContactForm({
    super.key,
    required this.colors,
    required this.store,
    required this.web,
    required this.page,
    required this.openLink,
    required this.group,
    this.author = '',
    this.gmail,
    this.clock,
    this.device,
  });
  final MobinColors colors;
  final Store store;
  final http.Client web;

  /// The page open, said with a fault when the reader allows it.
  final int page;

  /// Opens a page of the site in the browser.
  final void Function(Uri) openLink;

  /// The settings' framed group with its title in the line (for «رسائلي»).
  final Widget Function(String id, String title, List<Widget> children) group;

  /// The name that signs the reader's notes: the form's name until another is written.
  final String author;

  /// The address of the Google account linked for Drive, asked for at «بريد حسابي في Google» (none: not linked).
  final Future<String?> Function()? gmail;
  final int Function()? clock;

  /// What is said of the device with a fault (none: the phone's own system and its version).
  final String? device;

  @override
  State<ContactForm> createState() => _ContactFormState();
}

class _ContactFormState extends State<ContactForm> {
  late final _title = TextEditingController(), _body = TextEditingController();
  late final _email = TextEditingController(text: widget.store.get('gmail', ''));
  late final _name = TextEditingController(text: widget.author);
  final _titleFocus = FocusNode(), _bodyFocus = FocusNode(), _emailFocus = FocusNode(), _nameFocus = FocusNode();
  String _type = 'dev';
  bool _env = true, _sending = false;

  /// What became of the last sending; with the message's own page when it arrived.
  String _msg = '';
  String? _page;

  MobinColors get c => widget.colors;
  TextStyle get _ui => TextStyle(fontFamily: windowFace, color: c.ink, fontWeight: FontWeight.w400);

  @override
  void dispose() {
    for (final t in [_title, _body, _email, _name]) {
      t.dispose();
    }
    for (final f in [_titleFocus, _bodyFocus, _emailFocus, _nameFocus]) {
      f.dispose();
    }
    super.dispose();
  }

  void _say(String m, {FocusNode? focus, String? page}) {
    setState(() {
      _msg = m;
      _page = page;
    });
    focus?.requestFocus();
  }

  Future<void> _send() async {
    if (_sending) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final title = _title.text.trim(), body = _body.text.trim(), email = _email.text.trim(), name = _name.text.trim();
    if (title.isEmpty) return _say('اكتب عنوانًا للرسالة.', focus: _titleFocus);
    if (body.isEmpty) return _say('اكتب التفاصيل.', focus: _bodyFocus);
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) return _say('اكتب بريدًا إلكترونيًّا صحيحًا ليصلك الرد.', focus: _emailFocus);
    final size = MediaQuery.sizeOf(context);
    final env = _type == 'bug' && _env
        ? '${widget.device ?? 'تطبيق مبين (${Platform.operatingSystem} ${Platform.operatingSystemVersion})'} · ${size.width.round()}×${size.height.round()} · الصفحة ${widget.page}'
        : '';
    setState(() {
      _sending = true;
      _msg = 'جارٍ الإرسال…';
      _page = null;
    });
    try {
      final r = await widget.web.post(
        Uri.parse('$statsUrl/req'),
        // (the worker answers the site's own pages only)
        headers: {'Content-Type': 'text/plain', 'Origin': siteUrl},
        body: jsonEncode({'type': _type, 'title': title, 'body': body, 'email': email, 'name': name, 'env': env, 'hp': ''}),
      );
      Map<String, dynamic> j;
      try {
        j = Map<String, dynamic>.from(jsonDecode(utf8.decode(r.bodyBytes)) as Map);
      } catch (_) {
        j = {};
      }
      if (r.statusCode >= 300 || j['id'] == null) throw Exception(j['why'] as String? ?? 'send');
      final mine = myRequests(widget.store)..insert(0, {'id': j['id'], 'key': j['key'], 'type': _type, 'title': title, 't': (widget.clock ?? () => DateTime.now().millisecondsSinceEpoch)()});
      widget.store.set('myreqs', jsonEncode(mine.take(50).toList()));
      _title.clear();
      _body.clear();
      if (mounted) _say('', page: '$siteUrl/request.html#${j['id']}.${j['key']}');
    } catch (e) {
      if (mounted) _say('$e'.contains('busy') ? 'وصلنا اليوم رسائل كثيرة. أعد المحاولة غدًا.' : 'تعذّر الإرسال. تحقق من الاتصال ثم أعد المحاولة.');
    }
    if (mounted) setState(() => _sending = false);
  }

  Future<void> _gmail() async {
    final m = await widget.gmail?.call();
    if (!mounted) return;
    if (m != null && m.isNotEmpty) {
      setState(() => _email.text = m);
    } else {
      _say('تعذّر جلب البريد من حسابك في Google. اكتبه بنفسك.');
    }
  }

  Widget _label(String t) => ExactText(t, style: _ui.copyWith(fontSize: 13, fontWeight: FontWeight.w600), lineHeight: 19, onPoint: true);

  Widget _note(String t, {Key? key}) => ExactText(
    t,
    key: key,
    style: _ui.copyWith(fontSize: 12, color: c.muted),
    lineHeight: 18,
    onPoint: true,
  );

  /// A field (.ct-in): the paper in a line rounded 8, 7 and 10 inside, the writing of 15 on lines of 22 (25.5 in the
  /// details, six of them).
  Widget _field(TextEditingController t, FocusNode f, String id, {int max = 150, bool rtl = true, bool many = false, TextInputType? kind, Iterable<String>? fill, VoidCallback? next}) {
    final style = _ui.copyWith(fontSize: 15, height: (many ? 25.5 : 22) / 15);
    final box = Container(
      height: many ? 169 : 38,
      padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
      alignment: many ? Alignment.topCenter : Alignment.center,
      decoration: BoxDecoration(
        color: c.paper,
        border: Border.all(color: c.line),
        borderRadius: BorderRadius.circular(8),
      ),
      child: TextField(
        key: ValueKey(id),
        controller: t,
        focusNode: f,
        maxLength: max,
        maxLengthEnforcement: MaxLengthEnforcement.enforced,
        maxLines: many ? null : 1,
        expands: many,
        keyboardType: kind ?? (many ? TextInputType.multiline : TextInputType.text),
        textInputAction: many ? TextInputAction.newline : TextInputAction.next,
        onSubmitted: many ? null : (_) => next?.call(),
        autofillHints: fill,
        textDirection: rtl ? null : TextDirection.ltr,
        cursorColor: c.ink,
        style: style,
        decoration: const InputDecoration.collapsed(hintText: null).copyWith(counterText: ''),
      ),
    );
    // (the details' box shows the browser's grip at its lower right corner)
    return many ? CustomPaint(foregroundPainter: const _Grip(), child: box) : box;
  }

  /// The kinds of message (.seg): buttons as wide as their words, the one chosen in the accent.
  Widget _seg() => Container(
    height: 35,
    decoration: BoxDecoration(
      border: Border.all(color: c.line),
      borderRadius: BorderRadius.circular(8),
    ),
    clipBehavior: Clip.antiAlias,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, (v, name)) in _segNames.indexed)
          Semantics(
            button: true,
            selected: v == _type,
            label: name,
            excludeSemantics: true,
            child: GestureDetector(
              key: ValueKey('ct-$v'),
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => _type = v),
              child: Container(
                height: 33,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: v == _type ? c.accent : c.paper,
                  border: i == 0 ? null : BorderDirectional(start: BorderSide(color: c.line)),
                ),
                child: Center(
                  widthFactor: 1,
                  child: Text(
                    name,
                    style: _ui.copyWith(fontSize: 13, height: 19 / 13, color: v == _type ? c.panel : c.ink),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );

  static const _link = Color(0xFF0000EE);

  @override
  Widget build(BuildContext context) {
    final mine = myRequests(widget.store), gmail = widget.gmail != null && _email.text != widget.store.get('gmail', '-');
    final small = _ui.copyWith(fontSize: 12, color: c.muted, height: 18 / 12);
    TextSpan link(String t, Uri to, TextStyle s) => TextSpan(
      text: t,
      style: s.copyWith(color: _link, decoration: TextDecoration.underline, decorationColor: _link),
      recognizer: TapGestureRecognizer()..onTap = () => widget.openLink(to),
    );
    final parts = <Widget>[
      _note('اكتب لنا طلبك أو ما لاحظته. لكل رسالة صفحة خاصة بك تتابع فيها الرد وتكمل الحديث.'),
      // «نوع الرسالة», and the kinds under it (.opt, 6 over and under, the two 12 apart)
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExactText('نوع الرسالة', style: _ui.copyWith(fontSize: 14, fontWeight: FontWeight.w600), lineHeight: 21, hug: true, onPoint: true),
            const SizedBox(height: 12),
            _seg(),
          ],
        ),
      ),
      _note(ctHelp[_type]!, key: const ValueKey('ct-help')),
      _label('العنوان'),
      _field(_title, _titleFocus, 'ct-title', next: _bodyFocus.requestFocus),
      _label('التفاصيل'),
      _field(_body, _bodyFocus, 'ct-body', max: 8000, many: true),
      _label('بريدك الإلكتروني (للرد عليك)'),
      Row(
        children: [
          Expanded(
            child: _field(_email, _emailFocus, 'ct-email', max: 200, rtl: false, kind: TextInputType.emailAddress, fill: const [AutofillHints.email], next: _nameFocus.requestFocus),
          ),
          if (gmail) ...[const SizedBox(width: 8), PlainButton('بريد حسابي في Google', key: const ValueKey('ct-gmail'), colors: c, side: 14, onTap: _gmail)],
        ],
      ),
      _label('اسمك (اختياري)'),
      _field(_name, _nameFocus, 'ct-name', max: 80, fill: const [AutofillHints.name]),
      if (_type == 'bug')
        Semantics(
          checked: _env,
          label: 'أرفق نوع الجهاز والمتصفح ورقم الصفحة المفتوحة، ليسهل تتبّع المشكلة',
          excludeSemantics: true,
          child: GestureDetector(
            key: const ValueKey('ct-env'),
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _env = !_env),
            child: Row(
              children: [
                // (the browser's own box: 13 square, 3 from the start and 4 from the words, blue when ticked)
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(3, 3, 4, 3),
                  child: SizedBox(width: 13, height: 13, child: CustomPaint(painter: _Tick(_env, c))),
                ),
                const SizedBox(width: 6),
                Expanded(child: ExactText('أرفق نوع الجهاز والمتصفح ورقم الصفحة المفتوحة، ليسهل تتبّع المشكلة', style: _ui.copyWith(fontSize: 13), lineHeight: 19, onPoint: true)),
              ],
            ),
          ),
        ),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: PlainButton('إرسال', key: const ValueKey('ct-send'), colors: c, main: true, off: _sending, onTap: _send),
      ),
      Semantics(
        liveRegion: true,
        child: _page != null
            ? Text.rich(
                key: const ValueKey('ct-msg'),
                TextSpan(
                  style: small,
                  children: [
                    const TextSpan(text: 'وصلت رسالتك، جزاك الله خيرًا. تابع الرد من '),
                    link('صفحة رسالتك', Uri.parse(_page!), small),
                    const TextSpan(text: '، وتجدها أيضًا في «رسائلي» هنا.'),
                  ],
                ),
              )
            : _msg.isEmpty
            ? const SizedBox(key: ValueKey('ct-msg'), width: double.infinity)
            : _note(_msg, key: const ValueKey('ct-msg')),
      ),
      Text.rich(
        TextSpan(
          style: small,
          children: [
            const TextSpan(text: 'يُحفظ بريدك ورسالتك عند القائمين على التطبيق ليردّوا عليك، ولا يُنشر. التفاصيل في '),
            link('صفحة الخصوصية', Uri.parse('$siteUrl/privacy.html'), small),
            const TextSpan(text: '.'),
          ],
        ),
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          key: const ValueKey('ct-form'),
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10), // (and the line round it)
          decoration: BoxDecoration(
            border: Border.all(color: c.line),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // (the parts 8 apart; a label 4 over its field: the form's 8 less the label's own 4)
              for (final (i, w) in parts.indexed) ...[if (i > 0) SizedBox(height: _isLabel(parts[i - 1]) ? 4 : 8), w],
            ],
          ),
        ),
        if (mine.isNotEmpty) ...[
          // (the body's 10, and the 8 over a fieldset after another part)
          const SizedBox(height: 18),
          widget.group('ct-mine', 'رسائلي', [
            for (final (i, x) in mine.indexed)
              Padding(
                padding: EdgeInsets.only(top: i == 0 ? 0 : 6),
                child: Container(
                  key: ValueKey('ct-mine-$i'),
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                  decoration: BoxDecoration(
                    color: c.paper,
                    border: Border.all(color: c.line),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text.rich(
                    TextSpan(
                      style: _ui.copyWith(fontSize: 15, height: 22 / 15),
                      children: [
                        link('${ctTypes[x['type']] ?? ''}: ${x['title'] ?? ''}', Uri.parse('$siteUrl/request.html#${x['id']}.${x['key']}'), _ui.copyWith(fontSize: 15, height: 22 / 15)),
                        TextSpan(
                          text: ' · ${fmtDate((x['t'] as num?)?.toInt() ?? 0)}',
                          style: _ui.copyWith(fontSize: 12.5, color: c.muted),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ]),
        ],
      ],
    );
  }

  static bool _isLabel(Widget w) => w is ExactText && w.lineHeight == 19 && w.style.fontSize == 13 && w.style.fontWeight == FontWeight.w600;
}

/// The browser's tick box: a blue square rounded 2 with a white tick, or a grey line round an empty one.
class _Tick extends CustomPainter {
  const _Tick(this.on, this.c);
  final bool on;
  final MobinColors c;

  @override
  void paint(Canvas canvas, Size size) {
    final box = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(2));
    if (!on) {
      canvas.drawRRect(
        box.deflate(.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..color = const Color(0xFF767676),
      );
      return;
    }
    canvas.drawRRect(box, Paint()..color = const Color(0xFF0075FF));
    canvas.drawPath(
      Path()
        ..moveTo(size.width * .2, size.height * .52)
        ..lineTo(size.width * .42, size.height * .74)
        ..lineTo(size.width * .8, size.height * .3),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xFFFFFFFF),
    );
  }

  @override
  bool shouldRepaint(_Tick old) => old.on != on;
}

/// The grip of a box of many lines, as a browser draws it at its lower right corner: two short slants.
class _Grip extends CustomPainter {
  const _Grip();

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = const Color(0xFF767676)
      ..strokeWidth = .9
      ..strokeCap = StrokeCap.round;
    final r = size.width - 4, b = size.height - 4;
    canvas.drawLine(Offset(r - 7, b), Offset(r, b - 7), p);
    canvas.drawLine(Offset(r - 3, b), Offset(r, b - 3), p);
  }

  @override
  bool shouldRepaint(_Grip old) => false;
}
