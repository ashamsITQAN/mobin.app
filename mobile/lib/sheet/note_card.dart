// «تعليقاتي وتدبراتي»: the reader's own note on a word, an ayah, a surah or a page (the web app's notesCard()): a
// title, the note, the colour it is highlighted in on the page, its tags; kept by itself while it is written, with
// the day it was written and the day it was last changed; copied, or taken away.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/stats.dart';
import '../data/dates.dart';
import '../data/mine.dart';
import '../data/place.dart';
import '../media/sound_bar.dart';
import '../media/sounds.dart';
import '../ui/colors.dart';
import '../ui/dot.dart';
import '../ui/exact_text.dart';
import 'rich_text.dart' show directionOf;

const _ui = 'IBM Plex Sans Arabic';

/// The width of a space between words in the app's face, for writing of size one.
const _space = .23609;

/// The room around the writing in a box that is written in, [side] from each side and [above] over and under it. The
/// engine keeps three points at the writing's end for the mark of where one writes; a browser keeps none.
EdgeInsets _inBox(double side, [double above = 0]) => EdgeInsets.fromLTRB(side, above, side - 3, above);

/// «كُتب … · عُدّل …»: the day a note was written and, when it is another, the day it was last changed.
String noteDates(Map<String, dynamic> v) {
  final c = (v['c'] ?? v['u']) as int, u = (v['u'] ?? c) as int;
  return 'كُتب ${fmtDate(c)}${fmtDate(u) != fmtDate(c) ? ' · عُدّل ${fmtDate(u)}' : ''}';
}

/// A note as plain writing, to copy or send: the ayah, the place, the title, the note, and who wrote it and when
/// (the web app's itemText()).
String noteText(String id, Map<String, dynamic> v, {required String ayah, required String Function(int surah) surahName, required String author}) {
  final a = id.split(':'), lv = a[0];
  final place = switch (lv) {
    'page' => 'الصفحة ${v['page']}',
    'surah' => surahName((v['surah'] as num).toInt()),
    _ => '${surahName(int.parse(a[1]))}: ${a[2]}${lv == 'word' ? ' · الكلمة «${v['text'] ?? ''}»' : ''}',
  };
  final title = '${v['title'] ?? ''}';
  return '${ayah.isEmpty ? '' : '﴿$ayah﴾ '}[$place]\n\n${title.isEmpty ? '' : '$title\n\n'}${v['t']}\n\n— ${author.isEmpty ? '' : '$author · '}${noteDates(v)}';
}

class NoteCard extends StatefulWidget {
  const NoteCard({
    super.key,
    required this.level,
    required this.place,
    required this.mine,
    required this.colors,
    required this.onChanged,
    required this.onToast,
    required this.ayahText,
    required this.surahName,
    this.onShare,
    this.onName,
    this.sounds,
    this.soundFiles,
    this.reciting,
  });
  final Level level;
  final Place place;
  final Mine mine;
  final MobinColors colors;

  /// The note was kept, changed or taken away: the page and the window show it.
  final VoidCallback onChanged;
  final ValueChanged<String> onToast;

  /// The ayah as commonly written, for the copy.
  final Future<String> Function(int page, String ayah) ayahText;
  final String Function(int surah) surahName;

  /// «مشاركة»: the note, once what was written is kept (the window's «مشاركة»).
  final VoidCallback? onShare;

  /// The first note ever is about to be written and the reader has not been asked whose name signs the notes: asks,
  /// and says whether it did (the box being written in then lets go).
  final bool Function(VoidCallback then)? onName;

  /// A voice comment: the device's sound and where it is kept; and whether a recitation is listening now.
  final Sounds? sounds;
  final SoundFiles? soundFiles;
  final bool Function()? reciting;

  static const later = 'يأتي في مرحلة قادمة من نسخة التجربة.';
  static const dictation = '🎙 للإملاء بصوتك: اضغط في خانة التعليق، ثم اضغط الميكروفون في لوحة المفاتيح وتكلّم، فيُكتب كلامك وأنت تتكلم.';
  static const auto = 'تلقائي (لون الوسم، وإلا الأصفر)';
  static const kept = 'يُحفظ تلقائيًّا أثناء الكتابة.';
  static const tagWaits = 'يُحفظ الوسم مع التعليق عند كتابة نصه أو عنوانه.';

