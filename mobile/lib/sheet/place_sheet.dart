// The window that opens for a place on the page: a word, an ayah, a surah or the page itself (the web app's #sheet and
// its paintSheet()). Its head names the place and offers the levels; under it the services of that level, one tab for
// each (services that belong together share a tab and a row of choices beneath it); then the ayah as printed and the
// chosen service's entry; at its foot the way to the next and the previous place.
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/ayat.dart';
import '../data/content.dart';
import '../data/meta.dart';
import '../data/mine.dart';
import '../data/place.dart';
import '../data/projects.dart';
import '../data/store.dart';
import '../data/tajweed.dart';
import '../data/topics.dart';
import '../mushaf/page_data.dart';
import '../mushaf/page_painter.dart' show PageMarks, PagePainter;
import '../media/sounds.dart';
import '../share/share_doc.dart';
import '../share/share_window.dart' show ShareChoices;
import '../space/space_window.dart' show noteWhere;
import '../ui/colors.dart';
import '../ui/dot.dart';
import '../ui/exact_text.dart';
import '../ui/icons.dart';
import '../ui/on_point.dart';
import '../ui/tips.dart';
import '../ui/tour.dart' show TourStep;
import 'ayah_block.dart';
import 'content_card.dart';
import 'mut_card.dart';
import 'note_card.dart';
import 'report_window.dart';
import 'topics_card.dart';
import 'word_rows.dart';

export '../data/place.dart';

/// What the window remembers while the app is open: the tab last chosen at each level, and the choice under a tab.
class SheetMemory {
  final tab = <Level, String>{};
  final sub = <String, String>{};
}

class PlaceSheet extends StatefulWidget {
  const PlaceSheet({
    super.key,
    required this.place,
    required this.level,
    required this.meta,
    required this.colors,
    required this.projects,
    required this.content,
    required this.store,
    required this.memory,
    required this.mine,
    required this.pageOf,
    required this.ayat,
    this.marks = PageMarks.none,
    this.mutFocus = '',
    required this.onLevel,
    required this.onStep,
    required this.onClose,
    required this.onToast,
    required this.onWord,
    required this.onJump,
    required this.onRules,
    required this.onShow,
    required this.onNoted,
    this.onShare,
    this.sounds,
    this.soundFiles,
    this.reciting,
    this.onHelp,
    this.onReport,
    this.pageLoad,
    this.onName,
    this.onListen,
    this.onListenSet,
  });

  /// «استماع» was pressed, and the small button beside it that opens the listening settings (shown while the
  /// reader has «تذكّر إعداداتي» on).
  final VoidCallback? onListen, onListenSet;
  final Place place;
  final Level level;
  final Meta meta;
  final MobinColors colors;
  final Projects projects;
  final ContentSource content;
  final Store store;
  final SheetMemory memory;

  /// The reader's notes.
  final Mine mine;

  /// A page of the mushaf if it has been read already (the ayah's printed copy is taken from it).
  final MushafPage? Function(int page) pageOf;

  /// The words of every ayah as commonly written (for the rows of an ayah's words).
  final AyatSource ayat;

  /// What the page colours («تمييز الكلمات»): the ayah's printed copy wears the same.
  final PageMarks marks;

  /// The word of a recurring phrase last pressed on the page ("2:7:10"): in its ayah's list of phrases, those that
  /// hold it come first.
  final String mutFocus;
  final ValueChanged<Level> onLevel;

  /// To the next (1) or the previous (-1) of the same kind.
  final ValueChanged<int> onStep;
  final VoidCallback onClose;
  final ValueChanged<String> onToast;

  /// Another word of the ayah was touched in its printed copy ("2:7:4", and its writing).
  final void Function(String word, String text) onWord;

  /// A touch on an ayah listed in a card (one that holds a phrase of this ayah): the window closes and the mushaf
  /// goes to its page, the ayah shaded.
  final void Function(int page, String ayah) onJump;

  /// «اختيار الأحكام الملوّنة»: the window closes and the settings open where the hukums coloured are chosen.
  final VoidCallback onRules;

  /// A touch on one of the page's subjects: the window closes and the subject's ayat are shaded on the page.
  final ValueChanged<Set<String>> onShow;

  /// A note was kept, changed or taken away: the page shades its place anew.
  final VoidCallback onNoted;

  /// Asks whose name signs the notes, the first time one is about to be written; says whether it asked.
  final bool Function(VoidCallback then)? onName;

  /// «مشاركة»: the window of sharing opens over this one with what is shown (none: the ayat alone), and what else it
  /// may offer.
  final void Function(ShareDoc? doc, ShareChoices choices)? onShare;

  /// A voice comment on a note: the device's sound, where it is kept, and whether a recitation listens now.
  final Sounds? sounds;
  final SoundFiles? soundFiles;
  final bool Function()? reciting;

  /// «؟»: a round of tips on what is shown and on the window's parts (sheetHelp).
  final void Function(List<TourStep> steps)? onHelp;

  /// «إبلاغ عن خطأ»: the service shown and the place, to report a mistake in its content to its publisher.
  final ValueChanged<ReportPlace>? onReport;

  /// A page of the mushaf, read when it is not at hand (the lines that ayat shared alone take).
  final Future<MushafPage> Function(int page)? pageLoad;

  /// What is said of a part of the window this trial does not have yet.
  static const later = 'يأتي في مرحلة قادمة من نسخة التجربة.';

  @override
  State<PlaceSheet> createState() => PlaceSheetState();
}

/// What the body shows: the place it was made for, the service and its entry.
class _Shown {
  _Shown(this.place, this.level, this.project, this.body, [this.books = const []]);
  final Place place;
  final Level level;
  final Project? project;
  final CardBody? body;

  /// The books of the ghareeb that have an entry here, the reader's own first, each with its entry (the first is
  /// [project] with [body]).
  final List<(Project, CardBody)> books;
}

class PlaceSheetState extends State<PlaceSheet> {
  List<Project> _list = const [];
  List<ProjectGroup> _groups = const [];
  ProjectGroup? _group;
  Project? _active;
  Set<Project> _empty = const {};
  _Shown? _shown;

  /// The word chosen among the rows of an ayah's words (marked on its row and on the printed copy).
  String? _picked;
  int _reveal = 0;

  /// The subject of the ayah open, named in the window's head while the reader has the thematic division on.
  Topic? _topic;
  String? _topicOf;

  String? get picked => _picked;
  int _token = 0;
  bool _live = false;
  final _tabs = ScrollController(), _body = ScrollController(), _tabsKey = GlobalKey(), _onKey = GlobalKey();

  /// The tabs now offered, the one open, and the service whose entry is shown (for the tests).
  List<String> get tabNames => [for (final g in _groups) g.name];
  String? get tabOpen => _group?.name;
  Project? get active => _active;
  Project? get shown => _shown?.project;
  bool isEmpty(Project p) => _empty.contains(p);

