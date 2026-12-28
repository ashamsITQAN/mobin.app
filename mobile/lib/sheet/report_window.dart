// «الإبلاغ عن خطأ» (the web app's #report and openReport): a mistake found in a service's content goes to its
// publisher through Fanar's issue reports, with the service and the place. Fanar's public POST /issue-reports/ takes
// the report from the app, not from a Fanar account; the app's key cannot sit in the app, so the report goes through
// Ahmad's small worker that adds it (worker/fanar-report.js), as the web app's does. The reader may leave an address
// for the publisher's replies, which Fanar mails and the publisher never sees. Each device sends an opaque id of its
// own (X-External-User-Id), so the limit of reports an hour is per reader.
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../data/store.dart';
import '../ui/colors.dart';
import '../ui/exact_text.dart';
import '../ui/on_point.dart';
import '../ui/window.dart';

/// What is reported on: the service's asset in Fanar, its name, the place in words and as Fanar's context, and (for
/// a service by word) the words of the ayah to choose from.
class ReportPlace {
  const ReportPlace({
    required this.asset,
    required this.title,
    required this.where,
    required this.level,
    required this.context,
    this.byWord = false,
    this.words = const [],
    this.word = '',
    this.books = const [],
  });
  final int asset;
  final String title, where, level;
  final Map<String, int> context;
  final bool byWord;

  /// Several books stood in the window (the ghareeb's): each one's asset and name, for the reader to say which.
  final List<(int, String)> books;

  /// The words of the ayah (key, «n · writing»), and the one pointed at.
  final List<(String, String)> words;
  final String word;
}

/// Sends a report; the answer's status and its body as Fanar wrote it (null when it is not JSON).
abstract class Reporter {
  Future<(int, Map<String, dynamic>?)> send(Map<String, dynamic> body, String uid);
}

class FanarReporter implements Reporter {
  FanarReporter(this.client, {this.url = defaultUrl});
  final http.Client client;
  final String url;
  static const defaultUrl = 'https://mobin-fanar-report.a-shams.workers.dev/issue-reports/';

  @override
  Future<(int, Map<String, dynamic>?)> send(Map<String, dynamic> body, String uid) async {
    // (the worker answers the web app's own address only: the app speaks for it)
    final r = await client.post(
      Uri.parse(url),
      headers: {'Content-Type': 'application/json', 'Accept-Language': 'ar', 'X-External-User-Id': uid, 'Origin': 'https://mobin.app'},
      body: jsonEncode(body),
    );
    Map<String, dynamic>? j;
    try {
      final d = jsonDecode(utf8.decode(r.bodyBytes));
      if (d is Map<String, dynamic>) j = d;
    } catch (_) {}
    return (r.statusCode, j);
  }
}

class ReportWindow extends StatefulWidget {
  const ReportWindow({super.key, required this.colors, required this.place, required this.store, required this.reporter, required this.onClose, required this.onToast, required this.onChoices});
  final MobinColors colors;
  final ReportPlace place;
  final Store store;
  final Reporter reporter;
  final VoidCallback onClose;
  final ValueChanged<String> onToast;
  final void Function(String label, List<(String, String)> choices, String chosen, ValueChanged<String> onPick) onChoices;

  @override
  State<ReportWindow> createState() => ReportWindowState();
}

class ReportWindowState extends State<ReportWindow> {
  final _text = TextEditingController(), _email = TextEditingController();
  final _textFocus = FocusNode(), _emailFocus = FocusNode();
  late String _word = widget.place.word;

  /// The service reported on: the one shown, or the book the reader picked.
  late (int, String) _of = (widget.place.asset, widget.place.title);
  String _msg = '';
  bool _bad = false, _sending = false;

  @override
  void initState() {
    super.initState();
    _email.text = widget.store.get('fanar-email', '');
  }

  @override
  void dispose() {
    _text.dispose();
    _email.dispose();
    _textFocus.dispose();
    _emailFocus.dispose();
    super.dispose();
  }

  void _say(String t, {bool bad = false}) => setState(() {
    _msg = t;
    _bad = bad;
  });

  /// The device's own id for Fanar: «m» and 20 hex figures, made once.
  String _uid() {
    var u = widget.store.get('fanar-uid', '');
    if (!RegExp(r'^m[0-9a-f]{20}$').hasMatch(u)) {
      final r = math.Random.secure();
      u = 'm${List.generate(10, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join()}';
      widget.store.set('fanar-uid', u);
    }
    return u;
  }

  (String, String)? get _chosen => widget.place.words.isEmpty || _word.isEmpty ? null : widget.place.words.where((w) => w.$1 == _word).firstOrNull;

  /// The report as words (reportText).
  String get text {
    final p = widget.place, w = _chosen == null ? '' : ' · الكلمة ${_chosen!.$2}';
    return '[بلاغ من تطبيق مبين للقرآن الكريم]\nالمشروع: ${_of.$2} (الأصل ${_of.$1})\nالمستوى: ${p.level}\nالموضع: ${p.where}$w\n\n${_text.text.trim()}';
  }

