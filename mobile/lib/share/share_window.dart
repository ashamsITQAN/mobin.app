// «مشاركة» (the web app's #share): what is shared, its kind (the ayah with the content, or the ayah alone), how many
// ayat in a row, or which ayat when they go alone; then the ways it goes out: a picture, a PDF, a text file, or the text
// copied. On a phone what is made goes to the phone's own sheet of sharing (the web app's deliver() on a handheld).
import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../ui/colors.dart';
import '../ui/exact_text.dart';
import '../ui/on_point.dart';
import '../ui/window.dart';
import 'share_doc.dart';

/// Hands a file to the phone's sheet of sharing; says "shared", or "cancelled" when the reader closed it.
abstract class Sender {
  Future<String> send(Uint8List bytes, String name, String mime, {String? text});
}

class PhoneSender implements Sender {
  @override
  Future<String> send(Uint8List bytes, String name, String mime, {String? text}) async {
    final r = await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(bytes, mimeType: mime, name: name)],
        fileNameOverrides: [name],
        text: text,
      ),
    );
    return r.status == ShareResultStatus.dismissed ? 'cancelled' : 'shared';
  }
}

/// No sheet of sharing (tests, and a phone that has none): nothing goes out.
class NoSender implements Sender {
  const NoSender();
  @override
  Future<String> send(Uint8List bytes, String name, String mime, {String? text}) async => 'cancelled';
}

/// What the window may offer besides the doc it opened with.
class ShareChoices {
  const ShareChoices({this.multi, this.range, this.rangeOf});

  /// The ayah open and the n-1 after it, each with the service's text (none: one only).
  final Future<ShareDoc> Function(int n)? multi;

  /// Ayat of the surah alone, as printed (none: not offered).
  final Future<ShareDoc> Function(int from, int to)? range;

  /// The surah's ayat to choose from, and the first and last offered at the start.
  final ({int count, int from, int to})? rangeOf;
}

class ShareWindow extends StatefulWidget {
  const ShareWindow({
    super.key,
    required this.colors,
    required this.doc,
    this.choices = const ShareChoices(),
    required this.text,
    required this.sender,
    required this.onChoices,
    required this.onClose,
  });
  final MobinColors colors;

  /// What the window opened with (none: the ayat alone, the only choice).
  final ShareDoc? doc;
  final ShareChoices choices;

  /// The plain writing of a doc (docText).
  final Future<String> Function(ShareDoc d) text;
  final Sender sender;

  /// A list of choices over the window (a select).
  final void Function(String label, List<(String, String)> choices, String chosen, ValueChanged<String> onPick) onChoices;
  final VoidCallback onClose;

  static const later = 'يأتي في خطوة قادمة من نسخة التجربة.';

  @override
  State<ShareWindow> createState() => ShareWindowState();
}

class ShareWindowState extends State<ShareWindow> {
  MobinColors get c => widget.colors;
  late bool bare = widget.doc == null;
  int count = 1;
  late int from = widget.choices.rangeOf?.from ?? 1, to = widget.choices.rangeOf?.to ?? 1;
  ShareDoc? doc;
  String msg = '', what = '';
  int _asked = 0;

  bool get _bareOk => widget.choices.range != null && widget.choices.rangeOf != null;

  @override
  void initState() {
    super.initState();
    doc = widget.doc;
    what = doc?.what ?? '';
    if (bare) unawaited(_make());
  }

  /// The doc for the choices made (setShareCount): the ayat alone, several ayat, or the one it opened with.
  Future<void> _make() async {
    final me = ++_asked;
    setState(() {
      msg = '';
      if (bare) what = 'جارٍ تجهيز الآيات…';
    });
    final d = bare ? await widget.choices.range!(from, to) : (count > 1 ? await widget.choices.multi!(count) : widget.doc!);
    if (!mounted || me != _asked) return; // a later choice is on its way
    setState(() {
      doc = d;
      what = d.what;
    });
  }

  Future<void> _share(String kind) async {
    final d = doc;
    if (d == null) return;
    try {
      if (kind == 'copy') {
        await Clipboard.setData(ClipboardData(text: await widget.text(d)));
        setState(() => msg = 'نُسخ النص.');
        return;
      }
      if (kind == 'txt') {
        final r = await widget.sender.send(utf8.encode(await widget.text(d)), '${d.name}.txt', 'text/plain');
        if (mounted) setState(() => msg = r == 'shared' ? 'تمت المشاركة.' : '');
        return;
      }
    } catch (_) {
      if (mounted) setState(() => msg = 'تعذّر تجهيز الملف.');
    }
  }

  TextStyle get _ui => TextStyle(fontFamily: windowFace, color: c.ink, fontWeight: FontWeight.w400);

