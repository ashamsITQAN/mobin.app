// Writes test/fixtures/search-cases.json and search-cases-full.json: what the web app's own search() and searchPlaces()
// (cut out of public/index.html) answer for each query already there, plus any given after the html.
//   node tool/search_cases.js <public/index.html> [query…]
// The full cases need assets/data/search.json (tool/assets.sh). Run again whenever the web app's search changes.
const fs = require('fs');
const html = fs.readFileSync(process.argv[2], 'utf8'), more = process.argv.slice(3);
const cut = (from, to) => { const a = html.indexOf(from), b = html.indexOf(to, a); if (a < 0 || b < 0) throw new Error('not found: ' + from); return html.slice(a, b); };
const code = cut('const ayatWord', '\n') + '\n' + cut('const MARKS = /', 'const findBox') + cut('function searchPlaces', 'const recentQ');
const meta = JSON.parse(fs.readFileSync('test/fixtures/meta.json', 'utf8'));
function run(rowsFile) {
  const rows = JSON.parse(fs.readFileSync(rowsFile, 'utf8'));
  const ar = (v) => String(v).replace(/\d/g, (d) => '٠١٢٣٤٥٦٧٨٩'[d]);
  let went = null; const jump = (page, ayah) => { went = { page, ayah: ayah || null }; };
  const getJSON = async () => rows;
  const api = new Function('meta', 'ar', 'jump', 'getJSON', code + '\nreturn { search, searchPlaces, loadCorpus, ayahRef: typeof ayahRef === "function" ? ayahRef : () => [], fold };')(meta, ar, jump, getJSON);
  return api.loadCorpus().then(() => ({
    ...api,
    places: (q) => api.searchPlaces(q).map(([title, sub, go]) => { went = null; go(); return { title, sub, page: went.page, ayah: went.ayah }; }),
    refs: (q) => {
      const f = api.fold(q).replace(/[٠-٩]/g, (d) => '٠١٢٣٤٥٦٧٨٩'.indexOf(d)).replace(/[۰-۹]/g, (d) => '۰۱۲۳۴۵۶۷۸۹'.indexOf(d)).trim();
      return /^(سوره|السوره|جز|الجز|حزب|الحزب|صفحه|الصفحه|ص)?\s*(\d{1,3})$/.test(f) ? [] : api.ayahRef(f).map(({ s, a, ok }) => [s, a, ok]);
    },
  }));
}
const sum = (t) => { let h = 0x811c9dc5; for (let i = 0; i < t.length; i++) h = Math.imul(h ^ t.charCodeAt(i), 0x01000193) >>> 0; return h; };
(async () => {
  const small = await run('test/fixtures/search.json');
  const old = JSON.parse(fs.readFileSync('test/fixtures/search-cases.json', 'utf8'));
  const qs = [...new Set([...old.map((c) => c.q), ...more])];
  const cases = qs.map((q) => { const { hits, fuzzy } = small.search(q); return { q, fuzzy, hits: hits.map(({ r, idx }) => [r.s + ':' + r.a, idx]), places: small.places(q), refs: small.refs(q) }; });
  fs.writeFileSync('test/fixtures/search-cases.json', JSON.stringify(cases) + '\n');
  if (!fs.existsSync('assets/data/search.json')) return console.log('small only:', cases.length);
  const full = await run('assets/data/search.json');
  const oldF = JSON.parse(fs.readFileSync('test/fixtures/search-cases-full.json', 'utf8'));
  const fq = [...new Set([...oldF.map((c) => c.q), ...more])];
  const fc = fq.map((q) => { const { hits, fuzzy } = full.search(q), h = hits.map(({ r, idx }) => [r.s + ':' + r.a, idx]); return { q, fuzzy, count: h.length, first: h.slice(0, 4), sum: sum(JSON.stringify(h)), places: full.places(q), refs: full.refs(q) }; });
  fs.writeFileSync('test/fixtures/search-cases-full.json', JSON.stringify(fc) + '\n');
  console.log('cases', cases.length, 'full', fc.length);
})();
