// «تعرّف على مبين» in the logo's window (Ahmad, 31 Dec 2026): the article on what the app does, with its pictures, as the
// site shows it (public/about.html). The text is the site's data/about.json, made by tools/article/build.js; the app
// carries a copy for a first reading with no connection. The pictures come from the site as they are reached.
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import 'colors.dart';
import 'window.dart';

const _pictures = 'https://mobin.app/article/';

class Article extends StatefulWidget {
  const Article({super.key, required this.read, required this.colors, required this.openLink});

  /// The article as the site's file has it: {blocks: [{k, t | rows | src, w, h, alt}]}.
  final Future<dynamic> Function() read;
  final MobinColors colors;
  final void Function(Uri) openLink;

  @override
  State<Article> createState() => _ArticleState();
}

class _ArticleState extends State<Article> {
  List<Map<String, dynamic>>? _blocks;
  bool _failed = false;
  final _links = <TapGestureRecognizer>[], _heads = <int, GlobalKey>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final j = await widget.read() as Map;
      final b = [for (final x in j['blocks'] as List) Map<String, dynamic>.from(x as Map)];
      if (mounted) setState(() => _blocks = b);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _drop() {
    for (final l in _links) {
      l.dispose();
    }
    _links.clear();
  }

  @override
  void dispose() {
    _drop();
    super.dispose();
  }

  MobinColors get c => widget.colors;
  TextStyle get _ui => TextStyle(fontFamily: windowFace, color: c.ink, fontSize: 15.5, height: 1.8, fontWeight: FontWeight.w400);

  Widget _words(List<dynamic> t, TextStyle style) => Text.rich(
    TextSpan(
      style: style,
      children: [
        for (final x in t)
          if (x is String)
            TextSpan(text: x)
          else if (x case ['b', final String s])
            TextSpan(
              text: s,
              style: const TextStyle(fontWeight: FontWeight.w600),
            )
          else if (x case ['a', final String s, final String to])
            TextSpan(
              text: s,
              style: TextStyle(color: c.accent, decoration: TextDecoration.underline, decorationColor: c.accent),
              recognizer: (_links..add(TapGestureRecognizer()..onTap = () => widget.openLink(Uri.parse(to)))).last,
            ),
      ],
    ),
    textDirection: TextDirection.rtl,
  );

  // «٤. «مرشد»: الوقف والابتداء» is «مرشد» among the sections at the head
  static String _short(List<dynamic> t) => t.map((x) => x is String ? x : (x as List)[1]).join().replaceFirst(RegExp(r'^[٠-٩]+\. '), '').replaceFirst(RegExp(':.*'), '');

