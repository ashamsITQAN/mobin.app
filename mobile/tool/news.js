// Writes lib/data/news.dart from the web app's NEWS (node tool/news.js <path to public/index.html>): what is new in
// «مبين», copied word for word, so the native app's «جديد التطبيق» says what the site says.
const fs = require('fs');
const src = fs.readFileSync(process.argv[2] || '../public/index.html', 'utf8');
const at = src.indexOf('const NEWS = ['), end = src.indexOf('\n];', at);
// what is new on the site alone (58: the mushaf kept in the browser; this app carries it in itself; 65, 74: the way from the site to the stores; 79: the site installed as an app)
const siteOnly = new Set([58, 65, 74, 79]);
const NEWS = Function('return ' + src.slice(at + 'const NEWS = '.length, end + 3))().filter((x) => !siteOnly.has(x.n));
// what is new in the phone's app alone, told with the entry of the same day
const phoneOnly = { 69: [['الساعة والأزرار في الجوال', 'الساعة والبطارية ظاهرتان نهارًا وليلًا وفي ملء الشاشة، وأزرار التنقل في أندرويد شفافة فوق الصفحة. ولك أن تخفي شريط الحالة في ملء الشاشة من الإعدادات ← المظهر والتلوين، فتظهر الساعة بين اسم السورة ورقم الجزء.', 0]] };
for (const x of NEWS) x.items.push(...(phoneOnly[x.n] || []));
const q = (s) => "'" + s.replace(/\\/g, '\\\\').replace(/'/g, "\\'").replace(/\$/g, '\\$') + "'";
let out = '// Made by tool/news.js from the web app\'s NEWS: do not edit by hand.\n// ignore_for_file: lines_longer_than_80_chars\n\n';
out += "import 'news_entry.dart';\n\nconst news = <NewsEntry>[\n";
for (const x of NEWS) {
  out += `  NewsEntry(${x.n}, ${q(x.d)}, [\n`;
  for (const [t, d] of x.items) out += `    (${q(t)}, ${q(d)}),\n`;
  const quiet = x.items.flatMap((i, k) => (i[2] === 0 ? [k] : []));   // (a mended fault, a change of design: in the list alone)
  out += quiet.length ? `  ], {${quiet.join(', ')}}),\n` : '  ]),\n';
}
out += '];\n';
fs.writeFileSync('lib/data/news.dart', out);
console.log(NEWS.length, 'entries,', NEWS.reduce((s, x) => s + x.items.length, 0), 'items');
