// «اسمك في تعليقاتك»: asked once, the first time the reader is about to write a note: the name that signs what they
// share of their notes (the web app's #whoami window). It stays on the phone and in the reader's backup, and can be
// changed in the settings' «بياناتي».
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../ui/colors.dart';
import '../ui/exact_text.dart';
import 'rich_text.dart' show directionOf;

class NameWindow extends StatefulWidget {
  const NameWindow({super.key, required this.colors, required this.onDone});
  final MobinColors colors;

  /// The name to keep, or nothing when the reader puts the question off («ليس الآن», ×).
  final ValueChanged<String?> onDone;

  static const title = 'اسمك في تعليقاتك';
  static const sub = 'يُوقَّع به ما تنشره أو تشاركه من تعليقاتك وتدبراتك';
  static const words = 'اكتب الاسم الذي تحب أن يظهر تحت تعليقاتك عند مشاركتها. يبقى على جهازك وفي نسختك الاحتياطية، وتستطيع تغييره متى شئت من الإعدادات ← «بياناتي».';
  static const example = 'مثال: محمد عبد الرحمن';

  /// «حُفظ اسمك: …», said once the name is kept.
  static String kept(String name) => 'حُفظ اسمك: $name';

  @override
  State<NameWindow> createState() => _NameWindowState();
}

class _NameWindowState extends State<NameWindow> {
  final _name = TextEditingController(), _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    // (the box is ready to be written in as the window opens)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _keep() {
    final n = _name.text.trim();
    if (n.isEmpty) return _focus.requestFocus(); // (no name written: the box waits for one)
    widget.onDone(n);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.colors, ui = TextStyle(fontFamily: 'IBM Plex Sans Arabic', color: c.ink, fontWeight: FontWeight.w400);
    const hint = Color(0xFF757575);
    Widget button(String name, VoidCallback onTap, {bool main = false, required Key key}) => Semantics(
      button: true,
      label: name,
      excludeSemantics: true,
      child: GestureDetector(
        key: key,
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: 33,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: main ? c.accent : c.paper,
            border: Border.all(color: main ? c.accent : c.line),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Center(
            widthFactor: 1,
            child: ExactText(
              name,
              style: ui.copyWith(fontSize: 13, color: main ? c.panel : c.ink, fontWeight: main ? FontWeight.w600 : FontWeight.w400),
              lineHeight: 19,
              hug: true,
            ),
          ),
        ),
      ),
    );
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      label: 'اسمك في التعليقات',
      explicitChildNodes: true,
      child: Container(
        decoration: BoxDecoration(
          color: c.panel,
          border: Border.all(color: c.line),
          borderRadius: BorderRadius.circular(14),
          boxShadow: const [BoxShadow(color: Color.fromRGBO(0, 0, 0, .28), offset: Offset(0, 12), blurRadius: 33.77)],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ExactText(NameWindow.title, style: ui.copyWith(fontSize: 18, fontWeight: FontWeight.w600), lineHeight: 27),
                        ExactText(NameWindow.sub, style: ui.copyWith(fontSize: 13, color: c.muted), lineHeight: 19),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Semantics(
                    button: true,
                    label: 'إغلاق',
                    excludeSemantics: true,
                    child: GestureDetector(
                      key: const ValueKey('name-close'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () => widget.onDone(null),
                      child: Container(
                        width: 34,
                        height: 34,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          border: Border.all(color: c.line),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text('×', style: ui.copyWith(fontSize: 18, height: 1)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ExactText(NameWindow.words, style: ui.copyWith(fontSize: 12, color: c.muted), lineHeight: 18),
                    const SizedBox(height: 10),
                    Container(
                      height: 44,
                      // (the engine keeps three points at the writing's end for the mark of where one writes)
                      padding: const EdgeInsets.fromLTRB(12, 0, 9, 0),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: c.paper,
                        border: Border.all(color: c.line),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Semantics(
                        label: 'اسمي في التعليقات',
                        child: Stack(
                          children: [
                            if (_name.text.isEmpty)
                              Positioned.fill(
                                child: IgnorePointer(
                                  child: ExcludeSemantics(
                                    child: Padding(
                                      padding: const EdgeInsets.only(right: 3),
                                      child: Align(
                                        alignment: Alignment.centerRight,
                                        child: ExactText(NameWindow.example, style: ui.copyWith(fontSize: 16, color: hint), lineHeight: 24, hug: true),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            TextField(
                              key: const ValueKey('name-box'),
                              controller: _name,
                              focusNode: _focus,
                              onChanged: (_) => setState(() {}),
                              onSubmitted: (_) => _keep(),
                              textInputAction: TextInputAction.done,
                              keyboardType: TextInputType.name,
                              autofillHints: const [AutofillHints.name],
                              maxLength: 60,
                              maxLengthEnforcement: MaxLengthEnforcement.enforced,
                              textDirection: _name.text.trim().isEmpty ? TextDirection.rtl : directionOf(_name.text),
                              cursorColor: c.ink,
                              style: ui.copyWith(fontSize: 16, height: 24 / 16),
                              decoration: const InputDecoration.collapsed(hintText: null).copyWith(counterText: ''),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: c.line)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  button('ليس الآن', () => widget.onDone(null), key: const ValueKey('name-later')),
                  button('حفظ الاسم', _keep, main: true, key: const ValueKey('name-keep')),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