  /// A row of the web app's .seg: buttons as wide as their words, the one chosen in the accent.
  Widget _seg(String group, List<(String, String)> items, String chosen, ValueChanged<String> onPick) => Container(
    height: 35,
    decoration: BoxDecoration(
      border: Border.all(color: c.line),
      borderRadius: BorderRadius.circular(8),
    ),
    clipBehavior: Clip.antiAlias,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, (v, name)) in items.indexed)
          Semantics(
            button: true,
            selected: v == chosen,
            label: name,
            excludeSemantics: true,
            child: GestureDetector(
              key: ValueKey('shr-$group-$v'),
              behavior: HitTestBehavior.opaque,
              onTap: () => onPick(v),
              child: Container(
                height: 33,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: v == chosen ? c.accent : c.paper,
                  border: i == 0 ? null : BorderDirectional(start: BorderSide(color: c.line)),
                ),
                child: Center(
                  widthFactor: 1,
                  child: Text(
                    name,
                    style: _ui.copyWith(fontSize: 13, height: 19 / 13, color: v == chosen ? c.panel : c.ink),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );

  /// A line of the window (.opt): its name at the start, its control at the end.
  Widget _opt(String name, Widget control, {Key? key}) => Padding(
    key: key,
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        Expanded(
          child: ExactText(name, style: _ui.copyWith(fontSize: 14, fontWeight: FontWeight.w600), lineHeight: 21, onPoint: true),
        ),
        const SizedBox(width: 12),
        control,
      ],
    ),
  );

  Widget _select(String key, String label, int value, int lo, int hi, ValueChanged<int> onPick) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(label, style: _ui.copyWith(fontSize: 14, height: 21 / 14)),
      const SizedBox(width: 6),
      SizedBox(
        width: 64,
        child: ChoiceBox(
          key: ValueKey('shr-$key'),
          shown: ar(value),
          label: label,
          colors: c,
          height: 40,
          start: 8,
          onTap: () => widget.onChoices(label, [for (var a = lo; a <= hi; a++) ('$a', ar(a))], '$value', (v) => onPick(int.parse(v))),
        ),
      ),
    ],
  );

  /// One way out: its name, and what it is good for under it.
  Widget _way(String id, String name, String sub, {bool off = false}) => Semantics(
    button: true,
    label: name,
    hint: off ? ShareWindow.later : sub,
    excludeSemantics: true,
    child: GestureDetector(
      key: ValueKey('shr-$id'),
      behavior: HitTestBehavior.opaque,
      onTap: off ? () => setState(() => msg = ShareWindow.later) : () => _share(id),
      child: Opacity(
        opacity: off ? .45 : 1,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: c.paper,
            border: Border.all(color: c.line),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                style: _ui.copyWith(fontSize: 14, height: 21 / 14, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 2),
              Text(
                sub,
                style: _ui.copyWith(fontSize: 12, height: 18 / 12, color: c.muted),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final d = doc, multiOk = widget.choices.multi != null && !(d?.isMark ?? false);
    final ways = [
      _way('png', 'صورة PNG', 'بطاقة مصمّمة، تناسب واتساب وفيسبوك', off: true),
      _way('print', 'PDF نصي عالي الجودة', 'آيات متجهية ونص حقيقي وهوامش فعّالة؛ يُحفظ من نافذة الطباعة', off: true),
      _way('pdf', 'PDF سريع', 'صفحات مصوَّرة، ينزل بضغطة واحدة', off: true),
      _way('txt', 'ملف نصي', 'نص خالص يمكن تعديله'),
      _way('copy', 'نسخ النص', 'للصقه في أي مكان'),
    ];
    final rows = <Widget>[
      if (_bareOk && widget.doc != null)
        _opt(
          'ما الذي تشاركه؟',
          _seg('kind', const [('with', 'الآية مع المحتوى'), ('bare', 'الآية فقط')], bare ? 'bare' : 'with', (v) {
            bare = v == 'bare';
            count = 1;
            unawaited(_make());
          }),
          key: const ValueKey('shr-kind-row'),
        ),
      if (widget.choices.rangeOf case final r? when bare)
        Padding(
          key: const ValueKey('shr-range-row'),
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ExactText('الآيات', style: _ui.copyWith(fontSize: 14, fontWeight: FontWeight.w600), lineHeight: 21, onPoint: true),
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _select('from', 'من الآية', from, 1, r.count, (v) {
                    from = v;
                    if (to < v) to = v;
                    unawaited(_make());
                  }),
                  _select('to', 'إلى الآية', to, from, r.count, (v) {
                    to = v;
                    unawaited(_make());
                  }),
                ],
              ),
            ],
          ),
        ),
      if (!bare && multiOk)
        _opt(
          'عدد الآيات المتتالية',
          _seg('count', [for (var n = 1; n <= 5; n++) ('$n', ar(n))], '$count', (v) {
            count = int.parse(v);
            unawaited(_make());
          }),
          key: const ValueKey('shr-count-row'),
        ),
      // (two in a row, each as tall as the taller of the two)
      for (var i = 0; i < ways.length; i += 2)
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: ways[i]),
              const SizedBox(width: 8),
              Expanded(child: i + 1 < ways.length ? ways[i + 1] : const SizedBox()),
            ],
          ),
        ),
      if (msg.isNotEmpty)
        ExactText(
          msg,
          key: const ValueKey('shr-msg'),
          style: _ui.copyWith(fontSize: 12, color: c.muted),
          lineHeight: 18,
          onPoint: true,
        ),
    ];
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      label: 'مشاركة المحتوى',
      explicitChildNodes: true,
      child: Container(
        decoration: windowFrame(c),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            WindowTop(
              title: 'مشاركة',
              sub: what,
              colors: c,
              buttons: [CornerButton(key: const ValueKey('shr-close'), sign: '×', label: 'إغلاق', colors: c, onTap: widget.onClose)],
            ),
            Flexible(
              child: SingleChildScrollView(
                key: const ValueKey('shr-body'),
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
                child: PointOrigin(
                  pixelRatio: MediaQuery.devicePixelRatioOf(context),
                  viewport: double.infinity,
                  // (the body is a column with 10 between its parts, and the grid of the ways 8 between its rows)
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (i, w) in rows.indexed) ...[if (i > 0) SizedBox(height: i > 0 && rows[i - 1] is IntrinsicHeight && w is IntrinsicHeight ? 8 : 10), w],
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
