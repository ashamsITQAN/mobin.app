// Makes test/fixtures/follow-cases.jsonl.gz: recitations followed by the web app's own code (the fol… functions of
// public/index.html, taken from the page by name and run as they are, with the page around them stood in for), for
// test/follow_test.dart to hold the Dart port (lib/recite/follow.dart) to. Each line is one sitting: its settings, its
// events, and after every event the place reached and a hash of the whole state.
//   node tool/follow_cases.mjs | gzip -9n > test/fixtures/follow-cases.jsonl.gz   (from mobile/)
//   node tool/follow_cases.mjs --rows > test/fixtures/follow-rows.json     (the ayat the cases are read from)
//   SHOW=<case>:<event> node tool/follow_cases.mjs                         (the state there, in full, to compare)
// The units are NOT the model's: a few lines below turn the written words into made-up units of the same kind (the
// model's own reference is not public data). The following only compares units, so any units hold the two to each other.
import fs from 'node:fs';
import vm from 'node:vm';

const here = new URL('.', import.meta.url);
const html = fs.readFileSync(process.env.PAGE || new URL('../../public/index.html', here), 'utf8').split('\n');
const fixture = new URL('../test/fixtures/follow-rows.json', here);

// ---- the ayat: whole surahs and stretches, from the site's data/search.json
if (process.argv.includes('--rows')) {
  const all = JSON.parse(fs.readFileSync(new URL('../../public/data/search.json', here), 'utf8')), meta = JSON.parse(fs.readFileSync(new URL('../../public/data/meta.json', here), 'utf8'));
  const keep = (s, a) => s === 1 || (s === 2 && a <= 62) || (s === 18 && a <= 10) || (s === 16 && a >= 90 && a <= 100) || (s === 29 && a >= 40 && a <= 50) || s === 36 || s === 55 || s === 67 || s >= 78;
  const rows = all.filter((r) => keep(r[0], r[1])), names = {};
  rows.forEach((r) => { names[r[0]] = meta.surahs[r[0]].name; });
  console.log(JSON.stringify({ rows, names }));
  process.exit(0);
}
const { rows, names } = JSON.parse(fs.readFileSync(fixture, 'utf8'));

// ---- made-up units from the written words (the same lines are in test/follow_support.dart)
const LETTERS = 'ءبتثجحخدذرزسشصضطظعغفقكلمنهوي';
function unitsOf(words) {
  const units = [], wordsOf = []; let w = 0;
  const push = (id) => { units.push(id); wordsOf.push(w); };
  words.forEach((word, wi) => {
    if (wi) { units.push(1); wordsOf.push(w - 1); }
    const cs = [...word].map((c) => c.charCodeAt(0)), marked = cs.some((c) => (c >= 0x64b && c <= 0x652) || c === 0x670), n0 = units.length;
    for (let i = 0; i < cs.length; i++) {
      let c = cs[i]; const next = cs[i + 1] || 0, last = units.length > n0 ? units[units.length - 1] : 0, vowelNext = next >= 0x64b && next <= 0x650;
      if (c === 0x623 || c === 0x625 || c === 0x624 || c === 0x626) c = 0x621;
      if (c === 0x629) c = 0x62a;
      if (!marked) {   // opening letters: each letter is a spoken word of its own
        const k = LETTERS.indexOf(String.fromCharCode(c === 0x627 || c === 0x649 ? 0x621 : c)); if (k < 0) continue;
        if (units.length > n0) { units.push(1); wordsOf.push(w); w += 1; }
        push(2 + k); push(34);
      } else if (c === 0x64e) push(31); else if (c === 0x650) push(32); else if (c === 0x64f) push(33);
      else if (c === 0x64b) { push(31); push(2 + LETTERS.indexOf('ن')); } else if (c === 0x64d) { push(32); push(2 + LETTERS.indexOf('ن')); } else if (c === 0x64c) { push(33); push(2 + LETTERS.indexOf('ن')); }
      else if (c === 0x670 || c === 0x627 || c === 0x649) { if (last === 31) units[units.length - 1] = 34; else if (c === 0x670) push(34); }
      else if (c === 0x622) { push(2); push(34); }
      else if (c === 0x648 && last === 33 && !vowelNext) units[units.length - 1] = 36;
      else if (c === 0x64a && last === 32 && !vowelNext) units[units.length - 1] = 35;
      else { const k = LETTERS.indexOf(String.fromCharCode(c)); if (k >= 0) push(2 + k); }
    }
    if (units.length === n0) push(2);
    w += 1;
  });
  return { units, words: wordsOf, wordCount: w };
}