  Set<String> get _hidden {
    try {
      return {...(jsonDecode(widget.store.get('hidden', '[]')) as List).cast<String>()};
    } catch (_) {
      return const {};
    }
  }

  bool get _byAyah => widget.store.get('touch', 'ayah') == 'ayah';

  @override
  void initState() {
    super.initState();
    _paint();
    _live = true;
  }

  @override
  void didUpdateWidget(PlaceSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.place != widget.place || oldWidget.level != widget.level) _paint();
  }

  @override
  void dispose() {
    _token++;
    _tabs.dispose();
    _body.dispose();
    super.dispose();
  }

  void _set(VoidCallback f) => _live ? setState(f) : f();

  /// Whether each service of [list] has anything here; nothing when the answer takes longer than 1.2 s (the tabs are
  /// then shown as they are, none dimmed).
  Future<List<bool>?> _ask(List<Project> list, Level level, Place at) {
    final done = Completer<List<bool>?>();
    final wait = Timer(const Duration(milliseconds: 1200), () {
      if (!done.isCompleted) done.complete(null);
    });
    Future.wait([for (final p in list) widget.content.hasHere(p, level, at).catchError((_) => true)]).then((ok) {
      wait.cancel();
      if (!done.isCompleted) done.complete(ok);
    });
    return done.future;
  }

  /// «الصفحة ٣ · الموضوع: … (الآيات ٦–٧)» under an ayah's name, while the page is shaded by subjects.
  void _nameTopic() {
    final ayah = widget.level == Level.ayah && widget.store.get('topics', '0') == '1' ? widget.place.ayah : null;
    if (ayah == _topicOf) return;
    _topicOf = ayah;
    _topic = null;
    if (ayah == null) return;
    widget.content
        .topics()
        .then((t) {
          if (mounted && _topicOf == ayah) setState(() => _topic = t.ofKey(ayah));
        })
        .catchError((_) {});
  }

  Future<void> _paint() async {
    final token = ++_token, at = widget.place, level = widget.level;
    _nameTopic();
    final lang = widget.store.get('lang', 'ar');
    var list = widget.projects.listFor(level, byAyah: _byAyah, hidden: _hidden, lang: lang);
    // The books of the ghareeb are one tab, all of them open one after the other, the reader's own first (their entries
    // are short; Ahmad, 28 Dec 2026); a book with nothing for this ayah is left out.
    final own = widget.projects.gharib(widget.store.gharibBook), all = list.where((p) => p.marksWords && p.file != null).toList();
    var books = [...all.where((p) => identical(p, own)), ...all.where((p) => !identical(p, own))];
    if (books.length > 1) {
      final has = await Future.wait([for (final p in books) widget.content.hasHere(p, level, at).catchError((_) => true)]);
      if (token != _token || !mounted) return;
      final here = [
        for (final (i, p) in books.indexed)
          if (has[i]) p,
      ];
      books = here.isEmpty ? [books.first] : here;
      list = [
        for (final p in list)
          if (!all.contains(p) || identical(p, books.first)) p,
      ];
    }
    // A service with nothing for this place keeps its tab, dimmed: a tap on it says there is nothing here. The chosen
    // tab moves to the first that has content.
    final empty = <Project>{};
    if (list.length > 1) {
      final ok = await _ask(list, level, at);
      if (token != _token || !mounted) return;
      if (ok != null) {
        for (final (i, p) in list.indexed) {
          if (!ok[i]) empty.add(p);
        }
      }
    }
    if (list.isEmpty) {
      _set(() {
        _list = list;
        _groups = const [];
        _group = null;
        _active = null;
        _empty = empty;
        _shown = _Shown(at, level, null, null);
      });
      return;
    }
    final groups = Projects.groups(list);
    bool full(ProjectGroup g) => g.items.any((p) => !empty.contains(p));
    ProjectGroup? pick(bool Function(ProjectGroup g) test) {
      for (final g in groups) {
        if (test(g)) return g;
      }
      return null;
    }

    final group = pick((g) => g.id == widget.memory.tab[level] && full(g)) ?? pick(full) ?? groups.first;
    // Groups whose items are languages share one choice, so the surah's objectives follow the tafsir's language.
    final byLang = group.items.every((p) => p.lang != null), want = byLang ? null : (widget.memory.sub[group.id] ?? widget.store.get('sub-${group.id}', ''));
    Project? first(bool Function(Project p) test) {
      for (final p in group.items) {
        if (test(p)) return p;
      }
      return null;
    }

    final chosen = first((p) => byLang ? p.lang == lang : p.id == want);
    final active = (chosen != null && !empty.contains(chosen) ? chosen : null) ?? first((p) => !empty.contains(p)) ?? group.items.first;
    _set(() {
      _list = list;
      _groups = groups;
      _group = group;
      _active = active;
      _empty = empty;
    });
    _showTab();
    final body = await _card(active, level, at);
    final further = active.marksWords ? await Future.wait([for (final p in books.skip(1)) _card(p, level, at)]) : const <CardBody>[];
    if (token != _token || !mounted) return;
    setState(() {
      _shown = _Shown(at, level, active, body, [if (active.marksWords) (active, body), for (final (i, b) in further.indexed) (books[i + 1], b)]);
      _picked = null;
    });
    if (_body.hasClients) _body.jumpTo(0);
  }

  /// The entry of [p] for the place, or the line that stands for it.
  Future<CardBody> _card(Project p, Level level, Place at) async {
    if (p.notes) return const CardNote();
    if (p.topics) {
      // The subjects that fall on the page (the web app's topicsCard()): of each surah on it, those that hold any of
      // its ayat here.
      final Topics topics;
      try {
        topics = await widget.content.topics();
      } catch (_) {
        return const CardWord(TopicsCard.failed);
      }
      final pm = widget.meta.page(at.page);
      int part(String k, int i) => int.parse(k.split(':')[i]);
      final rows = <TopicLine>[];
      var proposed = false;
      for (final s in pm.surahs) {
        final lo = s == part(pm.first, 0) ? part(pm.first, 1) : 1, hi = s == part(pm.last, 0) ? part(pm.last, 1) : widget.meta.surahs[s]!.ayahs;
        for (final t in topics.by[s] ?? const <Topic>[]) {
          if (t.to < lo || t.from > hi) continue;
          if (t.proposed) proposed = true;
          final before = t.from < lo, after = t.to > hi;
          rows.add(
            TopicLine(
              title: t.title.isEmpty ? TopicsCard.untitled : t.title,
              where:
                  '${widget.meta.surahName(s)} · ${t.range}${before && after
                      ? ' · يبدأ قبل هذه الصفحة ويمتد بعدها'
                      : before
                      ? ' · يبدأ قبل هذه الصفحة'
                      : after
                      ? ' · يمتد بعد هذه الصفحة'
                      : ''}',
              odd: t.odd,
              ayat: {for (var a = t.from < lo ? lo : t.from; a <= (t.to > hi ? hi : t.to); a++) '$s:$a'},
            ),
          );
        }
      }
      return rows.isEmpty ? const CardWord(TopicsCard.none) : CardTopics(rows, proposed: proposed);
    }
    if (p.tj) {
      // The hukums of tajweed on the ayah or the word, with their colours (the web app's tajweedCard()).
      try {
        final (rules, rows) = await (widget.content.tajweedRules(), widget.content.tajweedPage(at.page)).wait;
        final word = p.level == Level.word, key = (word ? at.word : at.ayah)!;
        // (a printed mushaf's way of colouring that could not be read: the hukums alone, as with the app's colours)
        TjScheme? sc;
        var used = const <TjLegend>[];
        try {
          sc = await widget.content.tajweedScheme(widget.store.get('tjscheme', ''));
          if (sc != null) used = sc.here(await widget.content.tajweedSchemePage(at.page, sc.id), key, word: word);
        } catch (_) {
          sc = null;
        }
        return CardTajweed(
          rules.here(rows, key, word: word, chosen: rules.chosen(widget.store.get('tjrules', 'null'))),
          word: word,
          marking: widget.marks.kind == 'tj',
          scheme: sc,
          schemeLines: used,
          schemeOff: sc?.off(widget.store.get('tjsoff', '{}')) ?? const {},
        );
      } catch (_) {
        return CardWord.tajweedFailed;
      }
    }
    if (p.mut) {
      // The phrases of the ayah that recur (the web app's mutCard()): each with every ayah that holds it, in the
      // order of the mushaf, the phrase's words marked.
      try {
        final d = await widget.content.mut(), all = await widget.ayat.load(), key = at.ayah!, own = all.row(key);
        final here = d.of(key, focus: widget.mutFocus.startsWith('$key:') ? int.tryParse(widget.mutFocus.substring(key.length + 1)) ?? 0 : 0);
        if (here.isEmpty || own == null) return CardWord.mutNone;
        final gaps = await widget.content.markGaps();
        int place(String k, int part) => int.parse(k.split(':')[part]);
        return CardMut([
          for (final r in here)
            MutGroup(
              phrase: own.words.sublist(r.from - 1, r.to.clamp(r.from - 1, own.words.length)).join(' '),
              times: d.phrases[r.id]!.times,
              ayat: d.phrases[r.id]!.ayat,
              rows: [
                for (final k in d.phrases[r.id]!.where.keys.toList()..sort((a, b) => place(a, 0) != place(b, 0) ? place(a, 0) - place(b, 0) : place(a, 1) - place(b, 1)))
                  if (all.row(k) case final row?)
                    MutRow(
                      ayah: k,
                      page: row.page,
                      where: '${widget.meta.surahName(row.surah)} · الآية ${ar(row.ayah)} · الصفحة ${ar(row.page)}${k == key ? ' (هذه الآية)' : ''}',
                      words: row.words,
                      marked: {
                        for (var i = 0; i < row.words.length; i++)
                          if (d.phrases[r.id]!.where[k]!.any((w) => i + 1 >= w.$1 && i + 1 <= w.$2)) i,
                      },
                      here: k == key,
                    ),
              ],
            ),
        ], gaps: gaps);
      } catch (_) {
        return CardWord.mutFailed;
      }
    }
    if (p.file == null && p.surah == null) return CardWord.notLinked;
    if (p.level == Level.word && level == Level.ayah) {
      // A service of the words, seen from the ayah: every word of the ayah in a row with what the service says of
      // it (of the readings, only the words the readers differ on). A word is written as the page prints it when
      // the page is at hand, as commonly written otherwise.
      try {
        final data = await widget.content.entries(p, at), words = (await widget.ayat.load()).words(at.ayah!) ?? const <String>[];
        final page = widget.pageOf(at.page), ink = page == null ? null : AyahInk.of(page, at.ayah!);
        final printed = {
          for (final w in ink?.words ?? const <MNode>[])
            if (w['data-word-key'] != null && w['data-rasm-uthmani'] != null) w['data-word-key']!: w['data-rasm-uthmani']!,
        };
        return CardWords([
          for (final (i, w) in words.indexed)
            if (data['${at.ayah}:${i + 1}'] case final e when !p.qiraat || (e is Map && ContentSource.readings(e['النص']).isNotEmpty))
              WordRow('${at.ayah}:${i + 1}', printed['${at.ayah}:${i + 1}'] ?? w, e is Map && '${e['النص'] ?? ''}'.isNotEmpty ? '${e['النص']}' : null),
        ], qiraat: p.qiraat);
      } catch (_) {
        return p.surah != null ? CardWord.surahFailed : CardWord.failed;
      }
    }
    try {
      final e = (await widget.content.entries(p, at))[ContentSource.keyFor(level, at)];
      if (e == null) return CardWord.none;
      return CardEntry(e is Map<String, dynamic> ? e : {'النص': '$e'});
    } catch (_) {
      return p.surah != null ? CardWord.surahFailed : CardWord.failed;
    }
  }

  /// On a phone the row of tabs scrolls: the open one is brought into view.
  void _showTab() => WidgetsBinding.instance.addPostFrameCallback((_) {
    final tab = _onKey.currentContext?.findRenderObject(), view = _tabsKey.currentContext?.findRenderObject();
    if (tab is! RenderBox || view is! RenderBox || !_tabs.hasClients) return;
    final left = tab.localToGlobal(Offset.zero, ancestor: view).dx, right = left + tab.size.width;
    final shift = left < 0 ? left : (right > view.size.width ? right - view.size.width : 0.0);
    final p = _tabs.position;
    // (a browser moves the row by whole points)
    if (shift != 0) _tabs.jumpTo((p.pixels - shift).roundToDouble().clamp(p.minScrollExtent, p.maxScrollExtent));
  });

  void _nothing() => widget.onToast('لا يوجد محتوى متعلق بهذه ${levelNames[widget.level]}.');

  void chooseTab(ProjectGroup g) {
    widget.memory.tab[widget.level] = g.id;
    _paint();
  }

  void chooseSub(Project p) {
    final g = _group;
    if (g == null) return;
    if (g.items.every((x) => x.lang != null)) {
      widget.store.set('lang', p.lang!);
    } else {
      widget.memory.sub[g.id] = p.id;
      widget.store.set('sub-${g.id}', p.id);
    }
    _paint();
  }

  /// The content the window shows now, to be shared (the web app's docShown): its title, the service, the text as the
  /// card reads, and the service's source as the foot.
  ShareDoc? docShown() {
    final s = _shown, p = s?.project;
    if (s == null || p == null) return null;
    final meta = widget.meta, level = s.level, at = s.place, key = ContentSource.keyFor(level, at);
    if (p.notes) {
      final id = NoteCard.idOf(level, at);
      return widget.mine.note(id) == null ? null : docOf(id, widget.mine, meta, where: (k, v) => noteWhere(meta, k, v));
    }
    final b = s.body;
    if (b == null) return null;
    final parts = <String>[], rabt = widget.store.get('rabt', '1') == '1', books = s.books.length > 1 ? s.books : const <(Project, CardBody)>[];
    if (_namesBooks(s)) parts.add(p.bookName);
    switch (b) {
      case CardWord(:final words):
        parts.add(words);
      case CardMut(:final groups):
        for (final g in groups) {
          parts.add('﴿${g.phrase}﴾\nوردت هذه العبارة أو ما يشبهها ${ar(g.times)} مرة في ${ar(g.ayat)} آية.');
          for (final r in g.rows) {
            parts.add('${r.where}\n${r.words.join(' ')}');
          }
        }
      case CardTopics(:final rows):
        for (final r in rows) {
          parts.add('${r.title}\n${r.where}');
        }
      case CardWords(:final rows, :final qiraat):
        if (rows.isEmpty) {
          parts.add(qiraat ? 'لا خلاف بين القراء في كلمات هذه الآية.' : 'لا يوجد محتوى لهذه الآية.');
        } else {
          if (qiraat) parts.add('تُعرض الكلمات التي فيها خلاف فقط؛ وبقية كلمات الآية لا خلاف فيها.');
          parts.add([for (final r in rows) '${r.word}: ${(r.text ?? '').replaceAll(RegExp(r'\s*\n\s*'), ' ')}'].join('\n'));
        }
      case CardEntry(:final entry):
        final e = plainEntry(entry, rabt: rabt), fields = <String>[];
        // (every book of the ghareeb shown, each under its name)
        if (e.body.isNotEmpty) parts.add(e.body);
        if (e.rabt.isNotEmpty) parts.add(e.rabt);
        for (final MapEntry(:key, :value) in entry.entries) {
          if (key == 'النص' || key == 'الهامش' || key == 'الربط' || (p.marksWords && key == 'الكلمات')) continue;
          fields.add('$key\n${value is num || RegExp(r'^[\d:\s–-]+$').hasMatch('$value') ? ar(value ?? '') : '$value'}');
        }
        if (fields.isNotEmpty) parts.add(fields.join('\n'));
      case CardTajweed() || CardNote():
        return null;
    }
    for (final (q, b) in books.skip(1)) {
      final text = switch (b) {
        CardEntry(:final entry) => plainEntry(entry, rabt: rabt).body,
        CardWord(:final words) => words,
        _ => '',
      };
      if (text.isNotEmpty) parts.addAll([q.bookName, text]);
    }
    final title = switch (level) {
      Level.page => 'الصفحة ${ar(at.page)}',
      Level.surah => meta.surahName(at.surah),
      _ => '${meta.surahName(at.surah)} · الآية ${ar(at.ayah!.split(':')[1])}${level == Level.word ? ' · «${at.text ?? ''}»' : ''}',
    };
    return ShareDoc(
      name: '$filePre${p.id}-${key.replaceAll(':', '-')}',
      title: title,
      source: books.isEmpty ? p.name : _allBooks,
      body: parts.join('\n'),
      foot: _credit(p, books),
      page: at.page,
      ayah: level == Level.ayah || level == Level.word ? at.ayah ?? '' : '',
      mark: level == Level.word ? 'sel' : (level == Level.ayah && p.mut ? 'mt' : ''),
      word: level == Level.word ? at.word ?? '' : '',
    );
  }

  /// The books of the ghareeb go under their names in the window when the app has more than one.
  bool _namesBooks(_Shown s) => s.books.isNotEmpty && widget.projects.gharibBooks.length > 1;
  static const _allBooks = 'غريب القرآن';

  /// The line of the source at the foot of what is shared: several books shared together name each of theirs.
  static String _credit(Project p, List<(Project, CardBody)> books) =>
      books.isEmpty ? p.sourceLine ?? '' : [for (final (q, _) in books) ?q.sourceLine].reduce((a, b) => '$a؛ و${b.replaceFirst(RegExp(r'^المصدر:\s*'), '')}');

  /// Several ayat from the one open, each with the service's text for it (the web app's docMulti).
  Future<ShareDoc> _docMulti(Project p, Place at, int n) async {
    final meta = widget.meta, all = await widget.ayat.load(), a = at.ayah!.split(':'), su = int.parse(a[0]), first = int.parse(a[1]);
    final shown = _shown?.books ?? const <(Project, CardBody)>[], books = p.marksWords && shown.length > 1 ? shown : const <(Project, CardBody)>[];
    final last = math.min(first + n - 1, meta.surahs[su]!.ayahs), rabt = widget.store.get('rabt', '1') == '1', sections = <ShareSection>[];
    for (var i = first; i <= last; i++) {
      final key = '$su:$i', page = all.row(key)?.page;
      if (page == null) break;
      Object? e;
      final here = Place(page: page, surah: su, ayah: key);
      if (books.isEmpty) {
        try {
          e = (await widget.content.entries(p, here))[key];
        } catch (_) {}
      } else {
        // every book of the ghareeb, as the window shows them
        final got = <String>[];
        for (final (q, _) in books) {
          try {
            final x = (await widget.content.entries(q, here))[key];
            if (x is Map<String, dynamic> && '${x['النص'] ?? ''}'.trim().isNotEmpty) got.add('${q.bookName}\n${plainEntry(x).body}');
          } catch (_) {}
        }
        if (got.isNotEmpty) e = {'النص': got.join('\n')};
      }
      final pe = e == null ? null : plainEntry(e is Map<String, dynamic> ? e : {'النص': '$e'}, rabt: rabt);
      sections.add(ShareSection(key: key, page: page, body: pe?.body ?? 'لا يوجد محتوى لهذه الآية.', rabt: pe?.rabt ?? ''));
    }
    final to = sections.isEmpty ? first : int.parse(sections.last.key.split(':')[1]);
    return ShareDoc(
      name: '$filePre${p.id}-$su-$first-$to',
      title: '${meta.surahName(su)} · ${to > first ? 'الآيات ${ar(first)}–${ar(to)}' : 'الآية ${ar(first)}'}',
      source: books.isEmpty ? p.name : _allBooks,
      sections: sections,
      foot: _credit(p, books),
    );
  }

  /// Ayat of a surah alone, as printed (the web app's docRange): the lines of the mushaf they take, and where they are.
  Future<ShareDoc> _docRange(int su, int from, int to) async {
    final meta = widget.meta, all = await widget.ayat.load(), pages = <int>[], lines = <String>{};
    for (var i = from; i <= to; i++) {
      final key = '$su:$i', page = all.row(key)?.page;
      if (page == null) continue;
      if (pages.isEmpty || pages.last != page) pages.add(page);
      try {
        final mp = widget.pageOf(page) ?? await widget.pageLoad?.call(page);
        for (final st in (mp == null ? null : AyahInk.of(mp, key))?.strips ?? const <AyahStrip>[]) {
          lines.add('$page:${(st.view.center.dy / 4).round()}');
        }
      } catch (_) {}
    }
    final span = to > from ? 'الآيات ${ar(from)}–${ar(to)}' : 'الآية ${ar(from)}';
    final pg = pages.length > 1 ? 'الصفحات ${ar(pages.first)}–${ar(pages.last)}' : 'الصفحة ${ar(pages.isEmpty ? 0 : pages.first)}';
    return ShareDoc(
      name: '${filePre}ayat-$su-$from-$to',
      title: '${meta.surahName(su)} · $span',
      bare: true,
      range: ShareRange(surah: su, from: from, to: to, lines: lines.length, caption: '$span · $pg'),
    );
  }

  /// «مشاركة» at the window's foot (the web app's #sh-share): what is shown, or the ayat alone when the service is the
  /// player or the colours of tajweed; and with it, several ayat of a service by pages, or the ayat alone.
  void openShare() {
    final go = widget.onShare;
    if (go == null) return;
    final s = _shown, p = s?.project, at = widget.place, level = widget.level;
    final doc = p != null && (p.player || p.tj) ? null : docShown();
    final bareOk = (at.ayah != null && (level == Level.ayah || level == Level.word)) || level == Level.surah;
    if (doc == null && !bareOk) return widget.onToast('لا يوجد محتوى للمشاركة هنا.');
    final multiOk = doc != null && p != null && level == Level.ayah && s!.level == Level.ayah && (p.file ?? '').contains('{page}') && !p.notes;
    final n = widget.meta.surahs[at.surah]!.ayahs, a = at.ayah != null && level != Level.surah ? int.parse(at.ayah!.split(':')[1]) : 0;
    go(
      doc,
      ShareChoices(
        multi: multiOk ? (k) => _docMulti(p, s.place, k) : null,
        range: bareOk ? (f, t) => _docRange(at.surah, f, t) : null,
        rangeOf: bareOk ? (count: n, from: a == 0 ? 1 : a, to: a == 0 ? n : a) : null,
      ),
    );
  }

  /// «إبلاغ عن خطأ» (openReport): the service, the place in words and as Fanar's context, which depends on the asset
  /// (by ayah {surah, ayah}; a text by word may add {word}; a mushaf by page {page}), and the words to choose from.
  void _report() {
    final p = _shown?.project, asset = p?.asset;
    if (p == null || asset == null) return;
    final at = widget.place, s = at.surah, name = widget.meta.surahName(s), ayah = at.ayah == null ? 0 : int.parse(at.ayah!.split(':')[1]);
    late String where;
    late Map<String, int> context;
    if (widget.level == Level.page) {
      final w = widget.pageOf(at.page)?.root.byClass('word').where((w) => w['data-word-key'] != null).firstOrNull;
      final k = w == null ? [s, 1] : w['data-word-key']!.split(':').map(int.parse).toList();
      context = {'surah': k[0], 'ayah': k[1]};
      where = 'الصفحة ${at.page} (تبدأ بـ ${widget.meta.surahName(k[0])} ${k[0]}:${k[1]})';
    } else if (ayah == 0) {
      context = {'surah': s, 'ayah': 1};
      where = '$name ($s) كاملة';
    } else {
      context = {'surah': s, 'ayah': ayah};
      where = '$name $s:$ayah · الصفحة ${at.page}';
    }
    if (p.level == Level.page) context = {'page': at.page}; // a mushaf by page is placed by its page
    final words = <(String, String)>[];
    if (p.level == Level.word && ayah > 0) {
      final seen = <String>{};
      for (final n in [at.page, at.page + 1]) {
        for (final w in widget.pageOf(n)?.root.byClass('word') ?? const <MNode>[]) {
          final k = w['data-word-key'];
          if (k != null && k.startsWith('$s:$ayah:') && seen.add(k)) words.add((k, '${k.split(':')[2]} · ${w['data-rasm-uthmani'] ?? ''}'));
        }
      }
    }
    widget.onReport!(
      ReportPlace(
        asset: asset,
        title: p.name,
        // (several books stand in the window: the report names the one it is about)
        books: [
          if (_shown!.books.length > 1)
            for (final (q, _) in _shown!.books)
              if (q.asset case final n?) (n, q.name),
        ],
        where: where,
        level: levelNames[p.level]!,
        context: context,
        byWord: p.level == Level.word,
        words: words,
        word: widget.level == Level.word ? at.word ?? '' : '',
      ),
    );
  }

  /// «؟»: what the service shown is for, then the window's parts; with a note shown, the note's own round.
  void _help() {
    final p = _shown?.project;
    final service = p == null ? null : (tabHelp[p.id] ?? tabHelp[p.group] ?? '«${p.name}»${(p.credit ?? '').isNotEmpty ? '. المصدر: ${p.credit}' : ''}.');
    widget.onHelp!(sheetSteps(service: service, note: p != null && p.notes));
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.colors, ui = TextStyle(fontFamily: 'IBM Plex Sans Arabic', color: c.ink, fontWeight: FontWeight.w400);
    final place = widget.place, level = widget.level, meta = widget.meta;
    final an = place.ayah == null ? '' : ar(place.ayah!.split(':')[1]);
    final (String big, String sub) = switch (level) {
      Level.word => (place.text ?? '', '${meta.surahName(place.surah)} · الآية $an · الكلمة ${ar(place.word!.split(':')[2])}'),
      Level.ayah => (
        '${meta.surahName(place.surah)} · الآية $an',
        'الصفحة ${ar(place.page)}${switch (_topic) {
          final t? when _topicOf == place.ayah => ' · ${t.title.isEmpty ? TopicsCard.untitled : 'الموضوع: ${t.title}'} (${t.range})',
          _ => '',
        }}',
      ),
      Level.surah => (meta.surahName(place.surah), '${ar(meta.surahs[place.surah]!.ayahs)} آية'),
      Level.page => ('الصفحة ${ar(place.page)}', divisionName(meta, meta.page(place.page))),
    };
    void later() => widget.onToast(PlaceSheet.later);
    // A phone held sideways (short and wide, as the web app's landscape and max-height 520): the upright window's own
    // rows, each made lower, in a window narrower than the screen (Ahmad, 26 Dec 2026: «المفروض تكون النافذة أقل عرضا
    // ومتوسطة الصفحتين ويكون نص الآية يختفي مع الاسكرول علشان يوسع للتابات», and, pinned on the proposal, «اجعل تابات
    // الآية والسورة والصفحة وزر الاستماع في سطر مستقل كما هو الحال في الوضع الرأسي»). Until then it took the whole
    // screen, with everything in one row and the ayah standing beside its content.
    final screen = MediaQuery.sizeOf(context), short = screen.width > screen.height && screen.height <= 520;
    Widget square(String sign, String label, VoidCallback? onTap, {required double size, Color? color, FontWeight weight = FontWeight.w400, Key? key, double side = 34}) => Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        key: key,
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: side,
          height: side,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border.all(color: c.line),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            sign,
            style: ui.copyWith(fontSize: size, height: 1, color: color ?? c.ink, fontWeight: weight),
          ),
        ),
      ),
    );
    // a round choice: a level, or a service under its tab
    Widget chip(String name, bool on, VoidCallback onTap, {required double height, bool dim = false, Key? key, double side = 14, double size = 13}) => Semantics(
      button: true,
      selected: on,
      enabled: !dim,
      label: name,
      hint: dim ? 'لا يوجد محتوى هنا' : null,
      excludeSemantics: true,
      child: GestureDetector(
        key: key,
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Opacity(
          opacity: dim ? .45 : 1,
          child: Container(
            height: height,
            padding: EdgeInsets.symmetric(horizontal: side),
            decoration: BoxDecoration(
              color: on ? c.accent : c.paper,
              border: Border.all(color: on ? c.accent : c.line),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Center(
              widthFactor: 1,
              child: Text(
                name,
                style: ui.copyWith(
                  fontSize: size,
                  height: 19 / size,
                  color: on ? c.panel : c.ink,
                  fontWeight: on ? FontWeight.w500 : FontWeight.w400,
                  decoration: dim ? TextDecoration.lineThrough : null,
                  decorationStyle: TextDecorationStyle.dotted,
                  decorationThickness: 1,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    Widget tab(ProjectGroup g) {
      final on = identical(g, _group), dim = !on && !g.items.any((p) => !_empty.contains(p));
      // (the notes' tab wears a dot while this place has a note)
      final noted = !dim && g.items.first.notes && widget.mine.note(NoteCard.idOf(level, place)) != null, colour = on ? c.accent : c.muted;
      final name = g.name + (noted ? '، فيها تعليق لك' : '');
      return Semantics(
        key: on ? _onKey : null,
        button: true,
        selected: on,
        enabled: !dim,
        label: name,
        hint: dim ? 'لا يوجد محتوى هنا' : null,
        excludeSemantics: true,
        child: GestureDetector(
          key: ValueKey('tab-${g.id}'),
          behavior: HitTestBehavior.opaque,
          onTap: dim ? _nothing : () => chooseTab(g),
          child: Opacity(
            opacity: dim ? .45 : 1,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: short ? 5 : 8),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: on ? c.accent : const Color(0x00000000), width: 2)),
              ),
              child: Text.rich(
                TextSpan(
                  text: g.name,
                  children: [
                    if (noted) ...[const TextSpan(text: ' '), dot(13.5, colour)],
                  ],
                ),
                style: ui.copyWith(
                  fontSize: 13.5,
                  height: 21 / 13.5,
                  color: colour,
                  fontWeight: on ? FontWeight.w600 : FontWeight.w400,
                  decoration: dim ? TextDecoration.lineThrough : null,
                  decorationStyle: TextDecorationStyle.dotted,
                  decorationThickness: 1,
                ),
              ),
            ),
          ),
        ),
      );
    }

    // a button of the foot; one whose part is not built yet is dimmed and says so
    Widget nav(String name, String label, VoidCallback onTap, {bool dim = false, Key? key}) => Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        key: key,
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Opacity(
          opacity: dim ? .45 : 1,
          child: Container(
            height: short ? 27 : 33,
            padding: EdgeInsets.symmetric(horizontal: short ? 12 : 14),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: c.paper,
              border: Border.all(color: c.line),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(name, style: ui.copyWith(fontSize: 13, height: 19 / 13)),
          ),
        ),
      ),
    );

    final levels = place.levels, group = _group, active = _active;
    final tight = MediaQuery.sizeOf(context).width <= 480; // four buttons share the row on a phone
    final listen = widget.projects.player(level, _hidden) != null;
    final shown = _shown, on = shown?.project;
    // (as the web app: a service fed by Fanar can be reported; all but the colours of tajweed can be shared, and an
    // ayah or a surah can always be shared as printed)
    final report = on != null && on.asset != null;
    final share = on == null
        ? level != Level.page
        : on.notes
        ? widget.mine.note(NoteCard.idOf(shown!.level, shown.place)) != null
        : !on.tj || level != Level.page;

    // «استماع», and its settings beside it while «تذكّر إعداداتي» is on (the button then plays at once)
    final listenButton = Semantics(
      button: true,
      label: 'استماع',
      hint: 'استمع بصوت القارئ: الآية أو السورة أو الصفحة',
      excludeSemantics: true,
      child: GestureDetector(
        key: const ValueKey('sheet-listen'),
        behavior: HitTestBehavior.opaque,
        onTap: widget.onListen,
        child: Container(
          height: short ? 30 : 32,
          padding: EdgeInsets.symmetric(horizontal: short ? 10 : 12),
          decoration: BoxDecoration(
            border: Border.all(color: c.accent), // (the web app asks for 1.5, which a browser draws as 1)
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              MobinIcon.listen.draw(18, c.accent, stroke: 1.5),
              const SizedBox(width: 6),
              Text(
                'استماع',
                style: ui.copyWith(fontSize: short ? 13 : 14, height: short ? 19 / 13 : 21 / 14, color: c.accent, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
    final listenSet = widget.store.get('lmem', '0') != '1'
        ? null
        : Semantics(
            button: true,
            label: 'إعدادات الاستماع',
            excludeSemantics: true,
            child: GestureDetector(
              key: const ValueKey('sheet-listen-set'),
              behavior: HitTestBehavior.opaque,
              onTap: widget.onListenSet,
              child: Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  border: Border.all(color: c.accent),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: MobinIcon.listenSet.draw(18, c.accent, stroke: 1.5),
              ),
            ),
          );

    // the body: the ayah as printed (with the reader's marks under it), then the service's entry
    final rows = <Widget>[];
    if (shown != null) {
      final at = shown.place, page = at.ayah == null ? null : widget.pageOf(at.page);
      final ink = page == null || (shown.level != Level.ayah && shown.level != Level.word) ? null : AyahInk.of(page, at.ayah!);
      final block = ink == null
          ? null
          : AyahBlock(
              ink: ink,
              colors: c,
              word: shown.level == Level.word ? at.word : _picked,
              marks: widget.marks,
              maxHeight: screen.height * .46,
              maxWidth: 500,
              onWord: shown.level == Level.word
                  ? (w) {
                      final k = w['data-word-key'];
                      if (k != null && k != widget.place.word) widget.onWord(k, w['data-rasm-uthmani'] ?? '');
                    }
                  : shown.body is CardWords
                  ? (w) {
                      // (a word touched on the printed copy: its row is marked and brought to the middle)
                      final k = w['data-word-key'];
                      if (k != null) {
                        setState(() {
                          _picked = k;
                          _reveal++;
                        });
                      }
                    }
                  : null,
            );
      if (shown.level == Level.ayah) {
        rows.add(
          Column(
            children: [
              ?block,
              if (block != null) const SizedBox(height: 8),
              _MarksRow(
                colors: c,
                mine: widget.mine,
                ayah: shown.place.ayah ?? '',
                onSet: (kind, name) {
                  final m = widget.mine.marks[kind], here = shown.place.ayah, on = m != null && m['key'] == here;
                  setState(() => widget.mine.setMark(kind, key: on ? null : here, page: shown.place.page));
                  widget.onNoted(); // (the page shows its flags anew)
                  widget.onToast(
                    on
                        ? 'أُزيلت علامة $name.'
                        : m != null
                        ? 'نُقلت علامة $name إلى هذه الآية.'
                        : 'وُضعت علامة $name على هذه الآية.',
                  );
                },
              ),
            ],
          ),
        );
      } else if (block != null) {
        rows.add(Center(child: block));
      }
      if (shown.project == null) {
        rows.add(ExactText('لا توجد مشروعات معروضة لهذا المستوى. يمكنك إظهارها من الإعدادات.', style: ui.copyWith(fontSize: 15), lineHeight: 22));
      } else if (shown.body is CardNote) {
        rows.add(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: NoteCard(
              key: ValueKey('note-${NoteCard.idOf(shown.level, at)}'),
              level: shown.level,
              place: at,
              mine: widget.mine,
              colors: c,
              onChanged: () {
                setState(() {}); // (the tab's dot and the foot's «مشاركة» follow the note)
                widget.onNoted();
              },
              onToast: widget.onToast,
              ayahText: widget.content.ayahPlain,
              surahName: meta.surahName,
              onName: widget.onName,
              sounds: widget.sounds,
              soundFiles: widget.soundFiles,
              reciting: widget.reciting,
              onShare: widget.onShare == null
                  ? null
                  : () {
                      // (the note alone, as the web's card: neither more ayat nor the ayah alone)
                      if (docShown() case final d?) widget.onShare!(d, const ShareChoices());
                    },
            ),
          ),
        );
      } else {
        Widget card(Project p, CardBody body, {bool flush = false}) => ContentCard(
          key: ValueKey('card-${p.id}-${shown.level.name}-${ContentSource.keyFor(shown.level, at)}'),
          project: p,
          body: body,
          colors: c,
          ayat: widget.store.get('ayat', '1') == '1',
          rabt: widget.store.get('rabt', '1') == '1',
          picked: _picked,
          reveal: _reveal,
          onPick: (k) => setState(() => _picked = k),
          onJump: widget.onJump,
          onRules: widget.onRules,
          onShow: widget.onShow,
          flush: flush,
        );
        // (each book of the ghareeb under its name, a line between one and the next)
        Widget bookName(Project p) => Semantics(
          header: true,
          child: ExactText(
            p.bookName,
            key: ValueKey('book-${p.id}'),
            style: ui.copyWith(fontSize: 14.5, fontWeight: FontWeight.w600),
            lineHeight: 22,
            onPoint: true,
          ),
        );
        rows.add(
          KeyedSubtree(
            key: const ValueKey('sh-proj'),
            child: !_namesBooks(shown)
                ? card(shown.project!, shown.body!)
                : Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final (i, (p, body)) in shown.books.indexed) ...[
                          if (i > 0) ...[const SizedBox(height: 16), Container(height: 1, color: c.line), const SizedBox(height: 14)],
                          bookName(p),
                          const SizedBox(height: 2),
                          card(p, body, flush: true),
                        ],
                      ],
                    ),
                  ),
          ),
        );
      }
    }

    final navRow = Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        nav(tight ? 'السابقة' : '${levelNames[level]} السابقة', '${levelNames[level]} السابقة', () => widget.onStep(-1), key: const ValueKey('nav-prev')),
        if (report) nav('إبلاغ عن خطأ', 'إبلاغ عن خطأ', widget.onReport == null ? later : _report, dim: widget.onReport == null, key: const ValueKey('sheet-report')),
        if (share) nav('مشاركة', 'مشاركة', widget.onShare == null ? later : openShare, dim: widget.onShare == null, key: const ValueKey('sheet-share')),
        nav(tight ? 'التالية' : '${levelNames[level]} التالية', '${levelNames[level]} التالية', () => widget.onStep(1), key: const ValueKey('nav-next')),
      ],
    );
    Widget? shortLayout;
    if (short) {
      shortLayout = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // the title with the two squares: 30 high under 5
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 5, 14, 0),
            child: SizedBox(
              height: 30,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      big,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: level == Level.word ? TextStyle(fontFamily: 'Amiri Quran', fontSize: 20, height: 1.5, color: c.ink) : ui.copyWith(fontSize: 14, height: 1.5, fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(width: 10),
                  square('؟', 'تلميحات هذا القسم', widget.onHelp == null ? later : _help, size: 17, color: c.accent, weight: FontWeight.w700, key: const ValueKey('sheet-help'), side: 30),
                  const SizedBox(width: 10),
                  square('×', 'إغلاق', widget.onClose, size: 18, key: const ValueKey('sheet-close'), side: 30),
                ],
              ),
            ),
          ),
          // the levels and «استماع», in a row of their own
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
            child: levels.length > 1 || listen
                ? SizedBox(
                    height: 30,
                    child: Row(
                      children: [
                        Expanded(
                          child: levels.length > 1
                              ? Align(
                                  alignment: AlignmentDirectional.centerStart,
                                  child: Row(
                                    key: const ValueKey('sheet-levels'),
                                    mainAxisSize: MainAxisSize.min,
                                    spacing: 6,
                                    children: [for (final l in levels) chip(levelNames[l]!, l == level, () => widget.onLevel(l), height: 25, side: 10, size: 12.5)],
                                  ),
                                )
                              : const SizedBox(),
                        ),
                        if (listen) ...[
                          const SizedBox(width: 8),
                          listenButton,
                          if (listenSet != null) ...[const SizedBox(width: 4), listenSet],
                        ],
                      ],
                    ),
                  )
                : const SizedBox(),
          ),
          // the content's tabs
          if (_groups.isNotEmpty)
            Container(
              key: _tabsKey,
              height: 34,
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: c.line)),
              ),
              child: SingleChildScrollView(
                key: const ValueKey('sheet-tabs'),
                controller: _tabs,
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(
                  children: [
                    for (final (i, g) in _groups.indexed) ...[if (i > 0) const SizedBox(width: 2), tab(g)],
                  ],
                ),
              ),
            )
          else
            Container(height: 1, color: c.line),
          // the tab's sources: one line, which scrolls sideways
          if (group != null && group.items.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    key: const ValueKey('sheet-subs'),
                    spacing: 6,
                    children: [
                      for (final p in group.items)
                        () {
                          final name = Projects.subName(p, _list), dim = !identical(p, active) && _empty.contains(p);
                          return chip(name, identical(p, active), dim ? _nothing : () => chooseSub(p), height: 25, side: 10, dim: dim, key: ValueKey('sub-${p.id}'));
                        }(),
                    ],
                  ),
                ),
              ),
            ),
          // the body: one column that scrolls, the ayah first, so it goes up out of the way of what is read
          Expanded(
            child: LayoutBuilder(
              builder: (context, room) => SingleChildScrollView(
                key: const ValueKey('sheet-body'),
                controller: _body,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: PointOrigin(
                  pixelRatio: MediaQuery.devicePixelRatioOf(context),
                  viewport: room.maxHeight - 16,
                  child: RepaintBoundary(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final (i, w) in rows.indexed) ...[if (i > 0) const SizedBox(height: 10), w],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          Container(height: 1, color: c.line),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4), child: navRow),
        ],
      );
    }

    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      label: big,
      explicitChildNodes: true,
      child: Container(
        decoration: BoxDecoration(
          color: c.panel,
          border: Border.all(color: c.line),
          borderRadius: BorderRadius.circular(14),
          boxShadow: const [BoxShadow(color: Color.fromRGBO(0, 0, 0, .28), offset: Offset(0, 12), blurRadius: 33.77)],
        ),
        clipBehavior: Clip.antiAlias,
        child:
            shortLayout ??
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // a word is shown as the mushaf writes it; the other titles are plain
                            level == Level.word
                                ? ExactText(
                                    big,
                                    style: TextStyle(fontFamily: 'Amiri Quran', fontSize: 30, color: c.ink),
                                    lineHeight: 57,
                                  )
                                : ExactText(big, style: ui.copyWith(fontSize: 18, fontWeight: FontWeight.w600), lineHeight: 27),
                            ExactText(sub, style: ui.copyWith(fontSize: 13, color: c.muted), lineHeight: 19),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      square('؟', 'تلميحات هذا القسم', widget.onHelp == null ? later : _help, size: 17, color: c.accent, weight: FontWeight.w700, key: const ValueKey('sheet-help')),
                      const SizedBox(width: 10),
                      square('×', 'إغلاق', widget.onClose, size: 18, key: const ValueKey('sheet-close')),
                    ],
                  ),
                ),
                if (levels.length > 1 || listen)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: levels.length > 1
                              ? Padding(
                                  key: const ValueKey('sheet-levels'),
                                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                                  child: Wrap(spacing: 6, runSpacing: 6, children: [for (final l in levels) chip(levelNames[l]!, l == level, () => widget.onLevel(l), height: 29)]),
                                )
                              : const SizedBox(),
                        ),
                        if (listen) ...[
                          if (levels.length > 1) const SizedBox(width: 8),
                          // «استماع»: the reciter's voice for this place
                          Padding(padding: const EdgeInsets.only(bottom: 10), child: listenButton),
                          if (listenSet != null) ...[const SizedBox(width: 4), Padding(padding: const EdgeInsets.only(top: 1), child: listenSet)],
                        ],
                      ],
                    ),
                  ),
                if (_groups.isNotEmpty)
                  Container(
                    key: _tabsKey,
                    height: 40,
                    decoration: BoxDecoration(
                      border: Border(bottom: BorderSide(color: c.line)),
                    ),
                    child: SingleChildScrollView(
                      key: const ValueKey('sheet-tabs'),
                      controller: _tabs,
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Row(
                        children: [
                          for (final (i, g) in _groups.indexed) ...[if (i > 0) const SizedBox(width: 2), tab(g)],
                        ],
                      ),
                    ),
                  )
                else
                  Container(height: 1, color: c.line),
                if (group != null && group.items.length > 1)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: Align(
                      alignment: AlignmentDirectional.topStart,
                      child: Wrap(
                        key: const ValueKey('sheet-subs'),
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final p in group.items)
                            () {
                              final name = Projects.subName(p, _list), dim = !identical(p, active) && _empty.contains(p);
                              return chip(name, identical(p, active), dim ? _nothing : () => chooseSub(p), height: 27, dim: dim, key: ValueKey('sub-${p.id}'));
                            }(),
                        ],
                      ),
                    ),
                  ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, room) => SingleChildScrollView(
                      key: const ValueKey('sheet-body'),
                      controller: _body,
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
                      // (the lines of writing are drawn from whole points of this content, as a browser draws them)
                      child: PointOrigin(
                        pixelRatio: MediaQuery.devicePixelRatioOf(context),
                        viewport: room.maxHeight - 28,
                        // (drawn once and moved as one picture while the reader scrolls: a long tafsir is hundreds of lines)
                        child: RepaintBoundary(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final (i, w) in rows.indexed) ...[if (i > 0) const SizedBox(height: 10), w],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Container(height: 1, color: c.line),
                Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8), child: navRow),
              ],
            ),
      ),
    );
  }
}

