// The mushaf ornament themes («زخرفة المصحف»): one file for each printed mushaf, cut from quran.ws's quran-assets.
//   git clone --depth 1 https://github.com/quran-ws/quran-assets <dir>
//   node tools/ornaments/build.mjs <dir>
// Writes public/ornaments/<key>.json (the ayah's mark, the surah's header, the margin's mark, the pieces of the page's border),
// public/ornaments/<key>.webp (the settings' picture) and public/ornaments/frame.js (their code that lays a border at any size).
// The designs belong to the King Fahd Complex, which permits all use except printing inside Saudi Arabia (their LICENSE.md).
import fs from "fs"; import path from "path"; import { createRequire } from "module"; import { pathToFileURL } from "url";
const src = process.argv[2], out = path.join(path.dirname(new URL(import.meta.url).pathname), "../../public/ornaments");
const THEMES = { m1441: "hafs-kfgqpc-1441", m1405: "hafs-kfgqpc-1405", m1405c: "hafs-kfgqpc-1405-coloured", m1405g: "hafs-kfgqpc-1405-green", m1414: "hafs-kfgqpc-1414", m1443: "hafs-kfgqpc-1443-premium", m1440: "hafs-kfgqpc-1440-large", yasin: "hafs-kfgqpc-1440-quarter-yasin" };
const cat = JSON.parse(fs.readFileSync(path.join(src, "catalog.json"), "utf8")), get = (t, s) => cat.assets.find((a) => a.id === t + "/" + s);
const rd = (f) => fs.readFileSync(path.join(src, f), "utf8").replace(/<metadata>[\s\S]*?<\/metadata>\s*/g, "");
const inner = (t) => t.replace(/^[\s\S]*?<svg[^>]*>/, "").replace(/<\/svg>\s*$/, "").replace(/\s*\n\s*/g, "").replace(/ (?:class|data-[a-z-]+)="[^"]*"/g, "").trim();   // (no class of theirs meets the app's own style sheet)
// The whole shape of a margin's mark without what lies outside it, to be filled with the page's colour under its lines (Ahmad, 31 Dec
// 2026: «تظهر بلون المكتب والأصل أن تظهر بلون الصفحة»): strips half a unit high, each a little inside the mark's own edge.
async function shape({ svg, box, h }) {
  const S = 6, im = new Image(); im.src = "data:image/svg+xml;charset=utf-8," + encodeURIComponent(`<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="${100 * S}" height="${Math.round(h * S)}" viewBox="${box}">${svg}</svg>`); await im.decode();
  const W = im.width + 2, H = im.height + 2, c = document.createElement("canvas"); c.width = W; c.height = H; const g = c.getContext("2d"); g.drawImage(im, 1, 1); const D = g.getImageData(0, 0, W, H).data, away = new Uint8Array(W * H), todo = [0]; away[0] = 1;
  while (todo.length) { const i = todo.pop(), x = i % W; for (const j of [x && i - 1, x < W - 1 && i + 1, i - W, i + W]) if (j > 0 && j < W * H && !away[j] && D[j * 4 + 3] < 100) { away[j] = 1; todo.push(j); } }
  const F = (v) => +(v / S).toFixed(1); let d = "";
  for (let y = 2; y < H - 3; y += 3) for (let x = 0, a = -1; x <= W; x++) { const on = x < W && !away[y * W + x] && !away[(y + 2) * W + x]; if (on && a < 0) a = x; if (!on && a >= 0) { if (x - a > 9) d += `M${F(a + 2)} ${F(y - 1)}h${F(x - a - 5)}v.6h-${F(x - a - 5)}z`; a = -1; } }
  return d;
}
// Two prints' ayah marks are only to be had as pictures 60 dots wide, and their drawings, traced from those, have thick broken lines
// (Ahmad, 1 Jan 2027: «تصميم إطار رقم الآية وكذلك إطار رقم الصفحة تالف»). The printed design is the 1441 mushaf's own, which came as
// a drawing: it is taken from there (the same uncoloured outline),
// in the colours of each print's own mark beside the page and border (Ahmad, the same day): flowers, stone, page, lines, and white under the leaves.
const AS_1441 = { m1440: { flower: ["#d5057d", "#f3b4d3"], stone: "#00a2e7", page: "#e8f6fe", line: "#323235" }, m1443: { flower: ["#5aa079", "#9ccdb2"], stone: "#d1411d", page: "#e8f3ec", line: "#323235" } };
function recolour(svg, key, c) {
  const mix = (t) => "#" + [1, 3, 5].map((i) => Math.round(parseInt(c.flower[0].slice(i, i + 2), 16) * (1 - t) + parseInt(c.flower[1].slice(i, i + 2), 16) * t).toString(16).padStart(2, "0")).join("");
  const black = svg.match(/<g fill="#231f20"><path d="([^"]*)"/)[1], whole = black.match(/M[^M]*/g);
  let n = 0;
  const t = svg.replace('<g fill="#231f20">', `<g fill="#fff"><path d="${whole[0].match(/^[^zZ]*[zZ]/)[0]}"/></g><g fill="#231f20">`).replace("#dcecd0", c.page).replace("#48a13e", c.stone)
    .replace(/<(radial|linear)Gradient[\s\S]*?<\/\1Gradient>/g, (g) => { const out = n++ % 2 === 0; return g.replace(/offset="([^"]*)" stop-color="#\w+"/g, (_, o) => `offset="${o}" stop-color="${mix(out ? +o : 1 - o)}"`); });
  return t.replaceAll("#231f20", c.line).replaceAll("hafs-kfgqpc-1441", THEMES[key]);
}
// The page's number has the ornament at the outer side of the page alone, and a round end at the inner (Ahmad, 1 Jan 2027: «اجعل
// الزخرفة من اتجاه الخارج ومن الداخل تشكيل دائري»). Most marks have a lower part of another shape and keep it; where the lower part is the
// upper one again, the drawing for the number has the ring carried round in its place: [half the ring's width, colour] from outside in.
// 1414's ring has no band of its own at the end: its outer point is darkened and the round end is of the same brown, lighter.
const ROUND = {
  m1405: { rings: [[28.85, "#73a976"], [22.15, null]] },
  m1405c: { rings: [[29.13, "#4a4241"], [26.53, "#3e9eb5"], [24.53, "#4a4241"], [21.88, null]] },
  m1414: { rings: [[31.85, "#231f20"], [30.7, "#dcc8a6"], [24.9, "#231f20"], [23.76, null]], dark: ["#b09068", "#7d5c33"], page: "#f0fbea" },
};
function numberMark(key, { w, cx, cy, svg }) {
  const r = ROUND[key]; if (!r) return null;
  const arc = (R, to) => `M${n2(cx - R)} ${n2(cy - 0.6)}v.6a${R} ${R} 0 0 0 ${2 * R} 0v-.6` + (to ? `h${n2(to - R)}v.6a${to} ${to} 0 0 1 ${n2(-2 * to)} 0v-.6z` : "z"), id = "num-" + key;
  const up = r.dark ? svg.replaceAll(...r.dark) : svg;
  return `<clipPath id="${id}"><path d="M0 0h${w}v${n2(cy)}h-${w}z"/></clipPath><g clip-path="url(#${id})">${up}</g>`
    + (r.page ? `<path fill="${r.page}" d="${arc(r.rings.at(-1)[0] + 0.3)}"/>` : "")
    + r.rings.slice(0, -1).map(([R, c], i) => `<path fill="${c}" d="${arc(R, r.rings[i + 1][0])}"/>`).join("")
    + (r.dark ? [-1, 1].map((i) => `<path fill="${r.rings[0][1]}" d="M${n2(cx + i * r.rings[0][0])} ${n2(cy - 0.5)}h${n2(-i * (r.rings[0][0] - r.rings.at(-1)[0]))}v1.15h${n2(i * (r.rings[0][0] - r.rings.at(-1)[0]))}z"/>`).join("") : "");   // (a line where the band changes its colour)
}
const n2 = (v) => +(+v).toFixed(3);
fs.writeFileSync(path.join(out, "frame.js"), "// quran-assets, qa/frame/frame.js, unchanged. Copyright 2026 Quran.ws, MIT License: https://github.com/quran-ws/quran-assets\n" + fs.readFileSync(path.join(src, "qa/frame/frame.js"), "utf8"));
const F = await import(pathToFileURL(path.join(src, "qa/frame/frame.js")).href.replace(/$/, "")).catch(async () => { fs.copyFileSync(path.join(src, "qa/frame/frame.js"), "/tmp/frame-build.mjs"); return import("/tmp/frame-build.mjs"); });
const { chromium } = createRequire(import.meta.url)("playwright"), b = await chromium.launch(), p = await b.newPage({ viewport: { width: 300, height: 140 }, deviceScaleFactor: 1 });
for (const [key, id] of Object.entries(THEMES)) {
  const as = AS_1441[key], mk = get("ayah-markers", as ? THEMES.m1441 : id), hd = get("surah-headers", id), mf = get("margin-frames", id), pf = get("page-frames", id);
  if ([mk, hd, mf, pf].some((a) => a && a.license.status !== "confirmed")) throw new Error(id + ": a licence is not confirmed");
  const o = { width: 100 }, tab = F.markup(mf.slices, Object.fromEntries(Object.entries(mf.slices.files).map(([k, f]) => [k, rd(f)])), o), lay = F.layout(mf.slices, o), s = lay.slots[0];
  const box = tab.match(/viewBox="([^"]*)"/)[1];
  const v = { source: id, mark: { w: n2(mk.aspect * 100), cx: n2(mk.slots[0].cx), cy: n2(mk.slots[0].cy), svg: as ? recolour(inner(rd(mk.variants.color)), key, as) : inner(rd(mk.variants.color)) },
    head: { w: n2(hd.aspect * 100), svg: inner(rd(hd.variants.color)) },
    tab: { box, w: n2(lay.box[0]), h: n2(lay.box[1]), slot: [s.x, s.y, s.w, s.h].map(n2), svg: inner(tab) } };
  if (pf) { const { files, grey, printed, ...g } = pf.slices; v.frame = { slices: { ...g, printed, files }, pieces: Object.fromEntries(Object.entries(files).map(([k, f]) => [k, rd(f)])) }; }
  v.mark.num = numberMark(key, v.mark) || undefined;
  // the drawing of an ayah's mark has a blank margin around it: the box of its ink
  await p.setContent(`<svg id="m" style="width:400px;height:400px" viewBox="0 0 100 100"><g>${v.mark.svg}</g></svg>`);
  v.mark.ink = (await p.evaluate(() => { const s = document.querySelector("#m"), r = s.firstChild.getBoundingClientRect(), o = s.getBoundingClientRect(); return [(r.left - o.left) / 4, (r.top - o.top) / 4, r.width / 4, r.height / 4]; })).map(n2);
  v.mark.low = n2(ROUND[key] ? ROUND[key].rings[0][0] + 0.8 : v.mark.ink[1] + v.mark.ink[3] - v.mark.cy + 0.8);   // (how far the number's frame reaches past the mark's cut at its inner end)
  // where the number has room: how far the opening reaches above and below the mark's middle, in the breadth of the number's letters
  v.mark.open = (await p.evaluate(async ({ svg, w, cx, cy }) => {
    const S = 8, im = new Image(); im.src = "data:image/svg+xml;charset=utf-8," + encodeURIComponent(`<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="${Math.round(w * S)}" height="${100 * S}" viewBox="0 0 ${w} 100">${svg}</svg>`); await im.decode();
    const c = document.createElement("canvas"); c.width = im.width; c.height = im.height; const g = c.getContext("2d"); g.drawImage(im, 0, 0); const D = g.getImageData(0, 0, c.width, c.height).data, at = (x, y) => (y * c.width + x) * 4, o = at(Math.round(cx * S), Math.round((cy - 2) * S));
    const same = (i) => [0, 1, 2, 3].every((j) => Math.abs(D[i + j] - D[o + j]) < 40), reach = (dir) => { for (let d = 2 * S; ; d++) for (let x = -9 * S; x <= 9 * S; x += 2) if (!same(at(Math.round(cx * S) + x, Math.round(cy * S) + dir * d))) return d / S; };
    return [reach(-1), reach(1)];
  }, { svg: v.mark.num || v.mark.svg, w: v.mark.w, cx: v.mark.cx, cy: v.mark.cy })).map(n2);
  v.tab.shape = await p.evaluate(shape, { svg: v.tab.svg, box, h: v.tab.h });
  const uri = (a) => "data:image/svg+xml;base64," + Buffer.from(rd(a.variants.color)).toString("base64");
  const [ix, iy, iw, ih] = v.mark.ink, ms = `<svg height="86" width="${(86 * iw) / ih}" viewBox="${ix} ${iy} ${iw} ${ih}">${v.mark.svg}</svg>`;
  await p.setContent(`<body style="margin:0;background:none;display:flex;flex-direction:column;align-items:center;justify-content:space-between;height:140px;width:300px"><img style="width:300px" src="${uri(hd)}">${ms}</body>`); await p.waitForTimeout(150);
  fs.writeFileSync("/tmp/orn-thumb.png", await p.screenshot({ omitBackground: true }));
  fs.writeFileSync(path.join(out, key + ".json"), JSON.stringify(v));
  const url = await p.evaluate(async (d) => { const im = new Image(); im.src = d; await im.decode(); const c = document.createElement("canvas"); c.width = im.width; c.height = im.height; c.getContext("2d").drawImage(im, 0, 0); return c.toDataURL("image/webp", 0.86); }, "data:image/png;base64," + fs.readFileSync("/tmp/orn-thumb.png").toString("base64"));
  fs.writeFileSync(path.join(out, key + ".webp"), Buffer.from(url.split(",")[1], "base64"));
  console.log(key, v.mark.low, v.mark.open, ((v.mark.open[0] + v.mark.open[1] + 1.544 * v.mark.ink[2] - (v.mark.cy - 0.8 - v.mark.ink[1]) - v.mark.low) * 25 / v.mark.ink[2]).toFixed(1) + "px of 38.6 for the number", JSON.stringify({ mark: [v.mark.w, v.mark.cx, v.mark.cy, v.mark.ink], head: v.head.w, tab: [v.tab.box, v.tab.w, v.tab.h, v.tab.slot] }));
}
await b.close();
