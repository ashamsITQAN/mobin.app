// «التمييز في صفحة المصحف»: one kind of colouring at a time, as four switches, and the one that works shows its own
// choices under it (Ahmad, 28 Dec 2026; the web app's #wmark-card). Each row carries a word of the mushaf in the colour
// it gives, its name and what it marks. The one that works is known by its switch, by «مفعّل», by the bar at its start
// and by what opens under it: not by its colour alone.
part of 'settings_sheet.dart';

class _MarksCard extends StatelessWidget {
  const _MarksCard({super.key, required this.on, required this.colors, required this.onTurn, required this.under});

  /// The kind that works now («» for none).
  final String on;
  final MobinColors colors;
  final void Function(String kind, bool on) onTurn;

  /// What the kind that works shows under its row.
  final List<Widget> under;

  static const kinds = [('gharib', 'الغريب', 'كلمات قد تخفى'), ('mut', 'المتشابهات', 'عبارات تتكرّر'), ('qir', 'القراءات', 'مواضع الخلاف'), ('tj', 'التجويد', 'الأحكام بألوانها')];

  TextStyle get _ui => TextStyle(fontFamily: 'IBM Plex Sans Arabic', color: colors.ink, fontWeight: FontWeight.w400);

  static String _hex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

  Widget _sample(String kind) {
    final c = colors;
    final (box, body) = markSamples[kind]!;
    final ink = switch (kind) {
      'gharib' => c.gharib,
      'mut' => c.mut,
      'qir' => c.qir,
      _ => c.ink,
    };
    final drawn = body.replaceAllMapped(RegExp(r'\{([\w-]+)\}'), (m) => _hex(tjColor(m[1]!, dark: c.dark) ?? c.ink));
    return Container(
      width: 62,
      height: 42,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: c.paper,
        border: Border.all(color: c.line),
        borderRadius: BorderRadius.circular(9),
      ),
      // (the package takes the height given and passes over the width: the box holds both)
      child: SizedBox(
        width: 50,
        height: 27,
        child: SvgPicture.string('<svg xmlns="http://www.w3.org/2000/svg" viewBox="$box" fill="${_hex(ink)}">$drawn</svg>', excludeFromSemantics: true),
      ),
    );
  }

  Widget _row(String kind, String name, String says) {
    final c = colors, now = kind == on;
    final head = Semantics(
      container: true,
      toggled: now,
      label: '$name: $says',
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey('wm-$kind'),
        behavior: HitTestBehavior.opaque,
        onTap: () => onTurn(kind, !now),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 58),
          child: Row(
            children: [
              _sample(kind),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ExactText(name, style: _ui.copyWith(fontSize: 14.5, fontWeight: FontWeight.w700), lineHeight: 22, onPoint: true),
                    ExactText(says, style: _ui.copyWith(fontSize: 12, color: c.muted), lineHeight: 18, onPoint: true),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              SwitchWord(on: now, colors: c, wordKey: ValueKey('st-wm-$kind')),
              const SizedBox(width: 11),
              _Switch(on: now, colors: c),
              const SizedBox(width: 4),
            ],
          ),
        ),
      ),
    );
    return Container(
      decoration: BoxDecoration(
        color: now ? Color.alphaBlend(c.accent.withValues(alpha: .08), c.panel) : null,
        border: BorderDirectional(top: BorderSide(color: c.line)),
      ),
      child: Stack(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(12, 0, 12, now && under.isNotEmpty ? 10 : 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                head,
                if (now)
                  for (final (n, w) in under.indexed) ...[if (n > 0) const SizedBox(height: 6), w],
              ],
            ),
          ),
          if (now)
            PositionedDirectional(
              start: 0,
              top: 0,
              bottom: 0,
              child: Container(key: ValueKey('wm-on-$kind'), width: 4, color: c.accent),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => _card(
    colors,
    padding: EdgeInsets.zero,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  child: ExactText('التمييز في صفحة المصحف', style: _ui.copyWith(fontSize: 14, fontWeight: FontWeight.w600), lineHeight: 21, onPoint: true),
                ),
                const SizedBox(height: 2),
                ExactText(
                  'يعمل واحد في كل مرة: إذا شغّلت خيارًا توقّف غيره. وإذا أوقفته بقيت الصفحة بلا تلوين.',
                  style: _ui.copyWith(fontSize: 12.5, color: colors.muted),
                  lineHeight: 21.25,
                  onPoint: true,
                ),
              ],
            ),
          ),
          for (final (kind, name, says) in kinds) _row(kind, name, says),
        ],
      ),
    ),
  );
}

/// The way from the switch of the ghareeb to its books in «المحتوى», with the name of the one that marks the page.
class _BookRow extends StatelessWidget {
  const _BookRow({required this.name, required this.colors, required this.onTap});
  final String name;
  final MobinColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = colors, ui = TextStyle(fontFamily: 'IBM Plex Sans Arabic', color: c.ink, fontWeight: FontWeight.w400, fontSize: 13, height: 1.5);
    return Semantics(
      button: true,
      label: 'الكتاب: $name. غيّره من «المحتوى»',
      excludeSemantics: true,
      child: GestureDetector(
        key: const ValueKey('wm-book'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 46),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: c.panel,
            border: Border.all(color: c.line),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              Text('الكتاب', style: ui.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(width: 10),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: name,
                        style: TextStyle(color: c.ink, fontWeight: FontWeight.w700),
                      ),
                      const TextSpan(text: ' · غيّره من «المحتوى» ‹'),
                    ],
                  ),
                  key: const ValueKey('wm-bookn'),
                  textAlign: TextAlign.end,
                  style: ui.copyWith(color: c.muted),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The name of a choice folded away, what it says now, and the sign that opens it.
class _Folded extends StatelessWidget {
  const _Folded({super.key, required this.title, required this.now, required this.open, required this.colors, required this.label, required this.onTap});
  final Widget title;
  final String now, label;
  final bool open;
  final MobinColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    expanded: open,
    label: now.isEmpty ? label : '$label: $now',
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: LayoutBuilder(
        builder: (context, box) => Row(
          children: [
            Expanded(child: title),
            const SizedBox(width: 10),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: box.maxWidth * .52),
              child: ExcludeSemantics(
                child: SizedBox(
                  height: 33,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          now,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontFamily: 'IBM Plex Sans Arabic', fontSize: 13.5, height: 21 / 13.5, color: colors.muted),
                        ),
                      ),
                      const SizedBox(width: 6),
                      AnimatedRotation(
                        turns: open ? -.25 : 0,
                        duration: const Duration(milliseconds: 150),
                        child: Text(
                          '›',
                          style: TextStyle(fontFamily: 'IBM Plex Sans Arabic', fontSize: 16, height: 1, color: colors.muted),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