// ---- the page stood in for: which words are in sight, and the lines they stand on (nine words to a line)
const pageOf = new Map(), pageWords = new Map();
rows.forEach((r) => r[3].forEach((_, i) => { const k = `${r[0]}:${r[1]}:${i + 1}`; pageOf.set(k, r[2]); (pageWords.get(r[2]) || pageWords.set(r[2], []).get(r[2])).push(k); }));
const linesOf = new Map();
const lines = (p) => { if (!linesOf.has(p)) { const ws = pageWords.get(p) || [], l = []; for (let i = 0; i < ws.length; i += 9) l.push({ first: ws[i], querySelector: () => ({ dataset: { wordKey: ws[i] } }) }); linesOf.set(p, l); } return linesOf.get(p); };

// ---- the web's own functions
function grab(name) {
  const i = html.findIndex((l) => l.startsWith(`function ${name}(`) || l.startsWith(`async function ${name}(`) || l.startsWith(`const ${name} = `));
  if (i < 0) throw new Error('not in the page: ' + name);
  if (!html[i].replace(/\s+\/\/.*$/, '').trimEnd().endsWith('{')) return html[i];
  let j = i; while (html[j] !== '}') j += 1;
  return html.slice(i, j + 1).join('\n');
}
const NAMES = ['folLocate', 'folTrack', 'folIsFatiha', 'folFatiha', 'folAhead', 'folGapSkip', 'folCross', 'folStrict', 'folHold', 'folWordsIn', 'folSkipped', 'folBasmala', 'folFloor', 'folLinesUp', 'folUnitOf', 'folSurahEdge', 'folTakbir', 'folRestart', 'folBackFrom', 'folLay', 'folResume', 'folHeard', 'folHeard1', 'folHint', 'folName', 'folAway', 'folReveal', 'takeEnd', 'folCut', 'imamSet', 'folIndex'];

