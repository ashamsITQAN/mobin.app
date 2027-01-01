// «مشاركة» (the web app's #share): what is shared, its kind (the ayah with the content, or the ayah alone), how many
// ayat in a row, or which ayat when they go alone; then the ways it goes out: a picture, a PDF, a text file, or the text
// copied. On a phone what is made goes to the phone's own sheet of sharing (the web app's deliver() on a handheld).
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart' show PdfPageFormat;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../data/stats.dart';
import '../audio/reciter_list.dart';
import '../audio/recitations.dart';
import '../ui/colors.dart';
import '../ui/exact_text.dart';
import '../ui/on_point.dart';
import '../ui/window.dart';
import 'share_card.dart';
import 'share_doc.dart';
import 'share_video.dart';

/// Hands a file to the phone's sheet of sharing; says "shared", or "cancelled" when the reader closed it. And opens the
/// phone's print window on a document ([printDoc]), where it is saved as a PDF.
abstract class Sender {
  Future<String> send(Uint8List bytes, String name, String mime, {String? text});

  /// Keeps a video among the phone's own pictures and videos; false when the reader does not allow it.
  Future<bool> keepVideo(Uint8List bytes, String name);

  /// The same for a picture.
  Future<bool> keepPicture(Uint8List bytes, String name);
  Future<void> printDoc(String html, String name);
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

  @override
  Future<bool> keepVideo(Uint8List bytes, String name) async {
    if (!await Gal.hasPermission() && !await Gal.requestPermission()) return false;
    final f = File('${(await getTemporaryDirectory()).path}/$name');
    try {
      await f.writeAsBytes(bytes, flush: true);
      await Gal.putVideo(f.path);
      return true;
    } on GalException catch (e) {
      if (e.type == GalExceptionType.permissionDenied) return false;
      rethrow;
    } finally {
      if (await f.exists()) await f.delete();
    }
  }

  @override
  Future<bool> keepPicture(Uint8List bytes, String name) async {
    if (!await Gal.hasPermission() && !await Gal.requestPermission()) return false;
    try {
      await Gal.putImageBytes(bytes, name: name);
      return true;
    } on GalException catch (e) {
      if (e.type == GalExceptionType.permissionDenied) return false;
      rethrow;
    }
  }

  // (the page made by the phone's own web view, as the browser makes it on the web; the document carries its margins.
  // convertHtml is marked as going away, yet it is the only way to have the phone's web engine set the same HTML)
  @override
  Future<void> printDoc(String html, String name) async {
    await Printing.layoutPdf(
      name: name,
      format: PdfPageFormat.a4,
      // ignore: deprecated_member_use
      onLayout: (f) => Printing.convertHtml(format: PdfPageFormat(f.width, f.height), html: html),
    );
  }
}

/// No sheet of sharing (tests, and a phone that has none): nothing goes out.
class NoSender implements Sender {
  const NoSender();
  @override
  Future<String> send(Uint8List bytes, String name, String mime, {String? text}) async => 'cancelled';
  @override
  Future<bool> keepVideo(Uint8List bytes, String name) async => false;
  @override
  Future<bool> keepPicture(Uint8List bytes, String name) async => false;
  @override
  Future<void> printDoc(String html, String name) async {}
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
    this.paint,
    this.print,
    this.reciters,
    this.video,
    this.rvKept = '',
    this.onRv,
    this.timed,
    this.onReciters,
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

  /// The card of a doc (paintDoc): one picture of its own height (pageH 0), or the pages of a PDF.
  final Future<CardPaint> Function(ShareDoc d, int pageH)? paint;

  /// The document of a doc to print (printDoc), as HTML.
  final Future<String> Function(ShareDoc d)? print;

  /// The recitations timed for a surah, offered for a video of ayat shared alone (none: no such video).
  final Future<List<Reciter>> Function(int surah)? reciters;

  /// Makes a video of a doc: with a reciter, the ayat in that reciter's voice; without, the doc's voice comment.
  /// [onTick] says how far it is (0–1). A [VideoError] says why it cannot be made.
  final Future<Uint8List> Function(ShareDoc d, String? reciter, void Function(double frac) onTick)? video;

