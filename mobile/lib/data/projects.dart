// The services of the place window (data/projects.json, the web app's own list): what each one is, and how the
// window sets them out for a place: which are offered at a level, under which tab, in which order (the web app's
// paintSheet()).
import 'dart:convert';

import 'place.dart';
import 'store.dart';

const _levels = {'word': Level.word, 'ayah': Level.ayah, 'surah': Level.surah, 'page': Level.page};

class Project {
  Project(Map<String, dynamic> j)
    : id = j['id'],
      level = _levels[j['level']]!,
      name = j['name'] ?? '',
      groupName = j['groupName'],
      group = j['group'],
      family = j['family'],
      short = j['short'],
      kind = j['kind'] ?? '',
      source = j['source'] ?? '',
      credit = j['credit'],
      file = j['file'],
      field = j['field'],
      surah = j['surah'],
      lang = j['lang'],
      ord = (j['ord'] ?? 0) as int,
      asset = j['asset'],
      marksWords = j['marksWords'] == true,
      book = j['book'],
      by = j['by'],
      qiraat = j['qiraat'] == true,
      tj = j['tj'] == true,
      mut = j['mut'] == true,
      player = j['player'] == true,
      topics = j['topics'] == true,
      notes = j['notes'] == true,
      act = j['act'] == true;

  final String id, name, kind, source;

  /// Where the service's content comes from, in one line over it: its credit, and after it «عبر نظام فنار» when
  /// Fanar feeds it (the web app's sourceLine(); until 18 Dec 2026 two small tags stood there, [kind] and [source],
  /// and Ahmad had them removed). A feeder other than Fanar is named only when the credit does not name it already;
  /// the app's own services and the reader's own notes have no such line.
  String? get sourceLine {
    final own = source.isEmpty || source == 'اقرأ' || source == 'مبين' || source == 'خاص بك';
    final via = own ? '' : (source == 'فنار' ? 'عبر نظام فنار' : ((credit ?? '').contains(source) ? '' : 'عبر $source'));
    final parts = [if ((credit ?? '').isNotEmpty) credit!, if (via.isNotEmpty) via];
    return parts.isEmpty ? null : 'المصدر: ${parts.join('، ')}';
  }

  final Level level;
  final String? groupName, group, short, credit, lang;

  /// The services of one work shown in several windows (the Mukhtasar: its tafsir, the surahs' aims, the pages'
  /// benefits), set out together in the settings.
  final String? family;

  /// Where its entries are: a file of the site for each page ("content/al-mokhtasar/{page}.json"), or one file for
  /// the whole mushaf, of which [field] names the part that is this service's.
  final String? file, field;

  /// A service of the Surah site, by its name there.
  final String? surah;
  final int ord;
  final int? asset;

  /// A book of the ghareeb: it names the words it explains (they are coloured on the page). More than one may be
  /// listed (Ahmad, 28 Dec 2026); each has the name it goes by ([book]) and a line of whose it is ([by]).
  final bool marksWords;
  final String? book, by;
  String get bookName => book ?? name;
  final bool qiraat, tj, mut, player, topics, notes, act;

  /// Whether the app has anything to show of it yet (the settings say «(لم يُربط بعد)» of one that has not).
  bool get linked => file != null || player || topics || surah != null || notes || act || mut;

  /// The tab it sits under by itself.
  String get home => group ?? id;
}

/// One tab of the window: the services that share it, in the order of the row beneath it.
class ProjectGroup {
  ProjectGroup(this.id, this.name);
  final String id, name;
  final List<Project> items = [];
}

class Projects {
  Projects(this.all);
  final List<Project> all;

  /// As the web app reads the list when it starts: the app is in Arabic, so of the services published in several
  /// languages only the Arabic one is offered; and each level ends with the reader's own notes.
  factory Projects.parse(String text) {
    final all = [
      for (final j in jsonDecode(text) as List)
        if (j['lang'] == null || j['lang'] == 'ar') Project(j),
    ];
    for (final l in const ['word', 'ayah', 'surah', 'page']) {
      all.add(Project({'id': 'my-notes-$l', 'level': l, 'name': 'تعليقاتي وتدبراتي', 'groupName': 'تعليقاتي', 'kind': 'شخصي', 'source': 'خاص بك', 'notes': true}));
    }
    return Projects(all);
  }