/// «علامتي هنا»: the reader's three marks (memorising, reading, revising), one place each: a press puts the mark on this
/// ayah (moving it from where it was), a second takes it away (the web app's marksRow). A mark on this ayah is shown
/// pressed: the accent's line, the strong tint and a bolder word, not the colour alone.
class _MarksRow extends StatelessWidget {
  const _MarksRow({required this.colors, required this.mine, required this.ayah, required this.onSet});
  final MobinColors colors;
  final Mine mine;
  final String ayah;
  final void Function(String kind, String name) onSet;

  @override
  Widget build(BuildContext context) {
    final c = colors, ui = TextStyle(fontFamily: 'IBM Plex Sans Arabic', fontSize: 12.5, height: 19 / 12.5, color: c.muted, fontWeight: FontWeight.w400);
    final marks = mine.marks;
    Widget mark(String kind, String letter, String name) {
      final on = marks[kind]?['key'] == ayah;
      return Semantics(
        button: true,
        toggled: on,
        label: 'علامة $name',
        excludeSemantics: true,
        child: GestureDetector(
          key: ValueKey('bmk-$kind'),
          behavior: HitTestBehavior.opaque,
          onTap: () => onSet(kind, name),
          child: Container(
            height: 27,
            padding: const EdgeInsets.fromLTRB(4, 0, 10, 0),
            decoration: BoxDecoration(
              color: on ? c.tintStrong : c.paper,
              border: Border.all(color: on ? c.accent : c.line),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  constraints: const BoxConstraints(minWidth: 17),
                  height: 17,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: PagePainter.markColours[kind],
                    borderRadius: const BorderRadius.only(topLeft: Radius.circular(9), topRight: Radius.circular(9), bottomRight: Radius.circular(9)),
                  ),
                  child: Text(
                    letter,
                    style: ui.copyWith(fontSize: 11, height: 17 / 11, color: const Color(0xFFFFFFFF), fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  name,
                  style: ui.copyWith(color: c.ink, fontWeight: on ? FontWeight.w600 : FontWeight.w400),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Wrap(
      key: const ValueKey('sheet-marks'),
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 6,
      runSpacing: 6,
      children: [
        Text('علامتي هنا:', style: ui),
        for (final (kind, letter, name) in Mine.markKinds) mark(kind, letter, name),
      ],
    );
  }
}

/// «ربع الحزب ١ · الجزء ١»: where a page lies; a page on which a quarter begins says which quarter.
String divisionName(Meta meta, PageMeta p) {
  const quarters = ['', 'الحزب ', 'ربع الحزب ', 'نصف الحزب ', 'ثلاثة أرباع الحزب '];
  final begins = meta.rub.any((r) => r.page == p.page);
  return '${begins && p.rub >= 1 && p.rub <= 4 ? quarters[p.rub] : 'الحزب '}${ar(p.hizb)} · الجزء ${ar(p.juz)}';
}