function world() {
  const log = [], w = { log, clock: 1000, shown: [1], two: false, hintKeys: [] };
  const el = () => ({ hidden: true, textContent: '', classList: { s: new Set(), add(c) { this.s.add(c); }, remove(c) { this.s.delete(c); }, contains(c) { return this.s.has(c); }, toggle() {} }, setAttribute() {} });
  const els = {};
  const sight = (k) => pageOf.has(k) && w.shown.includes(pageOf.get(k));
  const ctx = {
    console, Math, Map, Set, Uint8Array, Uint16Array, Int32Array, Float32Array, Object, Array, Infinity, String, Number, JSON, Promise,
    FOL: { on: false, K: 6 }, imam: false, imamHide: null, FV: { pos: null }, tsStrict: false, tsHide: true, tsHint: true, tsFb: true, cur: 1, mic: null, qlSession: null,
    meta: { last: 604 },
    $: (s) => els[s] || (els[s] = el()),
    document: { body: { classList: { toggle() {} } } },
    navigator: { vibrate: () => { log.push('shake'); } },
    performance: { now: () => w.clock },
    setTimeout: (fn, ms) => { if (w.hintKeys.length) { log.push(`hint:${w.hintKeys.join(',')}:${ms}`); w.hintKeys = []; } },
    ar: (v) => String(v).replace(/\d/g, (d) => '٠١٢٣٤٥٦٧٨٩'[d]),
    surahName: (s) => 'سورة ' + names[s],
    tsSay: (t) => { log.push('say:' + t); },
    tsClasses: () => {},
    getJSON: async () => rows,
    spread: {
      querySelector: (sel) => {
        const m = /data-word-key="([^"]+)"/.exec(sel); if (!m || !sight(m[1])) return null;
        const k = m[1];
        return { classList: { add: (c) => { if (c === 'hint') w.hintKeys.push(k); }, remove() {} }, closest: () => lines(pageOf.get(k)).find((l, i, a) => { const at = pageWords.get(pageOf.get(k)).indexOf(k); return i === Math.floor(at / 9); }) };
      },
      querySelectorAll: (sel) => (sel.includes('.page[') ? w.shown.map((p) => ({ dataset: { page: String(p) } })) : sel.includes('g.line') ? w.shown.flatMap((p) => lines(p)) : []),
    },
  };
  ctx.fSay = (t) => { if (!ctx.imam) ctx.tsSay(t); };
  // the page's own painting stood in for: the words are not drawn here; the page turns to the word reached
  ctx.folPaint = (move) => {
    log.push('p' + (move ? 1 : 0));
    const k = ctx.FOL.now; if (!move || !k || sight(k)) return;
    const [s, a] = k.split(':').map(Number), row = rows.find((x) => x[0] === s && x[1] === a);
    w.turn(row && !w.shown.includes(row[2]) ? row[2] : Math.min(604, Math.max(...w.shown, ctx.cur) + 1));
  };
  w.turn = (p) => { ctx.cur = p; w.shown = w.two ? [p - ((p - 1) % 2), p - ((p - 1) % 2) + 1] : [p]; };
  vm.createContext(ctx);
  vm.runInContext(NAMES.map(grab).join('\n').replace(/^const folName = /m, 'var folName = '), ctx);
  w.ctx = ctx; w.els = els;
  return w;
}

// ---- the whole state, as one line (test/follow_test.dart writes the same line from the Dart side)
const n = (v) => (v == null ? '-' : String(v)), b = (v) => (v ? '1' : '0');
function state(w) {
  const { FOL } = w.ctx, a = FOL.away, e = FOL.edge, o = FOL.open, t = FOL.take;
  const out = [
    n(FOL.pos), n(FOL.from), FOL.now || '', n(FOL.heardFrom), n(FOL.seen || 0), n(FOL.cut || 0), n(FOL.bad || 0), n(FOL.walked || 0), n(FOL.notes || 0), n(FOL.hints || 0), n(FOL.g1), n(FOL.g2),
    b(w.ctx.$('#ts-bar').classList.contains('away')), b(w.ctx.$('#ts-jump').hidden), b(w.ctx.imam), b(w.ctx.tsHide),
    a ? [a.cut, a.hit ? a.hit.from + '>' + a.hit.pos : '-', b(a.shown), b(a.hold), n(a.heldAt), a.cand ? a.cand.from + '>' + a.cand.pos : '-'].join(',') : '-',
    e ? [e.pos, e.h, b(e.said), b(e.no), n(e.skip)].join(',') : '-',
    o ? [n(o.ist), n(o.bsm), b(o.done), b(o.said)].join(',') : '-',
    FOL.miss ? FOL.miss.join(',') : '-',
    FOL.fat ? [FOL.fat.cut, FOL.fat.end, FOL.fat.rest, b(FOL.fat.run)].join(',') : '-',
    [...FOL.done].map(([k, r]) => `${k}=${r[0]}-${r[1]}`).join(' '), [...(FOL.skipW || [])].join(' '), [...FOL.full].join(' '), [...FOL.gs].join(' '),
    t ? [n(t.startPos), n(t.endPos), n(t.low), b(t.away), b(t.extra), b(t.back), b(t.judge), b(t.fin)].join(',') : '-',
    String(w.ctx.cur), w.log.join('¦'),
  ].join('|');
  w.log.length = 0;
  return out;
}
const hash = (s) => { let h = 2166136261; for (let i = 0; i < s.length; i++) { h ^= s.charCodeAt(i); h = Math.imul(h, 16777619) >>> 0; } return h; };

