// One entry of what is new in «مبين» (the web app's NEWS): its number, never changed once given; its date as the
// reader reads it; and what it added, each a title and a few words.
class NewsEntry {
  const NewsEntry(this.n, this.date, this.items, [this.quiet = const {}]);
  final int n;
  final String date;
  final List<(String, String)> items;

  /// Which of [items] (from 0) are mended faults or changes of design: told in the settings' list alone, for the window at
  /// the opening is for new features only (Ahmad, 30 Dec 2026).
  final Set<int> quiet;
}