  Future<void> _copy() async {
    try {
      await Clipboard.setData(ClipboardData(text: text));
      _say('نُسخ نص البلاغ.');
    } catch (_) {
      _say('تعذّر النسخ.', bad: true);
    }
  }

  Future<void> _send() async {
    if (_sending) return;
    if (_text.text.trim().length < 5) {
      _textFocus.requestFocus();
      return _say('اكتب وصف الخطأ أولًا.', bad: true);
    }
    final email = _email.text.trim();
    if (email.isNotEmpty && !RegExp(r'^\S+@\S+\.\S+$').hasMatch(email)) {
      _emailFocus.requestFocus();
      return _say('البريد غير صحيح. صحّحه أو اتركه فارغًا.', bad: true);
    }
    final p = widget.place, context = {...p.context};
    if (p.byWord && _chosen != null) context['word'] = int.parse(_chosen!.$1.split(':')[2]);
    final body = <String, dynamic>{'asset_id': _of.$1, 'description': text, 'context': context, if (email.isNotEmpty) 'contact_email': email};
    setState(() => _sending = true);
    _say('جارٍ إرسال البلاغ…');
    try {
      final (status, j) = await widget.reporter.send(body, _uid());
      if (!mounted) return;
      final name = j?['error_name'] as String? ?? '', said = j?['message'] != null ? ': ${j!['message']}' : '';
      if (status == 200 || status == 201) {
        widget.store.set('fanar-email', email);
        widget.onClose();
        widget.onToast(
          j?['created'] == false ? 'هذا البلاغ وصل إلى فنار من قبل، وما زال قيد النظر.' : 'وصل بلاغك إلى ناشر المحتوى عبر فنار${email.isNotEmpty ? '، وسيصلك ردّه على بريدك' : ''}. جزاك الله خيرًا.',
        );
        return;
      } else if (name == 'throttled') {
        _say('أُرسلت بلاغات كثيرة في ساعة واحدة. انتظر قليلًا ثم أرسل، أو انسخ نص البلاغ.', bad: true);
      } else if (name == 'invalid_contact_email') {
        _emailFocus.requestFocus();
        _say('لم يقبل فنار البريد$said. صحّحه أو اتركه فارغًا.', bad: true);
      } else if (const ['access_denied', 'asset_not_found', 'authentication_required', 'invalid_api_key', 'no_key'].contains(name)) {
        _say('لا يقبل فنار البلاغ عن هذا المحتوى من التطبيق الآن$said. انسخ نص البلاغ وأرسله إلى فريق فنار.', bad: true);
      } else if (j == null && status == 404) {
        // the app's go-between (the Cloudflare worker) is not there yet (Ahmad, 19 Dec 2026)
        _say('خدمة إرسال البلاغات إلى فنار لم تُفعَّل بعد. انسخ نص البلاغ وأرسله إلى فريق فنار.', bad: true);
      } else {
        _say('لم يقبل فنار البلاغ ($status)$said. يمكنك نسخ نصه.', bad: true);
      }
    } catch (_) {
      if (mounted) _say('تعذّر الاتصال. بلاغك لم يُرسل؛ حاول ثانية أو انسخ نصه.', bad: true);
    }
    if (mounted) setState(() => _sending = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.colors, p = widget.place, ui = TextStyle(fontFamily: windowFace, color: c.ink, fontWeight: FontWeight.w400);
    final label = ui.copyWith(fontSize: 13, color: c.muted);
    // (a label on a line of the body's 22, its words 19 high and 2 down: the browser's inline label in its block)
    Widget named(String t) => SizedBox(
      height: 22,
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: Padding(
          padding: const EdgeInsets.only(top: 2),
          child: ExactText(t, style: label, lineHeight: 19, onPoint: true),
        ),
      ),
    );
    Widget field(Widget child, {double? height}) => Container(
      height: height,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: c.paper,
        border: Border.all(color: c.line),
        borderRadius: BorderRadius.circular(8),
      ),
      child: child,
    );
    final input = ui.copyWith(fontSize: 14, height: 21 / 14);
    final hint = input.copyWith(color: c.muted);
    final dt = ui.copyWith(fontSize: 14, color: c.muted), dd = ui.copyWith(fontSize: 14);
    double wide(String t) => (TextPainter(
      text: TextSpan(text: t, style: dt),
      textDirection: TextDirection.rtl,
    )..layout()).width.ceilToDouble();
    final first = math.max(wide('المشروع'), wide('الموضع'));
    Widget row(String name, String value, String key) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: first,
          child: ExactText(name, style: dt, lineHeight: 21, onPoint: true),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: ExactText(value, key: ValueKey(key), style: dd, lineHeight: 21, onPoint: true),
        ),
      ],
    );
    final chosen = _chosen;
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      label: 'الإبلاغ عن خطأ في المحتوى',
      explicitChildNodes: true,
      child: Container(
        key: const ValueKey('report'),
        decoration: windowFrame(c),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            WindowTop(
              title: 'الإبلاغ عن خطأ',
              sub: 'يُرسل البلاغ عبر فنار إلى ناشر المحتوى مقرونًا بالمشروع والموضع.',
              colors: c,
              buttons: [CornerButton(key: const ValueKey('rp-close'), sign: '×', label: 'إغلاق', colors: c, onTap: widget.onClose)],
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
                child: PointOrigin(
                  pixelRatio: MediaQuery.devicePixelRatioOf(context),
                  viewport: double.infinity,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 10,
                    children: [
                      Column(
                        spacing: 4,
                        children: [
                          if (p.books.length < 2)
                            row('المشروع', p.title, 'rp-proj')
                          else
                            Row(
                              children: [
                                SizedBox(
                                  width: first,
                                  child: ExactText('المشروع', style: dt, lineHeight: 21, onPoint: true),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: ChoiceBox(
                                    key: const ValueKey('rp-proj'),
                                    shown: _of.$2,
                                    label: 'الكتاب الذي فيه الخطأ',
                                    colors: c,
                                    size: 14,
                                    line: 21,
                                    height: 39,
                                    onTap: () => widget.onChoices(
                                      'الكتاب الذي فيه الخطأ',
                                      [for (final (n, t) in p.books) ('$n', t)],
                                      '${_of.$1}',
                                      (v) => setState(() => _of = p.books.firstWhere((x) => '${x.$1}' == v)),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          row('الموضع', p.where, 'rp-where'),
                        ],
                      ),
                      if (p.words.isNotEmpty)
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            named('الكلمة المقصودة (اختياري)'),
                            ChoiceBox(
                              key: const ValueKey('rp-word'),
                              shown: chosen?.$2 ?? 'الآية كلها',
                              label: 'الكلمة المقصودة (اختياري)',
                              colors: c,
                              size: 14,
                              line: 21,
                              height: 39,
                              onTap: () => widget.onChoices('الكلمة المقصودة', [('', 'الآية كلها'), ...p.words], _word, (v) => setState(() => _word = v)),
                            ),
                          ],
                        ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          named('وصف الخطأ'),
                          field(
                            height: 110,
                            TextField(
                              key: const ValueKey('rp-text'),
                              controller: _text,
                              focusNode: _textFocus,
                              maxLength: 1700,
                              maxLengthEnforcement: MaxLengthEnforcement.enforced,
                              maxLines: null,
                              expands: true,
                              keyboardType: TextInputType.multiline,
                              textDirection: TextDirection.rtl,
                              cursorColor: c.ink,
                              style: input,
                              decoration: InputDecoration.collapsed(hintText: 'اكتب الخطأ الذي وجدته، والصواب إن عرفته…', hintStyle: hint).copyWith(counterText: ''),
                            ),
                          ),
                          const SizedBox(height: 6),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          named('بريدك لتصلك ردود الناشر (اختياري)'),
                          field(
                            TextField(
                              key: const ValueKey('rp-email'),
                              controller: _email,
                              focusNode: _emailFocus,
                              keyboardType: TextInputType.emailAddress,
                              autofillHints: const [AutofillHints.email],
                              textDirection: TextDirection.ltr,
                              cursorColor: c.ink,
                              style: input,
                              decoration: InputDecoration.collapsed(hintText: 'name@example.com', hintStyle: hint, hintTextDirection: TextDirection.ltr),
                            ),
                          ),
                          const SizedBox(height: 4),
                          ExactText(
                            'لا تحتاج إلى حساب في فنار. إن كتبت بريدك أرسل إليك فنار ردّ الناشر وتغيّر حال البلاغ، ولا يراه الناشر. وبلا بريد يصل البلاغ ولا يصلك ردّ.',
                            style: ui.copyWith(fontSize: 12, color: c.muted),
                            lineHeight: 18,
                            onPoint: true,
                          ),
                        ],
                      ),
                      // (what happened to the report; in red when it went wrong, and its words say so)
                      _msg.isEmpty
                          ? const SizedBox.shrink()
                          : Semantics(
                              liveRegion: true,
                              child: ExactText(
                                _msg,
                                key: const ValueKey('rp-msg'),
                                style: ui.copyWith(fontSize: 12, color: _bad ? const Color(0xFFB3261E) : c.muted),
                                lineHeight: 18,
                                onPoint: true,
                              ),
                            ),
                    ],
                  ),
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: c.line)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  PlainButton('نسخ نص البلاغ', key: const ValueKey('rp-copy'), colors: c, onTap: _copy),
                  PlainButton('إرسال البلاغ', key: const ValueKey('rp-submit'), colors: c, main: true, off: _sending, onTap: _send),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