// ---- one event
function play(w, ev, st) {
  const c = w.ctx, F = c.FOL;
  switch (ev[0]) {
    case 'take': F.seen = 0; F.cut = 0; F.take = { startPos: F.pos, context: 'c', away: false, fin: null }; c.qlSession = { reportRecited: (s, a, z) => { w.log.push(`rec:${s}:${a}:${z}`); }, finish: () => true }; st.tokens = []; break;
    case 'c': { st.tokens = st.tokens.slice(0, ev[1]).concat(ev[2]); c.folHeard({ tokens: st.tokens.map((id) => ({ id })), settled: ev[3], isFinal: !!ev[4] }); break; }
    case 'cut': c.mic.quietMs = ev[1]; c.mic.spoke = !!ev[2]; c.folCut(); break;
    case 'end': c.takeEnd(!!ev[1]); break;
    case 'clock': w.clock += ev[1]; break;
    case 'hint': c.folHint(); break;
    case 'imam': c.imamSet(!!ev[1]); break;
    case 'jump': { const hit = F.away && F.away.hit; if (hit) { F.pos = hit.pos; F.from = hit.from; F.walked = 24; c.folAway(null); c.folReveal(); } break; }
    case 'page': w.turn(ev[1]); break;
    case 'strict': c.tsStrict = !!ev[1]; break;
    default: throw new Error('event ' + ev[0]);
  }
}

async function open(set) {
  const w = world(), c = w.ctx;
  await c.folIndex({ reference: { isDownloaded: true, units: async (s, a) => unitsOf(rows.find((r) => r[0] === s && r[1] === a)[3]) }, tokens: { blank: 0, wordBar: 1 } });
  w.log.length = 0;
  Object.assign(c, { tsStrict: !!set.strict, tsHide: set.hide !== false, tsHint: set.hint !== false, tsFb: set.fb !== false });
  w.two = !!set.two; w.turn(set.page || 1);
  // (folStart, then folTake)
  Object.assign(c.FOL, { on: true, done: new Map(), skipW: new Set(), full: new Set(), gs: new Set(), now: '', g1: null, g2: null });
  Object.assign(c.FOL, { pos: null, seen: 0, cut: 0, bad: 0, walked: 0, away: null, notes: 0, judged: 0, full: new Set(), gs: new Set(), take: null, open: {}, edge: null, fat: null, hints: 0 });
  c.mic = { quietMs: 0, spoke: false, sink: null };
  if (set.imam) c.imamSet(true);
  return w;
}

