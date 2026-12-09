// The recitation-timing tool (tools/tazmin) uses step 10 of Quran Lab's engine, "The spans", over a whole surah.
// Its gate, on every published engine vector that carries heads:
//  1. without going back, one take gives exactly the case's spans, with a window wider than the clip and with the narrow
//     beam used on long audio;
//  2. with going back allowed (12 words), no case of a correct recitation (no mutation of its units) goes back.
const fs = require("fs"), path = require("path"), tz = require("../tools/tazmin/align.js");
const dir = path.join(__dirname, "fixtures", "engine-vectors"), index = JSON.parse(fs.readFileSync(path.join(dir, "index.json"), "utf8"));
const head = (h) => ({ frames: h.frames, classes: h.classes, values: new Float32Array(Uint8Array.from(Buffer.from(h.float32le_base64, "base64")).buffer) });
const BAR = 1;
function align(c, src, width, back) {
  const P = [], pw = []; c.input.units.forEach((u, i) => { if (u !== BAR) { P.push(u); pw.push(c.input.words[i]); } });
  const { st, unitState } = tz.states(P, pw), r = tz.take(head(src.heads.timing_log_probs), P, st, { start: 0, last: true, width, back });
  const at = new Map(r.visits.map((v) => [v[0], v]));
  return { spans: P.map((_, i) => { const v = at.get(unitState[i]); return v ? [i, v[1], v[2]] : [i, -1, -1]; }), backs: tz.spoken(r.visits, st, pw).words.filter((w) => w.back).length };
}
let checked = 0, correct = 0; const fails = [];
for (const f of index.files) {
  const file = JSON.parse(fs.readFileSync(path.join(dir, f.calibration_sha256 + ".json"), "utf8")), byId = new Map(file.cases.map((c) => [c.id, c]));
  for (const c of file.cases) {
    const src = c.heads ? c : c.heads_from ? byId.get(c.heads_from) : null; if (!src || !src.heads || !src.heads.timing_log_probs) continue;
    checked += 1;
    [1e9, 24].forEach((w) => { if (JSON.stringify(align(c, src, w, 0).spans) !== JSON.stringify(c.spans)) fails.push(`${c.id}: spans differ (window ${w})`); });
    if (!c.mutation) { correct += 1; const b = align(c, src, 1e9, 12).backs; if (b) fails.push(`${c.id}: a correct recitation went back ${b} time(s)`); }
  }
}
console.log(`tazmin: ${checked} cases with the engine's spans; ${correct} correct recitations, none going back` + (fails.length ? ` — ${fails.length} failures` : ""));
fails.slice(0, 20).forEach((x) => console.log("  " + x));
if (!checked || fails.length) process.exit(1);
