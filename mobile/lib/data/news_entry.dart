// One entry of what is new in «مبين» (the web app's NEWS): its number, never changed once given; its date as the
// reader reads it; and what it added, each a title and a few words.
class NewsEntry {
  const NewsEntry(this.n, this.date, this.items);
  final int n;
  final String date;
  final List<(String, String)> items;
}
