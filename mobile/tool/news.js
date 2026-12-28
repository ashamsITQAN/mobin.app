// Writes lib/data/news.dart from the web app's NEWS (node tool/news.js <path to public/index.html>): what is new in
// «مبين», copied word for word, so the native app's «جديد التطبيق» says what the site says.
const fs = require('fs');
const src = fs.readFileSync(process.argv[2] || '../public/index.html', 'utf8');
const at = src.indexOf('const NEWS = ['), end = src.indexOf('\n];', at);
// what is new on the site alone (58: the mushaf kept in the browser; this app carries it in itself; 65: the way from the site to the store)
const siteOnly = new Set([58, 65]);
const NEWS = Function('return ' + src.slice(at + 'const NEWS = '.length, end + 3))().filter((x) => !siteOnly.has(x.n));
const q = (s) => "'" + s.replace(/\\/g, '\\\\').replace(/'/g, "\\'").replace(/\$/g, '\\$') + "'";
let out = '// Made by tool/news.js from the web app\'s NEWS: do not edit by hand.\n// ignore_for_file: lines_longer_than_80_chars\n\n';
out += "import 'news_entry.dart';\n\nconst news = <NewsEntry>[\n";
for (const x of NEWS) {
  out += `  NewsEntry(${x.n}, ${q(x.d)}, [\n`;
  for (const [t, d] of x.items) out += `    (${q(t)}, ${q(d)}),\n`;
  out += '  ]),\n';
}
out += '];\n';
fs.writeFileSync('lib/data/news.dart', out);
console.log(NEWS.length, 'entries,', NEWS.reduce((s, x) => s + x.items.length, 0), 'items');