  Widget _block(int i, Map<String, dynamic> b) {
    final t = b['t'] as List? ?? const [];
    switch (b['k']) {
      case 'h2':
        return Padding(
          key: _heads.putIfAbsent(i, GlobalKey.new),
          padding: const EdgeInsets.only(top: 22, bottom: 6),
          child: Semantics(
            header: true,
            child: _words(t, _ui.copyWith(fontSize: 22, height: 1.45, color: c.accent, fontWeight: FontWeight.w600)),
          ),
        );
      case 'h3':
        return Padding(
          padding: const EdgeInsets.only(top: 14, bottom: 4),
          child: Semantics(header: true, child: _words(t, _ui.copyWith(fontSize: 18, height: 1.5, fontWeight: FontWeight.w600))),
        );
      case 'li':
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (b['n'] case final int n)
                SizedBox(
                  width: 24,
                  child: Text(
                    '${ar(n)}.',
                    style: _ui.copyWith(color: c.mark, fontWeight: FontWeight.w600),
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsetsDirectional.only(top: 11, start: 4, end: 10),
                  child: Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(color: c.mark, shape: BoxShape.circle),
                  ),
                ),
              Expanded(child: _words(t, _ui)),
            ],
          ),
        );
      case 'quote':
        return Container(
          margin: const EdgeInsets.symmetric(vertical: 8),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            border: Border.all(color: c.line),
            borderRadius: BorderRadius.circular(12),
          ),
          child: SelectionArea(child: _words(t, _ui)),
        );
      case 'hr':
        return Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 16), color: c.line);
      case 'table':
        final rows = b['rows'] as List;
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Table(
            textDirection: TextDirection.rtl,
            border: TableBorder.all(color: c.line),
            children: [
              for (final (n, r) in rows.indexed)
                TableRow(
                  children: [
                    for (final cell in r as List)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                        child: _words(cell as List, _ui.copyWith(fontSize: 13.5, height: 1.6, fontWeight: n == 0 ? FontWeight.w600 : null)),
                      ),
                  ],
                ),
            ],
          ),
        );
      case 'img':
        final src = '$_pictures${b['src']}';
        return _Picture(src: src, ratio: (b['w'] as num) / (b['h'] as num), label: '${b['alt']}', colors: c, onTap: () => widget.openLink(Uri.parse(src)));
      default:
        return Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: _words(t, _ui));
    }
  }

  @override
  Widget build(BuildContext context) {
    _drop();
    final blocks = _blocks;
    if (blocks == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 28),
        child: Column(
          children: [
            Text(_failed ? 'تعذّر فتح المقال. تحقق من الاتصال.' : 'يُفتح المقال…', style: _ui),
            if (_failed) ...[const SizedBox(height: 10), PlainButton('أعد المحاولة', key: const ValueKey('article-again'), colors: c, onTap: _load)],
          ],
        ),
      );
    }
    final first = blocks.indexWhere((b) => b['k'] == 'hr' || b['k'] == 'h2');
    final sections = Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (i, b) in blocks.indexed)
            if (b['k'] == 'h2')
              PlainButton(
                _short(b['t'] as List),
                key: ValueKey('article-go-$i'),
                colors: c,
                onTap: () {
                  final at = _heads[i]?.currentContext;
                  if (at != null) Scrollable.ensureVisible(at);
                },
              ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, b) in blocks.indexed) ...[if (i == first) sections, _block(i, b)],
      ],
    );
  }
}

/// A picture in its own room, brought only when the reading comes near it.
class _Picture extends StatefulWidget {
  const _Picture({required this.src, required this.ratio, required this.label, required this.colors, required this.onTap});
  final String src, label;
  final double ratio;
  final MobinColors colors;
  final VoidCallback onTap;

  @override
  State<_Picture> createState() => _PictureState();
}

class _PictureState extends State<_Picture> {
  bool _near = false;
  ScrollPosition? _scroll;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scroll?.removeListener(_look);
    _scroll = _near ? null : Scrollable.maybeOf(context)?.position;
    _scroll?.addListener(_look);
    WidgetsBinding.instance.addPostFrameCallback((_) => _look());
  }

  void _look() {
    if (!mounted || _near) return;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return;
    final top = box.localToGlobal(Offset.zero).dy, screen = MediaQuery.sizeOf(context).height;
    if (top > screen * 2 || top + box.size.height < -screen) return;
    _scroll?.removeListener(_look);
    _scroll = null;
    setState(() => _near = true);
  }

  @override
  void dispose() {
    _scroll?.removeListener(_look);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.colors;
    Widget room([String? say]) => ColoredBox(
      color: c.paper,
      child: say == null
          ? null
          : Center(
              child: Text(
                say,
                style: TextStyle(fontFamily: windowFace, fontSize: 13, color: c.muted),
              ),
            ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Semantics(
        image: true,
        button: true,
        label: widget.label,
        excludeSemantics: true,
        child: GestureDetector(
          onTap: widget.onTap,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: AspectRatio(
              aspectRatio: widget.ratio,
              child: !_near
                  ? room()
                  : Image.network(
                      widget.src,
                      fit: BoxFit.cover,
                      frameBuilder: (_, child, frame, now) => now || frame != null ? child : room(),
                      errorBuilder: (_, _, _) => room('تظهر الصورة مع الاتصال بالإنترنت'),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
