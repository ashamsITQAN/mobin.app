// Makes test/fixtures/tikrar-cases.jsonl: sessions of the web app's own Tikrar component (public/tikrar.js), each a
// plan and a run of reports with what the component answered, for test/tikrar_test.dart to hold the Dart port to.
//   node tool/tikrar_cases.mjs > test/fixtures/tikrar-cases.jsonl     (from mobile/)
import * as T from '../../public/tikrar.js';

let seed = 20261218;
const rnd = () => { seed |= 0; seed = (seed + 0x6d2b79f5) | 0; let t = Math.imul(seed ^ (seed >>> 15), 1 | seed); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
const pick = (a) => a[Math.floor(rnd() * a.length)], int = (lo, hi) => lo + Math.floor(rnd() * (hi - lo + 1));
const lines = [];
for (let n = 0; n < 150; n++) {
  const units = []; let at = pick([0, 0, 1370, 25411]);
  for (let i = 0, k = int(1, 6); i < k; i++) { const len = int(900, 31000); units.push({ start: at, end: at + len }); at += len + pick([0, 0, 40, 310]); }
  const options = { talqin: int(0, 4), wasl: int(0, 3), sard: int(0, 3), kind: pick(['plain', 'cumulative', 'linked', 'deep', 'chained']), mode: pick(['repeat', 'repeat', 'listen']), gap: pick(['manual', 0, 0.5, 1, 1, 1.5, 2]), speed: pick([0.75, 1, 1, 1.25, 1.5, 2]) };
  const steps = T.plan(units, options), s = new T.Session(units, options), run = [];
  const say = (what, arg) => { const a = arg === undefined ? s[what]() : s[what](arg); run.push([what, arg === undefined ? null : arg, T.actionText(a), s.step, s.rep, s.phase, s.progress.remainingMs]); };
  if (rnd() < 0.1) say(pick(['ended', 'resume', 'next']));   // before it starts: nothing happens
  say('start');
  for (let i = 0, k = int(10, 60); i < k; i++) { const r = rnd(); if (r < 0.45) say('ended'); else if (r < 0.8) say('resume'); else if (r < 0.86) say('next'); else if (r < 0.91) say('previous'); else if (r < 0.95) say('restart'); else say('goTo', int(-1, steps.length + 1)); }
  const seg = units.map((u) => ({ start: u.start, end: u.end })), where = [];
  for (let i = 0; i < 6; i++) { const ms = pick([units[0].start - 1, units[0].start, pick(units).end, pick(units).end - 1, int(0, at + 500)]); where.push([ms, T.locate(seg, ms)]); }
  lines.push(JSON.stringify({ units: units.map((u) => [u.start, u.end]), options, plan: T.planText(steps), total: T.totalMs(steps, options), run, where }));
}
console.log(lines.join('\n'));
