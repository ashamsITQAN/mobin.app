// «شارك التطبيق» (the web app's #appshare; Ahmad, 1 Jan 2027): a card that tells of Mobin, with the stores, the site and
// the channels: sent with its words by the phone's own sheet of sharing, its words copied, or the card kept as a picture.
// The card is drawn by tools/share-card/build.js.
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/update.dart' show huaweiBuild;
import '../ui/colors.dart';
import '../ui/exact_text.dart';
import '../ui/window.dart';
import 'share_window.dart' show Sender;

const appSay = 'مبين تطبيق قرآن عصري وذكي: مصحف كالكتاب المطبوع، وتفاسير وتلاوات، وتسميع وتلقين للحفظ. مجاني، بلا إعلانات ولا اشتراكات.';

/// Where Mobin is found: the words sent before the address, the button's name, and the address. On an iPhone its own store
/// alone is named (Apple refuses an app that names another's), and the build for Huawei's store names none; the site leads to all.
List<(String, String, String)> appPlaces(TargetPlatform system, {bool huawei = huaweiBuild}) => [
  ('الموقع', 'الموقع mobin.app', 'https://mobin.app/'),
  if (!huawei) ('للآيفون والآيباد', 'App Store', 'https://apps.apple.com/app/id6851667647'),
  if (system != TargetPlatform.iOS && !huawei) ('لأجهزة أندرويد', 'Google Play', 'https://play.google.com/store/apps/details?id=mobin.app'),
  ('قناة يوتيوب', 'قناة يوتيوب', 'https://www.youtube.com/@mobin_app'),
  ('قناة تليجرام', 'قناة تليجرام', 'https://t.me/mobindotapp'),
];

String appShareText(TargetPlatform system) => [appSay, '', for (final (words, _, page) in appPlaces(system)) '$words: $page'].join('\n');

class AppShareWindow extends StatefulWidget {
  const AppShareWindow({super.key, required this.colors, required this.sender, required this.onClose, required this.openLink});
  final MobinColors colors;
  final Sender sender;
  final VoidCallback onClose;
  final void Function(Uri) openLink;

  @override
  State<AppShareWindow> createState() => _AppShareWindowState();
}

class _AppShareWindowState extends State<AppShareWindow> {
  String _msg = '';
  bool _busy = false;
  final _system = defaultTargetPlatform;
  String get _card => _system == TargetPlatform.iOS || huaweiBuild ? 'assets/share-card-ios.jpg' : 'assets/share-card.jpg';

  Future<void> _do(Future<String> Function() work, String failed) async {
    if (_busy) return;
    _busy = true;
    String said;
    try {
      said = await work();
    } catch (_) {
      said = failed;
    }
    _busy = false;
    if (mounted) setState(() => _msg = said);
  }

  Future<Uint8List> _bytes() async => Uint8List.sublistView(await rootBundle.load(_card));

  void _send() => _do(
    () async => await widget.sender.send(await _bytes(), 'mobin.jpg', 'image/jpeg', text: appShareText(_system)) == 'shared' ? 'تمت المشاركة.' : '',
    'تعذّرت المشاركة. انسخ النص بدلًا منها.',
  );
  void _copy() => _do(() async {
    await Clipboard.setData(ClipboardData(text: appShareText(_system)));
    return 'نُسخ التعريف والروابط.';
  }, 'تعذّر النسخ.');
  void _keep() => _do(
    () async => await widget.sender.keepPicture(await _bytes(), 'mobin') ? 'حُفظت البطاقة في معرض الصور بجهازك.' : 'لم تُحفظ البطاقة: لم يُسمح لمبين بالحفظ في معرض الصور.',
    'تعذّر حفظ البطاقة.',
  );

  @override
  Widget build(BuildContext context) {
    final c = widget.colors, screen = MediaQuery.sizeOf(context), narrow = screen.width <= 600, short = screen.height <= 520;
    final ui = TextStyle(fontFamily: windowFace, color: c.ink, fontWeight: FontWeight.w400);
    final card = Semantics(
      image: true,
      label: 'بطاقة مبين: تطبيق قرآن عصري وذكي، وعنوان الموقع mobin.app وقناتا يوتيوب وتليجرام، ورمز يُمسح بالهاتف فيفتح الموقع',
      child: Container(
        key: const ValueKey('as-card'),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: c.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: AspectRatio(aspectRatio: 4 / 5, child: Image.asset(_card, fit: BoxFit.cover, filterQuality: FilterQuality.medium)),
      ),
    );
    final side = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(appSay, textAlign: TextAlign.center, style: ui.copyWith(fontSize: 15, height: short ? 1.6 : 1.85)),
        SizedBox(height: short ? 8 : 16),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (_, name, page) in appPlaces(_system)) PlainButton(name, key: ValueKey('as-$page'), colors: c, side: 14, height: 40, onTap: () => widget.openLink(Uri.parse(page))),
          ],
        ),
      ],
    );
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      label: 'شارك التطبيق',
      explicitChildNodes: true,
      child: Container(
        key: const ValueKey('appshare'),
        decoration: windowFrame(c),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(16, 14, 16, short ? 2 : 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: ExactText('شارك التطبيق', style: ui.copyWith(fontSize: 18, fontWeight: FontWeight.w600), lineHeight: 27),
                  ),
                  CornerButton(key: const ValueKey('as-close'), sign: '×', label: 'إغلاق', colors: c, onTap: widget.onClose),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: narrow
                    ? Column(children: [FractionallySizedBox(widthFactor: .66, child: card), const SizedBox(height: 14), side])
                    : Row(
                        crossAxisAlignment: short ? CrossAxisAlignment.start : CrossAxisAlignment.center,
                        children: [
                          SizedBox(width: short ? 220 : 310, child: card),
                          const SizedBox(width: 20),
                          Expanded(child: side),
                        ],
                      ),
              ),
            ),
            if (_msg.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Semantics(
                  liveRegion: true,
                  child: Text(_msg, key: const ValueKey('as-msg'), textAlign: TextAlign.center, style: ui.copyWith(fontSize: 13, color: c.muted)),
                ),
              ),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 10, vertical: short ? 6 : 8),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: c.line)),
              ),
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: [
                  PlainButton('مشاركة', key: const ValueKey('as-send'), colors: c, main: true, side: 18, height: 40, onTap: _send),
                  PlainButton('نسخ النص', key: const ValueKey('as-copy'), colors: c, height: 40, onTap: _copy),
                  PlainButton('حفظ البطاقة', key: const ValueKey('as-save'), colors: c, height: 40, onTap: _keep),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