// ---- the readers
let seed = 20261218;
const rnd = () => { seed |= 0; seed = (seed + 0x6d2b79f5) | 0; let t = Math.imul(seed ^ (seed >>> 15), 1 | seed); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
const int = (lo, hi) => lo + Math.floor(rnd() * (hi - lo + 1)), pick = (a) => a[Math.floor(rnd() * a.length)];

async function sitting(name, set, script) {
  const w = await open(set), F = w.ctx.FOL, st = { tokens: [] }, evs = [], out = [];
  const G = (s, a) => rows.findIndex((r) => r[0] === s && r[1] === a);
  const run = (ev) => { play(w, ev, st); const s = state(w); if (process.env.SHOW === `${name}:${evs.length}`) console.error(s); evs.push(ev); out.push([hash(s), F.pos == null ? -1 : F.pos]); };
  let said = [], sent = 0;   // what the reader has said in this take, and how much of it the model has settled
  const take = () => { run(['take']); said = []; sent = 0; };
  // the model: what was said comes a few units at a time, the last ones still unsettled (and now and then heard wrong at first)
  const emit = (final) => {
    while (sent < said.length || final) {
      const to = Math.min(said.length, sent + int(2, 7)), pend = final && to === said.length ? 0 : Math.min(said.length - to, int(0, 3));
      const tokens = said.slice(0, to + pend).map((id, i) => (i >= to && rnd() < 0.3 ? int(2, 36) : id));
      let keep = 0; while (keep < st.tokens.length && keep < tokens.length && st.tokens[keep] === tokens[keep]) keep += 1;
      const last = final && to === said.length;
      run(['c', keep, tokens.slice(keep), to, last ? 1 : 0]); sent = to;
      if (last) break;
      if (rnd() < 0.25) cut(int(0, 300));
    }
  };
  // what the reader says: units of the text with the slips of a model (a sound missed, another heard, one added, a long vowel for its short one)
  const noisy = (ids, rate) => { const o = []; for (const u of ids) { const r = rnd(); if (r < rate * 0.35) continue; if (r < rate * 0.6) o.push(int(2, 36)); else if (r < rate * 0.8) { o.push(int(2, 36)); o.push(u); } else if (r < rate && u > 30) o.push(u > 33 ? u - 3 : u + 3); else o.push(u); if (rnd() < 0.04) o.push(pick([0, 1, 37])); } return o; };
  const cut = (ms, spoke = true) => { run(['cut', ms, spoke ? 1 : 0]); if (F.take && F.take.fin) { said = said.slice(); emit(true); take(); } };
  const api = {
    F, G, w, run, take, cut,
    U: (from, to) => Array.from(F.U.subarray(from, to)),
    ayat: (g1, g2) => Array.from(F.U.subarray(F.start[g1], F.start[g2 + 1])),
    say: (ids, rate = 0.06) => { said = said.concat(noisy(ids, rate)); emit(false); },
    basmala: () => api.say(api.U(F.start[0], F.start[1]), 0.03),
    ist: () => api.say(Array.from(F.ist), 0.03),
    takbir: () => api.say(Array.from(F.takbir), 0.03),
    noise: (k) => api.say(Array.from({ length: k }, () => int(2, 36)), 0),
    stop: (judge = true) => { run(['end', judge ? 1 : 0]); emit(true); },
    wordStart: (p) => { while (p > 0 && F.ug[p - 1] === F.ug[p] && F.uw[p - 1] === F.uw[p]) p -= 1; return p; },
  };
  take();
  script(api);
  return JSON.stringify({ name, set, ev: evs, out });
}

const cases = [];
const add = (name, set, script) => cases.push(() => sitting(name, set, script));
const P = (s, a) => rows.find((r) => r[0] === s && r[1] === a)[2];

// plain reading, from the start of an ayah on the open page, with pauses at the ends of ayat
for (const [s, a, k] of [[2, 1, 5], [36, 1, 12], [55, 1, 20], [67, 1, 6], [78, 1, 16], [93, 1, 11], [112, 1, 4], [2, 30, 3]]) for (const strict of [false, true]) for (const two of [false, true]) {
  add(`plain ${s}:${a} ${strict ? 'strict' : ''} ${two ? 'two' : ''}`, { page: P(s, a), strict, two }, (r) => { const g = r.G(s, a); for (let i = 0; i < k; i++) { r.say(r.ayat(g + i, g + i), i % 3 === 2 ? 0.12 : 0.05); r.cut(pick([200, 500, 700])); } r.stop(); });
}
// from the middle of an ayah, the mushaf open elsewhere
for (const [s, a, page] of [[2, 20, 300], [36, 12, 1], [67, 3, 2], [55, 30, 440], [100, 2, 599], [2, 255, 100]].filter(([s, a]) => rows.some((r) => r[0] === s && r[1] === a))) {
  add(`elsewhere ${s}:${a}`, { page, hide: false }, (r) => { const g = r.G(s, a), p = r.wordStart(r.F.start[g] + 9); r.say(r.U(p, r.F.start[g + 3])); r.cut(600); r.say(r.ayat(g + 3, g + 4)); r.stop(); });
}
// the opening: the isti'adha and the basmala, then the ayat
for (const [s, a] of [[2, 1], [36, 1], [1, 1], [67, 5], [112, 1]]) for (const pause of [false, true]) for (const what of ['both', 'ist', 'bsm']) {
  add(`opening ${what} ${s}:${a} ${pause ? 'pause' : ''}`, { page: P(s, a) }, (r) => { if (what !== 'bsm') r.ist(); if (pause) r.cut(400); if (what !== 'ist') r.basmala(); if (pause) r.cut(400); const g = r.G(s, a); r.say(r.ayat(g, g + 2)); r.cut(600); r.stop(); });
}
// the basmala said with the first page open: al-Fatiha itself, or another surah it opens (four of them with «الحمد لله» too)
for (const [s, a] of [[1, 2], [2, 1], [18, 1], [36, 1], [67, 1], [78, 1], [93, 1], [97, 1], [103, 1], [108, 1], [112, 1], [114, 1]]) for (const pause of [false, true]) for (const ist of [false, true]) for (const strict of [false, true]) {
  add(`first page ${s}:${a} ${pause ? 'pause' : ''} ${ist ? 'ist' : ''} ${strict ? 'strict' : ''}`, { page: 1, strict }, (r) => { if (ist) r.ist(); r.basmala(); if (pause) r.cut(700); const g = r.G(s, a); for (let i = 0; i < 4 && rows[g + i] && rows[g + i][0] === s; i++) { r.say(r.ayat(g + i, g + i)); if (pause) r.cut(500); } r.stop(); });
}
// from a surah to the next, with the basmala between them (or without it)
for (const s of [93, 94, 99, 105, 109, 112, 113]) for (const strict of [false, true]) for (const mode of ['bsm', 'pause', 'none']) {
  add(`surahs ${s} ${mode} ${strict ? 'strict' : ''}`, { page: P(s, 1), strict }, (r) => { const g = r.G(s, 1), g2 = r.G(s + 1, 1); r.say(r.ayat(g, g2 - 1)); if (mode !== 'bsm') r.cut(500); if (mode !== 'none') r.basmala(); if (mode === 'pause') r.cut(400); r.say(r.ayat(g2, Math.min(g2 + 3, r.G(s + 1, 1) + 3))); r.cut(500); r.stop(); });
}
// a repeat: back a few words, or to the start of the ayah or of the one before it
for (const [s, a] of [[2, 6], [36, 20], [55, 10], [67, 2], [78, 6], [2, 40]]) for (const strict of [false, true]) for (const back of [3, 6, 'ayah', 'before']) {
  add(`repeat ${s}:${a} ${back} ${strict ? 'strict' : ''}`, { page: P(s, a), strict }, (r) => {
    const g = r.G(s, a), F = r.F; r.say(r.ayat(g, g)); const mid = r.wordStart(F.start[g + 1] + Math.floor((F.start[g + 2] - F.start[g + 1]) * 0.7)); r.say(r.U(F.start[g + 1], mid));
    let p = mid; if (back === 'ayah') p = F.start[g + 1]; else if (back === 'before') p = F.start[g]; else for (let i = 0; i < back; i++) p = r.wordStart(p - 1);
    r.say(r.U(p, F.start[g + 3])); r.cut(600); r.say(r.ayat(g + 3, g + 3)); r.stop();
  });
}
// words passed over, an ayah passed over, and going back to it
for (const [s, a] of [[2, 8], [36, 30], [55, 40], [67, 10], [78, 20], [2, 50]]) for (const strict of [false, true]) for (const what of ['two', 'four', 'ayah', 'ayah-back', 'word']) {
  add(`skip ${s}:${a} ${what} ${strict ? 'strict' : ''}`, { page: P(s, a), strict }, (r) => {
    const g = r.G(s, a), F = r.F; r.say(r.ayat(g, g));
    if (what === 'ayah' || what === 'ayah-back') { r.say(r.ayat(g + 2, g + 3)); if (what === 'ayah-back') { r.say(r.ayat(g + 1, g + 4)); } else r.say(r.ayat(g + 4, g + 4)); }
    else { let p = r.wordStart(F.start[g + 1] + 8), q = p; for (let i = 0; i < (what === 'two' ? 2 : what === 'word' ? 1 : 4); i++) { q += 1; while (q < F.start[g + 2] && q !== r.wordStart(q)) q += 1; } r.say(r.U(F.start[g + 1], p)); r.say(r.U(q, F.start[g + 3])); if (strict) r.say(r.U(p, F.start[g + 3])); }
    r.cut(700); r.stop();
  });
}
// leaving the place: another surah read, then «انتقل», or a return to the place
for (const [s, a, s2, a2] of [[2, 3, 67, 1], [36, 5, 55, 1], [67, 2, 2, 30], [78, 3, 36, 40], [55, 5, 93, 1]]) for (const strict of [false, true]) for (const then of ['jump', 'return', 'on', 'noise']) {
  add(`away ${s}:${a} ${s2}:${a2} ${then} ${strict ? 'strict' : ''}`, { page: P(s, a), strict }, (r) => {
    const g = r.G(s, a), h = r.G(s2, a2), F = r.F; r.say(r.ayat(g, g + 1)); const mid = r.wordStart(F.start[g + 2] + 10); r.say(r.U(F.start[g + 2], mid));
    if (then === 'noise') { r.noise(40); r.say(r.U(mid, F.start[g + 4])); } else { r.say(r.ayat(h, h + 1)); if (then === 'jump') { r.run(['jump']); r.say(r.ayat(h + 2, h + 3)); } else if (then === 'return') r.say(r.U(mid, F.start[g + 4])); else r.say(r.ayat(h + 2, h + 4)); }
    r.cut(700); r.stop();
  });
}
// nothing of the mushaf at first, then a reading
for (const [s, a] of [[2, 2], [36, 2], [67, 1], [110, 1]]) add(`noise first ${s}:${a}`, { page: P(s, a) }, (r) => { r.noise(int(10, 30)); const g = r.G(s, a); r.say(r.ayat(g, g + 3)); r.cut(500); r.stop(); });
// the prompt: a pause with the ayat hidden, asked once and again
for (const [s, a] of [[2, 4], [36, 8], [78, 2]]) for (const hide of [true, false]) add(`prompt ${s}:${a} ${hide ? '' : 'shown'}`, { page: P(s, a), hide }, (r) => {
  const g = r.G(s, a), F = r.F; r.say(r.ayat(g, g)); const mid = r.wordStart(F.start[g + 1] + 7); r.say(r.U(F.start[g + 1], mid));
  r.run(['clock', 6500]); r.run(['hint']); r.run(['clock', 1000]); r.run(['hint']); r.run(['clock', 2300]); r.run(['hint']); r.run(['clock', 300]); r.run(['hint']); r.run(['clock', 4000]); r.run(['hint']); r.say(r.U(mid, F.start[g + 2])); r.run(['clock', 7000]); r.run(['hint']); r.stop();
});
// a long silence in the middle of an ayah, and takes that end by themselves
for (const [s, a] of [[2, 5], [55, 3], [67, 4]]) add(`silence ${s}:${a}`, { page: P(s, a) }, (r) => { const g = r.G(s, a), F = r.F; r.say(r.ayat(g, g)); const mid = r.wordStart(F.start[g + 1] + 6); r.say(r.U(F.start[g + 1], mid)); r.cut(10500); r.say(r.U(mid, F.start[g + 3])); r.cut(800); r.say(r.ayat(g + 3, g + 3)); r.cut(450); r.stop(false); });
// the imam: the takbir, al-Fatiha in every rak'ah, reading on from the place, and reading elsewhere
for (const [s, a, s2, a2] of [[2, 30, 2, 34], [36, 1, 36, 13], [67, 1, 78, 1], [55, 1, 55, 14], [93, 1, 94, 1]]) for (const fatiha of [true, false]) {
  add(`imam ${s}:${a} ${s2}:${a2} ${fatiha ? 'fatiha' : ''}`, { page: P(s, a), imam: true }, (r) => {
    const g = r.G(s, a), h = r.G(s2, a2), fat = () => r.say(r.ayat(0, 6), 0.04);
    r.takbir(); if (fatiha) fat(); r.say(r.ayat(g, g + 2)); r.takbir(); r.noise(12); r.cut(2500); r.takbir(); r.takbir();
    if (fatiha) fat(); r.say(r.ayat(h, h + 2)); r.say(r.ayat(h + 3, h + 3)); r.takbir(); r.run(['imam', 0]); r.stop();
  });
}
// «فاتح» turned on in the middle of a sitting, and strict recitation turned on
add('imam mid', { page: P(36, 1) }, (r) => { const g = r.G(36, 1); r.say(r.ayat(g, g + 2)); r.run(['imam', 1]); r.takbir(); r.say(r.ayat(g + 3, g + 5)); r.run(['imam', 0]); r.say(r.ayat(g + 6, g + 7)); r.stop(); });
add('strict mid', { page: P(67, 1) }, (r) => { const g = r.G(67, 1), F = r.F; r.say(r.ayat(g, g + 1)); r.run(['strict', 1]); const p = r.wordStart(F.start[g + 2] + 9); r.say(r.U(F.start[g + 2], p)); r.say(r.U(r.wordStart(p + 14), F.start[g + 3])); r.say(r.U(p, F.start[g + 4])); r.stop(); });
// free reading: steps on, back, away and over, as they come
for (let k = 0; k < 40; k++) {
  const strict = k % 4 === 1, imam = k % 10 === 7, two = k % 3 === 0;
  const g0 = pick([8, 20, 40, r0(36, 1), r0(55, 1), r0(67, 1), r0(93, 1), r0(100, 1), r0(110, 1)]);
  add(`free ${k}`, { page: rows[g0][2], strict, imam, two, hide: k % 5 !== 0 }, (r) => {
    const F = r.F; let p = F.start[g0];
    if (rnd() < 0.3) r.ist(); if (rnd() < 0.3) r.basmala();
    for (let i = 0; i < 14 && p < F.n - 60; i++) {
      const x = rnd(), len = int(8, 60), q = Math.min(F.n, p + len);
      if (x < 0.55) { r.say(r.U(p, q), pick([0.03, 0.06, 0.12])); p = q; }
      else if (x < 0.68) { p = r.wordStart(Math.max(0, p - int(4, 40))); }
      else if (x < 0.78) { p = Math.min(F.n - 61, r.wordStart(p + int(6, 50))); }
      else if (x < 0.84) r.noise(int(4, 30));
      else if (x < 0.9) { const o = pick([8, r0(36, 1) + 10, r0(55, 1) + 20, r0(67, 1) + 5]); r.say(r.ayat(o, o + 1)); if (rnd() < 0.5) r.run(['jump']); }
      else if (x < 0.95) { r.run(['clock', int(1000, 8000)]); r.run(['hint']); }
      else if (imam) r.takbir(); else r.basmala();
      if (rnd() < 0.5) r.cut(pick([100, 360, 460, 900, 10001]));
      if (rnd() < 0.05) r.run(['page', rows[F.ug[Math.min(F.n - 1, p)]][2]]);
    }
    r.stop(rnd() < 0.7);
  });
}
function r0(s, a) { return rows.findIndex((r) => r[0] === s && r[1] === a); }

const made = [];
for (const c of cases) made.push(await c());
if (!process.env.SHOW) console.log(made.join('\n'));
