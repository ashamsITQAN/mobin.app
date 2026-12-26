// A place in the mushaf and the four levels a reader looks at it from.
import 'package:flutter/foundation.dart';

enum Level { word, ayah, surah, page }

const levelNames = {Level.word: 'الكلمة', Level.ayah: 'الآية', Level.surah: 'السورة', Level.page: 'الصفحة'};

/// A place in the mushaf, as far down as it was pointed at: always a page and a surah; an ayah ("2:7") where there is
/// one; a word ("2:7:3", with its writing) when one word was chosen.
@immutable
class Place {
  const Place({required this.page, required this.surah, this.ayah, this.word, this.text, this.only});
  final int page, surah;
  final String? ayah, word, text;

  /// A place that is one thing only (a page with no writing of that surah read yet): no other level is offered.
  final Level? only;

  List<Level> get levels => only != null ? [only!] : [if (word != null) Level.word, if (ayah != null) Level.ayah, Level.surah, Level.page];

  @override
  bool operator ==(Object other) => other is Place && other.page == page && other.surah == surah && other.ayah == ayah && other.word == word && other.text == text && other.only == only;

  @override
  int get hashCode => Object.hash(page, surah, ayah, word, text, only);
}