  /// The reciter chosen last time (rvreciter), and the one chosen now.
  final String rvKept;
  final ValueChanged<String>? onRv;

  /// «مزمّنة على مستوى …» of each reciter (read once the list is), and the list of reciters over the window (recPicker).
  final Future<String Function(Reciter r)> Function()? timed;
  final void Function(List<Reciter> list, String chosen, String Function(Reciter r) timed, ValueChanged<String> onPick)? onReciters;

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

  /// The picture previewed, and the doc it was made of: handed out as is when «صورة» is chosen (what was seen is what
  /// is shared). [pngOff]: the picture cannot hold what is chosen.
  Uint8List? png;
  ShareDoc? _pngOf;
  bool pngOff = false;
  int _pv = 0;

  bool get _bareOk => widget.choices.range != null && widget.choices.rangeOf != null;

  /// The reciters offered for a video of the ayat (rvFill), and the one chosen.
  List<Reciter> rv = const [];
  late String rc = widget.rvKept;
  String Function(Reciter r) _timed = (r) => timedDownTo(r, const [], (_) => '');

  /// The video being made: how far it is (none: nothing is being made).
  double? busy;
  String _step = 'start';

  /// The video made and its name, held while the reader chooses: shared, kept in the phone, or both (Ahmad, 24 Dec 2026:
  /// it went straight out to WhatsApp, which made it small, and could not be kept). And what came of the last choice.
  (Uint8List, String)? made;
  String madeMsg = '';

  Future<void> _madeDo(Future<String> Function(Uint8List bytes, String name) act) async {
    final v = made;
    if (v == null) return;
    var said = '';
    try {
      said = await act(v.$1, v.$2);
    } catch (_) {
      said = 'تعذّر ذلك. حاول مرة أخرى.';
    }
    if (mounted) setState(() => madeMsg = said);
  }

  void _shareMade() => unawaited(_madeDo((b, n) async => await widget.sender.send(b, n, 'video/mp4') == 'shared' ? 'تمت المشاركة.' : ''));
  void _keepMade() =>
      unawaited(_madeDo((b, n) async => await widget.sender.keepVideo(b, n) ? 'حُفظ الفيديو في معرض الصور والفيديو بجهازك.' : 'لم يُحفظ: اسمح لـ«مبين» بالحفظ في الصور من إعدادات الجهاز.'));

  Future<void> _rvFill() async {
    final d = doc, r = d?.range, list = widget.reciters, ok = widget.video != null && r != null && r.lines <= rangePngLines;
    if (rv.isNotEmpty) setState(() => rv = const []);
    if (!ok || list == null) return;
    final got = (await list(r.surah).catchError((Object _) => <Reciter>[])).where((x) => x.timedIn(r.surah)).toList();
    if (!mounted || d != doc || got.isEmpty) return;
    final said = await (widget.timed?.call() ?? Future.value(_timed)).catchError((Object _) => _timed);
    if (!mounted || d != doc) return;
    setState(() {
      _timed = said;
      rv = got;
      if (!got.any((x) => x.id == rc)) rc = got.first.id;
    });
  }

  @override
  void initState() {
    super.initState();
    doc = widget.doc;
    what = doc?.what ?? '';
    if (bare) {
      unawaited(_make());
    } else {
      unawaited(_preview());
    }
  }

  String get _tooLong => 'الآيات المختارة ${ar(doc!.range!.lines)} سطرًا في المصحف: تُشارَك PDF أو نصًّا. والصورة تتسع لصفحة واحدة (${ar(rangePngLines)} سطرًا).';

  /// The preview of the picture (updatePreview), painted as the picture itself will be.
  Future<void> _preview() async {
    final d = doc, me = ++_pv, paint = widget.paint;
    if (png != null) setState(() => png = _pngOf = null);
    if (d == null || paint == null || (d.range?.lines ?? 0) > rangePngLines) return;
    try {
      final r = await paint(d, 0);
      if (!mounted || me != _pv || d != doc) return;
      if (r.lines > pngMax) {
        // too long for one card: said before the button is pressed (Ahmad, 19 Dec 2026)
        return setState(() {
          pngOff = true;
          msg = 'المحتوى طويل (${ar(r.lines)} سطرًا) ولا يصلح بطاقة واحدة: تُشارَك PDF أو نصًّا.';
        });
      }
      final b = await pngOf(r.pages.first);
      if (!mounted || me != _pv || d != doc) return;
      setState(() {
        png = b;
        _pngOf = d;
      });
    } catch (_) {}
  }