  /// The books of the ghareeb, in the order of the list.
  late final gharibBooks = [
    for (final p in all)
      if (p.marksWords && p.file != null) p,
  ];

  /// The book whose words the page colours: the one chosen ([Store.gharibBook]), or the first.
  Project? gharib([String chosen = '']) => gharibBooks.where((p) => p.id == chosen).firstOrNull ?? gharibBooks.firstOrNull;

  /// The books of the ghareeb are shown or hidden together: a book the app gained since follows the first.
  void alignBooks(Store store) {
    if (gharibBooks.length < 2) return;
    final Set<String> kept;
    try {
      kept = {...(jsonDecode(store.get('hidden', '[]')) as List).cast<String>()};
    } catch (_) {
      return;
    }
    final off = kept.contains(gharibBooks.first.id), now = {...kept};
    for (final p in gharibBooks) {
      off ? now.add(p.id) : now.remove(p.id);
    }
    if (now.length != kept.length) store.set('hidden', jsonEncode([...now]));
  }

  /// The recitation offered at [level] (the «استماع» button): a page plays its surah's, a word its ayah's.
  Project? player(Level level, Set<String> hidden) {
    final at = level == Level.page ? Level.surah : (level == Level.word ? Level.ayah : level);
    for (final p in all) {
      if (p.player && p.level == at && !hidden.contains(p.id)) return p;
    }
    return null;
  }

  static bool _inTafsir(Project p) => p.group == 'mokhtasar' && p.level == Level.ayah;

  /// The services shown for [level], in the order of their tabs. Touching by ayah, the services of the word join
  /// the ayah (a row for each word); the reader's notes close the row; and of the Mukhtasar only the one in [lang] is
  /// kept beside the tafsirs.
  List<Project> listFor(Level level, {required bool byAyah, Set<String> hidden = const {}, String lang = 'ar'}) {
    var list = [
      for (final p in all)
        if (p.level == level && !hidden.contains(p.id) && !p.player) p,
    ];
    if (byAyah && level == Level.ayah) {
      list += [
        for (final p in all)
          if (p.level == Level.word && !p.notes && !p.tj && !hidden.contains(p.id)) p,
      ];
    }
    list = [...list.where((p) => !p.notes), ...list.where((p) => p.notes)];
    if (list.any((p) => p.group == 'tafsir')) {
      Project? mine;
      for (final p in list) {
        if (_inTafsir(p) && (p.lang == lang || mine == null)) mine = p.lang == lang ? p : (mine ?? p);
        if (mine != null && mine.lang == lang) break;
      }
      list = [
        for (final p in list)
          if (!_inTafsir(p) || identical(p, mine)) p,
      ];
    }
    return list;
  }

  /// The tab a service of [list] sits under: its own, but the Mukhtasar stands first among the tafsirs.
  static String groupOf(Project p, List<Project> list) => _inTafsir(p) && list.any((q) => q.group == 'tafsir') ? 'tafsir' : p.home;

  /// The name of a service in the row beneath its tab.
  static String subName(Project p, List<Project> list) => groupOf(p, list) != p.home ? 'المختصر' : (p.marksWords ? 'الغريب' : p.short ?? p.name);

  /// [list] gathered under its tabs.
  static List<ProjectGroup> groups(List<Project> list) {
    final out = <ProjectGroup>[];
    int ordOf(Project p) => groupOf(p, list) != p.home ? 0 : p.ord;
    for (final p in list) {
      final id = groupOf(p, list), host = id != p.home ? list.firstWhere((q) => q.group == id) : p;
      var g = out.cast<ProjectGroup?>().firstWhere((x) => x!.id == id, orElse: () => null);
      if (g == null) out.add(g = ProjectGroup(id, host.groupName ?? host.name));
      g.items.add(p);
    }
    for (final g in out) {
      // (a stable sort, as the web app's: services of one rank keep the order of the list)
      final at = {for (var i = 0; i < g.items.length; i++) g.items[i]: i};
      g.items.sort((a, b) {
        final d = ordOf(a) - ordOf(b);
        return d != 0 ? d : at[a]! - at[b]!;
      });
    }
    return out;
  }
}