  /// The name a note is kept under: its level and its place ("ayah:2:7").
  static String idOf(Level level, Place at) =>
      '${level.name}:${switch (level) {
        Level.word => at.word!,
        Level.ayah => at.ayah!,
        Level.surah => '${at.surah}',
        Level.page => '${at.page}',
      }}';

  @override
  State<NoteCard> createState() => NoteCardState();
}

class NoteCardState extends State<NoteCard> {
  late final String id = NoteCard.idOf(widget.level, widget.place);
  late final Map<String, dynamic>? _first = widget.mine.note(id);
  late final _title = TextEditingController(text: '${_first?['title'] ?? ''}'), _text = TextEditingController(text: '${_first?['t'] ?? ''}'), _tag = TextEditingController();
  late final _titleFocus = FocusNode(), _textFocus = FocusNode(), _tagFocus = FocusNode();
  late final List<String> _tags = Mine.tagsOf(_first);
  late String _col = '${_first?['col'] ?? ''}';

  // the voice comment: kept with the note ({id, ms, type}); one being recorded, since when, and its clock
  late Map<String, dynamic>? _voice = _first?['voice'] is Map ? Map<String, dynamic>.from(_first!['voice'] as Map) : null;
  VoiceTake? _taking;
  String? _takingPath;
  int _takingFrom = 0, _takingMs = 0;
  Timer? _takingTick;
  static const voiceMax = 180000;
  Timer? _timer, _revealing;
  bool _choosing = false; // the list of colours is open

  Map<String, dynamic>? get note => widget.mine.note(id);
  List<String> get tags => List.unmodifiable(_tags);
  String get colour => _col;

  @override
  void initState() {
    super.initState();
    for (final f in [_titleFocus, _textFocus]) {
      f.addListener(() {
        if (!f.hasFocus) return flush(); // (leaving the box keeps what was written at once)
        // the first note ever: whose name signs it?
        final asked =
            widget.onName?.call(() {
              if (mounted) f.requestFocus(); // (answered: back to the box that was about to be written in)
            }) ??
            false;
        if (asked) return f.unfocus();
        _reveal(f);
      });
    }
    _tagFocus.addListener(() {
      setState(() {});
      if (_tagFocus.hasFocus) _reveal(_tagFocus);
    });
  }

  @override
  void dispose() {
    // (what was written and not kept yet is kept as the window goes)
    if (_timer?.isActive ?? false) {
      _timer!.cancel();
      _save(quiet: true);
      final changed = widget.onChanged; // (the page shows it once this frame is over: nothing is built anew in it)
      WidgetsBinding.instance.addPostFrameCallback((_) => changed());
    }
    _revealing?.cancel();
    _takingTick?.cancel();
    unawaited(_taking?.stop()); // (a voice being recorded as the window goes is let go)
    for (final c in [_title, _text, _tag]) {
      c.dispose();
    }
    for (final f in [_titleFocus, _textFocus, _tagFocus]) {
      f.dispose();
    }
    super.dispose();
  }