  /// The doc for the choices made (setShareCount): the ayat alone, several ayat, or the one it opened with.
  Future<void> _make() async {
    final me = ++_asked;
    setState(() {
      msg = '';
      pngOff = false;
      if (bare) what = 'جارٍ تجهيز الآيات…';
    });
    final d = bare ? await widget.choices.range!(from, to) : (count > 1 ? await widget.choices.multi!(count) : widget.doc!);
    if (!mounted || me != _asked) return; // a later choice is on its way
    setState(() {
      doc = d;
      what = d.what;
      if ((d.range?.lines ?? 0) > rangePngLines) {
        pngOff = true;
        msg = _tooLong;
      }
    });
    unawaited(_preview());
    unawaited(_rvFill());
  }

  Future<void> _share(String kind) async {
    final d = doc;
    if (d == null) return;
    try {
      if (kind == 'copy') {
        await Clipboard.setData(ClipboardData(text: await widget.text(d)));
        stats?.shared(reciter: false, bare: d.bare);
        setState(() => msg = 'نُسخ النص.');
        return;
      }
      if (kind == 'txt') {
        final r = await widget.sender.send(utf8.encode(await widget.text(d)), '${d.name}.txt', 'text/plain');
        if (r == 'shared') stats?.shared(reciter: false, bare: d.bare);
        if (mounted) setState(() => msg = r == 'shared' ? 'تمت المشاركة.' : '');
        return;
      }
      void done(String r) {
        if (r == 'shared') stats?.shared(reciter: false, bare: d.bare);
        if (mounted) setState(() => msg = r == 'shared' ? 'تمت المشاركة.' : '');
      }

      // made on the phone, faster than it plays: the recitation of the ayat, or the reader's voice, under the card
      if (kind == 'rv' || kind == 'video') {
        final make = widget.video;
        if (make == null || busy != null) return;
        final who = kind == 'rv' ? rc : null;
        if (who != null) widget.onRv?.call(who);
        setState(() {
          msg = 'جارٍ التجهيز…';
          busy = 0;
          _step = 'start';
        });
        try {
          final bytes = await make(d, who, (f) {
            _step = '${(f * 100).floor()}%';
            if (mounted) setState(() => busy = f);
          });
          stats?.shared(reciter: who != null, bare: d.bare); // (made to be shared or kept: counted once, as it is ready)
          if (mounted) {
            setState(() {
              msg = madeMsg = '';
              made = (bytes, who != null ? '${d.name}-r$who.mp4' : '${d.name}.mp4');
            });
          }
          return;
        } finally {
          if (mounted) setState(() => busy = null);
        }
      }
      if (kind == 'print') {
        final make = widget.print;
        if (make == null) return;
        setState(() => msg = 'في نافذة الطباعة اختر الوجهة «حفظ بتنسيق PDF» ثم اضغط «حفظ».');
        await widget.sender.printDoc(await make(d), d.name);
        stats?.shared(reciter: false, bare: d.bare);
        return;
      }
      final paint = widget.paint;
      if (paint == null) return;

      if (kind == 'png') {
        if ((d.range?.lines ?? 0) > rangePngLines) {
          return setState(() {
            pngOff = true;
            msg = 'الصورة تتسع لصفحة واحدة من المصحف (${ar(rangePngLines)} سطرًا)، والآيات المختارة ${ar(d.range!.lines)} سطرًا. اختر PDF أو النص، أو قلّل المدى.';
          });
        }
        if (_pngOf == d && png != null) return done(await widget.sender.send(png!, '${d.name}.png', 'image/png'));
        setState(() => msg = 'جارٍ التجهيز…');
        final r = await paint(d, 0);
        if (r.lines > pngMax) {
          return setState(() {
            pngOff = true;
            msg = 'المحتوى طويل (${ar(r.lines)} سطرًا) ولا يصلح بطاقة واحدة. اختر PDF أو الملف النصي.';
          });
        }
        return done(await widget.sender.send(await pngOf(r.pages.first), '${d.name}.png', 'image/png'));
      }
      if (kind == 'pdf') {
        setState(() => msg = 'جارٍ التجهيز…');
        final r = await paint(d, pdfPageH);
        return done(await widget.sender.send(await pdfOf(r.pages), '${d.name}.pdf', 'application/pdf'));
      }
    } on VideoError catch (e) {
      if (mounted) setState(() => msg = e.say);
    } catch (e) {
      // (a video is made by the phone's own encoder, which no test here can try: what it answered is shown, for the report)
      final why = kind == 'rv' || kind == 'video' ? ' ($_step: ${e is PlatformException ? e.message : e})' : '';
      if (mounted) setState(() => msg = 'تعذّر تجهيز الملف.$why');
    }
  }

  /// A small card over the window, which waits under it.
  Widget _over(String key, String label, List<Widget> parts) => Positioned.fill(
    child: ColoredBox(
      key: ValueKey(key),
      color: c.panel.withValues(alpha: .7),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Container(
            width: 320,
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
            decoration: BoxDecoration(
              color: c.panel,
              border: Border.all(color: c.accent, width: 2),
              borderRadius: BorderRadius.circular(16),
              boxShadow: const [BoxShadow(color: Color.fromRGBO(0, 0, 0, .25), offset: Offset(0, 8), blurRadius: 28)],
            ),
            child: Semantics(
              liveRegion: true,
              label: label,
              explicitChildNodes: true,
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: parts),
            ),
          ),
        ),
      ),
    ),
  );

  /// The video is ready: where it goes.
  Widget _ready() => _over('shr-made', 'الفيديو جاهز', [
    Text(
      'الفيديو جاهز',
      textAlign: TextAlign.center,
      style: _ui.copyWith(fontSize: 18, height: 1.5, fontWeight: FontWeight.w600),
    ),
    const SizedBox(height: 12),
    _madeWay('keep', 'حفظ في الجهاز', _keepMade),
    const SizedBox(height: 8),
    _madeWay('send', 'مشاركة', _shareMade),
    const SizedBox(height: 8),
    _madeWay('done', 'إغلاق', () => setState(() => made = null)),
    const SizedBox(height: 10),
    Text(
      madeMsg.isNotEmpty ? madeMsg : 'لأوضح صورة في واتساب: احفظ الفيديو، ثم أرسله من داخل واتساب بعد اختيار HD.',
      key: const ValueKey('shr-made-msg'),
      textAlign: TextAlign.center,
      style: _ui.copyWith(fontSize: 12.5, height: 1.5, color: madeMsg.isNotEmpty ? c.ink : c.muted),
    ),
  ]);

  Widget _madeWay(String id, String name, VoidCallback onTap) => Semantics(
    button: true,
    label: name,
    excludeSemantics: true,
    child: GestureDetector(
      key: ValueKey('shr-made-$id'),
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: c.paper,
          border: Border.all(color: c.line),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          name,
          textAlign: TextAlign.center,
          style: _ui.copyWith(fontSize: 15, height: 1.5, fontWeight: FontWeight.w600),
        ),
      ),
    ),
  );

  /// While a video is made, over the window (#shr-busy): what is being done and how far it is.
  Widget _busy(double f) => _over('shr-busy', 'جارٍ صنع الفيديو', [
    Center(
      child: SizedBox(
        width: 30,
        height: 30,
        child: CircularProgressIndicator(strokeWidth: 3, color: c.accent, backgroundColor: c.accent.withValues(alpha: .25)),
      ),
    ),
    const SizedBox(height: 8),
    Text(
      'جارٍ صنع الفيديو',
      textAlign: TextAlign.center,
      style: _ui.copyWith(fontSize: 18, height: 1.5, fontWeight: FontWeight.w600),
    ),
    const SizedBox(height: 8),
    Text('إنتاج ملف الفيديو', textAlign: TextAlign.center, style: _ui.copyWith(fontSize: 14.5, height: 1.5)),
    const SizedBox(height: 8),
    ClipRRect(
      borderRadius: BorderRadius.circular(5),
      child: Container(
        height: 10,
        color: c.accent.withValues(alpha: .18),
        alignment: AlignmentDirectional.centerStart,
        child: FractionallySizedBox(
          widthFactor: f.clamp(0, 1),
          child: ColoredBox(color: c.accent, child: const SizedBox.expand()),
        ),
      ),
    ),
    const SizedBox(height: 8),
    Text('${ar((f * 100).floor().clamp(0, 100))}٪', key: const ValueKey('shr-busy-num'), textAlign: TextAlign.center, style: _ui.copyWith(fontSize: 15, height: 1.5)),
    const SizedBox(height: 8),
    Text(
      'لا تغلق النافذة ولا تنتقل إلى تطبيق آخر حتى ينتهي.',
      textAlign: TextAlign.center,
      style: _ui.copyWith(fontSize: 12.5, height: 1.5, color: c.muted),
    ),
  ]);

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
  Widget _way(String id, String name, String sub, {bool off = false, bool disabled = false}) => Semantics(
    button: true,
    enabled: !disabled,
    label: name,
    hint: off ? ShareWindow.later : sub,
    excludeSemantics: true,
    child: GestureDetector(
      key: ValueKey('shr-$id'),
      behavior: HitTestBehavior.opaque,
      onTap: disabled ? null : (off ? () => setState(() => msg = ShareWindow.later) : () => _share(id)),
      child: Opacity(
        opacity: off || disabled ? .45 : 1,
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
      _way('png', 'صورة PNG', 'بطاقة مصمّمة، تناسب واتساب وفيسبوك', off: widget.paint == null, disabled: pngOff),
      if (rv.isNotEmpty) _way('rv', 'فيديو بصوت القارئ', 'ملف MP4 يناسب واتساب وبقية التطبيقات: بطاقة الآيات وتلاوتها، وما يُتلى يتلوّن'),
      if (d?.voice != null && widget.video != null) _way('video', 'فيديو بتعليقك الصوتي', 'بطاقة الآية خلفيةً وصوتك عليها، يُنشر أو يُحفظ'),
      _way('print', 'PDF نصي عالي الجودة', 'آيات متجهية ونص حقيقي وهوامش فعّالة؛ يُحفظ من نافذة الطباعة', off: widget.print == null),
      _way('pdf', 'PDF سريع', 'صفحات مصوَّرة، ينزل بضغطة واحدة', off: widget.paint == null),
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
      if (rv.isNotEmpty)
        Padding(
          key: const ValueKey('shr-rv-row'),
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ExactText('فيديو بصوت قارئ', style: _ui.copyWith(fontSize: 14, fontWeight: FontWeight.w600), lineHeight: 21, onPoint: true),
              const SizedBox(height: 8),
              Row(
                children: [
                  Text('القارئ', style: _ui.copyWith(fontSize: 14, height: 21 / 14)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: KeyedSubtree(
                        key: const ValueKey('shr-rv-reciter'),
                        child: Builder(
                          builder: (context) {
                            final r = rv.where((x) => x.id == rc).firstOrNull ?? rv.first;
                            void pick(String v) => setState(() => rc = v);
                            return ReciterButton(
                              reciter: r,
                              timed: _timed(r),
                              colors: c,
                              onTap: () => widget.onReciters != null ? widget.onReciters!(rv, r.id, _timed, pick) : widget.onChoices('القارئ', [for (final x in rv) (x.id, x.label)], r.id, pick),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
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
      if (png case final b?)
        Padding(
          key: const ValueKey('shr-preview'),
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .42),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xFFEEF1EE),
                    border: Border.all(color: c.line),
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: const [BoxShadow(color: Color.fromRGBO(0, 0, 0, .12), offset: Offset(0, 2), blurRadius: 10)],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(1),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(9),
                      child: Semantics(
                        image: true,
                        label: 'معاينة الصورة قبل حفظها',
                        child: Image.memory(b, fit: BoxFit.contain, gaplessPlayback: true),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              ExactText(
                'معاينة الصورة',
                style: _ui.copyWith(fontSize: 12, color: c.muted),
                lineHeight: 18,
                align: TextAlign.center,
                onPoint: true,
              ),
            ],
          ),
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
        child: Stack(
          children: [
            Column(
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
            if (busy case final f?) _busy(f),
            if (made != null) _ready(),
          ],
        ),
      ),
    );
  }
}