  /// Once the keyboard is up, the box being written in is brought to the middle of the window (the web app's
  /// reveal()), so nothing written is hidden behind the keyboard.
  void _reveal(FocusNode f) {
    _revealing?.cancel();
    _revealing = Timer(const Duration(milliseconds: 350), () {
      final at = f.context;
      if (mounted && f.hasFocus && at != null) Scrollable.ensureVisible(at, alignment: .5, duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
    });
  }

  // A voice comment: at most 3 minutes, recorded here, kept on this device (the web app's vbtn).
  Future<void> _voiceGo() async {
    if (_taking != null) return _voiceStop();
    if (widget.reciting?.call() ?? false) return widget.onToast('أنهِ التسميع أولًا، ثم سجّل تعليقك.');
    if (widget.onName?.call(_voiceGo) ?? false) return;
    final s = widget.sounds, dir = widget.soundFiles?.dir;
    if (s == null || dir == null) return widget.onToast('هذا الجهاز لا يسجّل الصوت.');
    final path = '${dir.path}/voice/.taking.m4a';
    try {
      _taking = await s.record(path);
    } catch (_) {
      return widget.onToast('لم يُسمح باستعمال الميكروفون.');
    }
    if (!mounted) {
      unawaited(_taking!.stop());
      return;
    }
    _takingPath = path;
    _takingFrom = DateTime.now().millisecondsSinceEpoch;
    _takingMs = 0;
    _takingTick = Timer.periodic(const Duration(milliseconds: 250), (_) {
      setState(() => _takingMs = DateTime.now().millisecondsSinceEpoch - _takingFrom);
      if (_takingMs >= voiceMax) _voiceStop();
    });
    setState(() {});
  }

  Future<void> _voiceStop() async {
    final take = _taking, path = _takingPath;
    if (take == null) return;
    _taking = null;
    _takingTick?.cancel();
    final now = DateTime.now().millisecondsSinceEpoch, ms = math.min(voiceMax, now - _takingFrom);
    var ok = false;
    try {
      ok = await take.stop();
    } catch (_) {}
    if (ok && ms > 700 && path != null) {
      final nid = 'vn$now', to = widget.soundFiles!.voice(nid)!;
      try {
        await to.parent.create(recursive: true);
        await File(path).rename(to.path);
        final old = _voice;
        if (old != null) await _voiceFile(old)?.delete().catchError((Object _) => File(''));
        _voice = {'id': nid, 'ms': ms, 'type': 'audio/mp4'};
        stats?.ev('nv');
        flush();
      } catch (_) {}
    }
    if (mounted) setState(() {});
  }

  File? _voiceFile(Map<String, dynamic> v) => widget.soundFiles?.voice('${v['id']}');

  Future<void> _voiceDelete() async {
    final v = _voice;
    if (v == null) return;
    await _voiceFile(v)?.delete().catchError((Object _) => File(''));
    _voice = null;
    flush();
    if (mounted) setState(() {});
  }

  void _typed() {
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 400), _save);
    setState(() {}); // (the direction of the writing follows its first letter)
  }

  /// Keeps the note now.
  void flush() {
    _timer?.cancel();
    _save();
  }

  void _save({bool quiet = false}) {
    final t = _text.text.trim(), title = _title.text.trim(), old = note, at = widget.place;
    if (t.isNotEmpty || title.isNotEmpty || _voice != null) {
      final same =
          old != null && old['t'] == t && '${old['title'] ?? ''}' == title && '${old['col'] ?? ''}' == _col && _sameTags(Mine.tagsOf(old), _tags) && jsonEncode(old['voice']) == jsonEncode(_voice);
      if (same) return;
      if ((t.isNotEmpty || title.isNotEmpty) && '${old?['t'] ?? ''}${old?['title'] ?? ''}'.isEmpty) stats?.ev('nt');
      widget.mine.setNote(id, {
        't': t,
        if (_voice != null) 'voice': _voice,
        if (title.isNotEmpty) 'title': title,
        if (_tags.isNotEmpty) 'tags': [..._tags],
        if (_col.isNotEmpty) 'col': _col,
        'page': at.page,
        'surah': at.surah,
        if (widget.level == Level.word) 'text': at.text,
      });
    } else if (old != null) {
      widget.mine.setNote(id, null);
    } else {
      return;
    }
    if (quiet) return;
    if (mounted) setState(() {});
    widget.onChanged();
  }

  static bool _sameTags(List<String> a, List<String> b) => a.length == b.length && [for (var i = 0; i < a.length; i++) a[i] == b[i]].every((x) => x);

  void addTag() {
    final t = _tag.text.replaceFirst(RegExp(r'^#+'), '').trim().replaceAll(RegExp(r'\s+'), ' ');
    if (t.isEmpty) return _tagFocus.requestFocus();
    if (!_tags.contains(t)) {
      _tags.add(t);
      stats?.ev('tg');
    }
    _tag.clear();
    flush();
    setState(() {});
    if (_text.text.trim().isEmpty && _title.text.trim().isEmpty) widget.onToast(NoteCard.tagWaits);
  }

  void removeTag(String t) {
    _tags.remove(t);
    flush();
    setState(() {});
  }

  void chooseColour(String hex) {
    setState(() {
      _col = hex;
      _choosing = false;
    });
    flush();
  }

  Future<void> copy() async {
    flush();
    final v = note;
    if (v == null) return;
    final a = id.split(':'), ayah = a[0] == 'ayah' || a[0] == 'word' ? await widget.ayahText((v['page'] as num).toInt(), '${a[1]}:${a[2]}') : '';
    try {
      await Clipboard.setData(
        ClipboardData(
          text: noteText(id, v, ayah: ayah, surahName: widget.surahName, author: widget.mine.author),
        ),
      );
      widget.onToast('نُسخ النص.');
    } catch (_) {
      widget.onToast('تعذّر النسخ.');
    }
  }

  /// «حذف»: the note is emptied and taken away.
  void delete() {
    _timer?.cancel();
    _text.clear();
    _title.clear();
    final old = note;
    if (old != null) widget.mine.setNote(id, null);
    setState(() {
      _tags.clear();
      _col = '';
    });
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.colors, ui = TextStyle(fontFamily: _ui, color: c.ink, fontWeight: FontWeight.w400), v = note;
    final tagColours = widget.mine.tagColours;
    const hint = Color(0xFF757575);
    BoxDecoration box(double radius, {Color? fill}) => BoxDecoration(
      color: fill ?? c.paper,
      border: Border.all(color: c.line),
      borderRadius: BorderRadius.circular(radius),
    );
    // one line of the app's own writing, standing where a browser sets it
    Widget said(String s, double size, double line, {Color? color, FontWeight? weight}) => ExactText(
      s,
      style: ui.copyWith(fontSize: size, color: color, fontWeight: weight),
      lineHeight: line,
      hug: true,
      onPoint: true,
    );
    // a small word in a round frame over the card: whose the note is
    Widget tag(String name, Color colour) => Container(
      height: 19,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        border: Border.all(color: colour == c.muted ? c.line : colour),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Center(widthFactor: 1, child: said(name, 11, 17, color: colour)),
    );
    Widget button(String name, VoidCallback onTap, {required double height, required double size, required double line, double pad = 10, bool dim = false, bool dotted = false, Key? key}) => Semantics(
      button: true,
      label: name,
      excludeSemantics: true,
      child: GestureDetector(
        key: key,
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Opacity(
          opacity: dim ? .45 : 1,
          child: Container(
            height: height,
            padding: EdgeInsets.symmetric(horizontal: pad),
            decoration: box(8),
            child: Center(
              widthFactor: 1,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (dotted) ...[Dot(size: size, line: line, color: c.ink), SizedBox(width: _space * size)],
                  said(name, size, line),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    final naskh = TextStyle(fontFamily: 'Amiri', fontSize: 17, height: 1.9, leadingDistribution: TextLeadingDistribution.even, color: c.ink, fontWeight: FontWeight.w400);
    // a box to write in, with the words that say what it is for while it is empty (drawn here and not by the box:
    // they stand where a browser sets them, three points further in than the box's own writing begins)
    Widget hinted(TextEditingController t, Widget words, {required String label, required Widget child, bool top = false}) => Semantics(
      label: label,
      child: Stack(
        children: [
          if (t.text.isEmpty)
            Positioned.fill(
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 3),
                    child: Align(alignment: top ? Alignment.topRight : Alignment.centerRight, child: words),
                  ),
                ),
              ),
            ),
          child,
        ],
      ),
    );
    TextDirection dir(TextEditingController t) => t.text.trim().isEmpty ? TextDirection.rtl : directionOf(t.text);

    final chosen = noteColours.where((x) => x.$1 == _col).firstOrNull;
    final acts = v == null ? const <(String, String)>[] : const [('مشاركة', 'note-share'), ('نسخ النص', 'note-copy'), ('حذف', 'note-delete')];
    final small = ui.copyWith(fontSize: 12.5, height: 19 / 12.5), dates = ui.copyWith(fontSize: 12, color: c.muted);
    double wide(String s, TextStyle style) {
      final p = TextPainter(
        text: TextSpan(text: s, style: DefaultTextStyle.of(context).style.merge(style)),
        textDirection: TextDirection.rtl,
      )..layout();
      final w = p.width;
      p.dispose();
      return w;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [tag('شخصي', c.muted), const SizedBox(width: 6), tag('خاص بك', c.mark)]),
        const SizedBox(height: 6),
        // the title
        Container(
          height: 38,
          padding: _inBox(10),
          alignment: Alignment.center,
          decoration: box(8),
          child: hinted(
            _title,
            said('عنوان التعليق (اختياري)', 15, 22, color: hint, weight: FontWeight.w600),
            label: 'عنوان التعليق',
            child: TextField(
              key: const ValueKey('note-title'),
              controller: _title,
              focusNode: _titleFocus,
              onChanged: (_) => _typed(),
              maxLength: 80,
              maxLengthEnforcement: MaxLengthEnforcement.enforced,
              textDirection: dir(_title),
              cursorColor: c.ink,
              style: ui.copyWith(fontSize: 15, height: 22 / 15, fontWeight: FontWeight.w600),
              decoration: const InputDecoration.collapsed(hintText: null).copyWith(counterText: ''),
            ),
          ),
        ),
        const SizedBox(height: 6),
        // the note
        Container(
          height: 150,
          padding: _inBox(12, 10),
          decoration: box(10),
          child: hinted(
            _text,
            Text('اكتب تعليقًا أو تدبرًا حول هذه ${levelNames[widget.level]}…', style: naskh.copyWith(color: hint)),
            label: 'تعليقي على ${levelNames[widget.level]}',
            top: true,
            child: TextField(
              key: const ValueKey('note-text'),
              controller: _text,
              focusNode: _textFocus,
              onChanged: (_) => _typed(),
              maxLines: null,
              expands: true,
              keyboardType: TextInputType.multiline,
              textAlignVertical: TextAlignVertical.top,
              textDirection: dir(_text),
              cursorColor: c.ink,
              style: naskh,
              strutStyle: const StrutStyle(fontFamily: 'Amiri', fontSize: 17, height: 1.9, leadingDistribution: TextLeadingDistribution.even, forceStrutHeight: true),
              decoration: const InputDecoration.collapsed(hintText: null),
            ),
          ),
        ),
        const SizedBox(height: 14),
        // speaking instead of writing: the keyboard's own microphone
        ExactText(
          NoteCard.dictation,
          key: const ValueKey('note-dict'),
          style: ui.copyWith(fontSize: 13, color: c.muted),
          lineHeight: 19,
          onPoint: true,
        ),
        const SizedBox(height: 8),
        // a note in the reader's voice: the button, what it holds or how long it has been recording, and its sound
        Builder(
          builder: (context) {
            final v = _voice, file = v == null ? null : _voiceFile(v), here = file != null && file.existsSync(), live = _taking != null;
            final label = live
                ? '● يسجّل الآن: ${clockMs(_takingMs)} من ${clockMs(voiceMax)}'
                : (v == null ? '' : 'تعليق صوتي · ${clockMs((v['ms'] as num?)?.toInt() ?? 0)}${here ? '' : ' · في Drive، يصل بالمزامنة'}');
            final col = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 6,
              children: [
                button(
                  live ? '■ إيقاف التسجيل' : (v != null ? 'تسجيل جديد بدل هذا' : 'تعليق صوتي (٣ دقائق)'),
                  _voiceGo,
                  height: 40,
                  size: 14,
                  line: 18.2,
                  dotted: v == null && !live,
                  key: const ValueKey('note-voice'),
                ),
                if (label.isNotEmpty)
                  ExactText(
                    label,
                    key: const ValueKey('note-voice-said'),
                    style: ui.copyWith(fontSize: 13, color: live ? c.gharib : c.muted, fontWeight: live ? FontWeight.w600 : FontWeight.w400),
                    lineHeight: 19,
                    onPoint: true,
                  ),
                if (v != null && !live) button('حذف التسجيل', _voiceDelete, height: 40, size: 14, line: 18.2, key: const ValueKey('note-voice-del')),
                if (here && !live && widget.sounds != null) SoundBar(key: ValueKey('note-voice-play-${v!['id']}'), path: file.path, sounds: widget.sounds!, colors: c),
              ],
            );
            // (half the row, beside the dictation's place; the whole row once it holds the sound)
            return here && !live
                ? col
                : Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: FractionallySizedBox(
                      widthFactor: .5,
                      child: Padding(padding: const EdgeInsetsDirectional.only(end: 4), child: col),
                    ),
                  );
          },
        ),
        const SizedBox(height: 10),
        // its colour on the page, and its tags
        Container(
          key: const ValueKey('note-meta'),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            border: Border.all(color: c.line),
            borderRadius: BorderRadius.circular(10),
          ),
          child: LayoutBuilder(
            builder: (context, room) {
              final label = ui.copyWith(fontSize: 13, height: 19 / 13, color: c.muted, fontWeight: FontWeight.w600);
              final first = math.max(wide('لون التمييز', label), wide('الوسوم', label));
              Widget named(String name, Widget child) => Row(
                children: [
                  SizedBox(
                    width: first,
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: said(name, 13, 19, color: c.muted, weight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: child),
                ],
              );
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  named(
                    'لون التمييز',
                    Row(
                      children: [
                        Expanded(
                          child: Semantics(
                            button: true,
                            label: 'لون تمييز هذا التعليق',
                            value: chosen?.$2 ?? NoteCard.auto,
                            excludeSemantics: true,
                            child: GestureDetector(
                              key: const ValueKey('note-colour'),
                              behavior: HitTestBehavior.opaque,
                              onTap: () {
                                FocusManager.instance.primaryFocus?.unfocus();
                                setState(() => _choosing = !_choosing);
                              },
                              child: Container(
                                height: 34,
                                padding: const EdgeInsetsDirectional.only(start: 10, end: 2.5),
                                decoration: box(8),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: ClipRect(
                                        child: Align(alignment: AlignmentDirectional.centerStart, child: said(chosen?.$2 ?? NoteCard.auto, 13, 19)),
                                      ),
                                    ),
                                    CustomPaint(size: const Size(9, 5.5), painter: _Chevron(c.ink)),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        // a patch of the colour chosen, as strong as the page shows it
                        Container(
                          key: const ValueKey('note-patch'),
                          width: 34,
                          height: 34,
                          decoration: box(8, fill: colourOf(_col)?.withValues(alpha: .55) ?? const Color(0x00000000)),
                        ),
                      ],
                    ),
                  ),
                  if (_choosing) ...[
                    const SizedBox(height: 6),
                    Container(
                      decoration: box(8),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final (hex, name) in [('', NoteCard.auto), ...noteColours])
                            Semantics(
                              button: true,
                              selected: hex == _col,
                              label: name,
                              excludeSemantics: true,
                              child: GestureDetector(
                                key: ValueKey('note-col-${hex.isEmpty ? 'auto' : hex.substring(1)}'),
                                behavior: HitTestBehavior.opaque,
                                onTap: () => chooseColour(hex),
                                child: Container(
                                  height: 36,
                                  color: hex == _col ? c.tint : null,
                                  padding: const EdgeInsets.symmetric(horizontal: 10),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 18,
                                        height: 18,
                                        decoration: BoxDecoration(
                                          color: colourOf(hex)?.withValues(alpha: .55),
                                          border: Border.all(color: c.line),
                                          borderRadius: BorderRadius.circular(5),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          name,
                                          style: ui.copyWith(fontSize: 13, height: 19 / 13, fontWeight: hex == _col ? FontWeight.w600 : FontWeight.w400),
                                        ),
                                      ),
                                      // (the one chosen says so by a sign, not by its ground alone)
                                      if (hex == _col)
                                        Text(
                                          '✓',
                                          style: ui.copyWith(fontSize: 13, height: 19 / 13, color: c.accent),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  named(
                    'الوسوم',
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_tags.isNotEmpty) ...[
                          Wrap(
                            spacing: 4,
                            runSpacing: 4,
                            children: [
                              for (final t in _tags)
                                Container(
                                  key: ValueKey('note-tag-$t'),
                                  height: 25,
                                  padding: const EdgeInsetsDirectional.only(start: 4, end: 9),
                                  decoration: BoxDecoration(
                                    color: colourOf(tagColours[t])?.withValues(alpha: .35),
                                    border: Border.all(color: c.line),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      // (the two stand on one line of writing: the smaller begins a point lower)
                                      Padding(
                                        padding: const EdgeInsetsDirectional.only(top: 2, end: _space * 13),
                                        child: said('#$t', 13, 19),
                                      ),
                                      Semantics(
                                        button: true,
                                        label: 'إزالة الوسم $t',
                                        excludeSemantics: true,
                                        child: GestureDetector(
                                          key: ValueKey('note-untag-$t'),
                                          behavior: HitTestBehavior.opaque,
                                          onTap: () => removeTag(t),
                                          child: Padding(padding: const EdgeInsets.fromLTRB(4, 1, 4, 0), child: said('×', 14, 21)),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 6),
                        ],
                        Row(
                          children: [
                            Expanded(
                              child: Container(
                                height: 34,
                                padding: _inBox(10),
                                alignment: Alignment.center,
                                decoration: box(8),
                                child: hinted(
                                  _tag,
                                  said('وسم جديد', 13.5, 21, color: hint),
                                  label: 'وسم جديد',
                                  child: TextField(
                                    key: const ValueKey('note-tag'),
                                    controller: _tag,
                                    focusNode: _tagFocus,
                                    onChanged: (_) => setState(() {}),
                                    onSubmitted: (_) => addTag(),
                                    textInputAction: TextInputAction.done,
                                    maxLength: 30,
                                    cursorColor: c.ink,
                                    style: ui.copyWith(fontSize: 13.5, height: 21 / 13.5),
                                    decoration: const InputDecoration.collapsed(hintText: null).copyWith(counterText: ''),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            button('إضافة وسم', addTag, height: 34, size: 13.5, line: 21, pad: 14, key: const ValueKey('note-add-tag')),
                          ],
                        ),
                        // the reader's own tags that begin as what is being written: a touch takes one
                        if (_tagFocus.hasFocus)
                          () {
                            final typed = _tag.text.replaceFirst(RegExp(r'^#+'), '').trim();
                            final known = [
                              for (final t in widget.mine.allTags)
                                if (!_tags.contains(t) && t.startsWith(typed) && t != typed) t,
                            ].take(6).toList();
                            if (known.isEmpty) return const SizedBox();
                            return Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Wrap(
                                spacing: 4,
                                runSpacing: 4,
                                children: [
                                  for (final t in known)
                                    TextFieldTapRegion(
                                      child: GestureDetector(
                                        key: ValueKey('note-known-$t'),
                                        behavior: HitTestBehavior.opaque,
                                        onTap: () {
                                          _tag.text = t;
                                          addTag();
                                        },
                                        child: Container(
                                          height: 25,
                                          padding: const EdgeInsets.symmetric(horizontal: 9),
                                          alignment: Alignment.center,
                                          decoration: BoxDecoration(
                                            border: Border.all(color: c.line),
                                            borderRadius: BorderRadius.circular(999),
                                          ),
                                          child: Text(
                                            '#$t',
                                            style: ui.copyWith(fontSize: 13, height: 19 / 13, color: c.muted),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            );
                          }(),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 6),
        // when it was written, and what can be done with it
        LayoutBuilder(
          builder: (context, room) {
            final when = v == null ? NoteCard.kept : noteDates(v);
            if (acts.isEmpty) {
              return Padding(
                padding: const EdgeInsets.only(top: 2),
                child: ExactText(when, style: dates, lineHeight: 18, onPoint: true),
              );
            }
            // (the two share the row as a browser's flex shares it: each gives way by its own width's part)
            final widths = [for (final (name, _) in acts) wide(name, small) + 22];
            final all = widths.reduce((a, b) => a + b) + 6 * (acts.length - 1), text = wide(when, dates), have = room.maxWidth - 8;
            final over = text + all > have;
            final forActs = over ? math.max(widths.reduce(math.max), have * all / (text + all)) : all;
            return Row(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: ExactText(when, style: dates, lineHeight: 18, onPoint: true),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: forActs,
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final (name, key) in acts)
                        button(
                          name,
                          switch (key) {
                            'note-copy' => copy,
                            'note-delete' => delete,
                            _ when widget.onShare != null => () {
                              flush();
                              if (widget.mine.note(NoteCard.idOf(widget.level, widget.place)) != null) widget.onShare!();
                            },
                            _ => () => widget.onToast(NoteCard.later),
                          },
                          height: 27,
                          size: 12.5,
                          line: 19,
                          dim: key == 'note-share' && widget.onShare == null,
                          key: ValueKey(key),
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// The small arrow of a box that opens a list.
class _Chevron extends CustomPainter {
  _Chevron(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      Path()
        ..moveTo(.9, .9)
        ..lineTo(size.width / 2, size.height - .9)
        ..lineTo(size.width - .9, .9),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.miter,
    );
  }

  @override
  bool shouldRepaint(_Chevron old) => old.color != color;
}
