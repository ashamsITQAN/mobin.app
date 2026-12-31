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
// The page's number stands in the ayah's mark, upright and wider (Ahmad, 31 Dec 2026: «مش لازم تنيم العلامة وتمطها، ممكن تضيف العرض
// للعلامة وهي على وضعها»). The points of its paths are moved outward from the middle: the crown (as far as c from the middle) and the
// sides (s wide) keep their shape, and the width is added between them, little by little, so that no line breaks. more: the added half.
const WIDE = { m1441: [13, 6], m1405: [5, 5], m1405c: [5, 5], m1405g: [12, 14], m1414: [3, 9], m1443: [12, 6], m1440: [12, 6], yasin: [13, 6] }, MORE = 19;
function widen({ svg, cx, half, c, s, more }) {   // runs in the page
  const NS = "http://www.w3.org/2000/svg", root = document.querySelector("#m"), g0 = root.firstChild, from = g0.getScreenCTM().inverse(), lo = c, hi = Math.max(c + 4, half - s);
  const add = (t) => { const u = Math.min(1, Math.max(0, (t - lo) / (hi - lo))); return more * u * u * (3 - 2 * u); }, X = (x) => x + Math.sign(x - cx) * add(Math.abs(x - cx)), f = (v) => +v.toFixed(2);
  const abs = (d) => { const T = d.match(/[a-zA-Z]|-?(?:\d+\.?\d*|\.\d+)(?:e[-+]?\d+)?/gi), out = []; let i = 0, op = "", x = 0, y = 0, sx = 0, sy = 0; const n = () => +T[i++];
    while (i < T.length) { if (/[a-z]/i.test(T[i])) op = T[i++]; const R = op === op.toLowerCase(), o = op.toUpperCase(), ax = R ? x : 0, ay = R ? y : 0;
      if (o === "Z") { out.push(["Z"]); x = sx; y = sy; continue; }
      if (o === "M") { x = ax + n(); y = ay + n(); sx = x; sy = y; out.push(["M", x, y]); op = R ? "l" : "L"; continue; }
      let e; if (o === "L") e = [x, y, 0, 0, ax + n(), ay + n()]; else if (o === "H") e = [x, y, 0, 0, ax + n(), y]; else if (o === "V") e = [x, y, 0, 0, x, ay + n()];
      if (e) { const [, , , , a, b] = e; out.push(["C", x + (a - x) / 3, y + (b - y) / 3, x + (2 * (a - x)) / 3, y + (2 * (b - y)) / 3, a, b]); x = a; y = b; continue; }
      if (o === "C") { const v = [n(), n(), n(), n(), n(), n()].map((q, k) => q + (k % 2 ? ay : ax)); out.push(["C", ...v]); x = v[4]; y = v[5]; continue; }
      if (o === "Q") { const v = [n(), n(), n(), n()].map((q, k) => q + (k % 2 ? ay : ax)); out.push(["C", x + (2 * (v[0] - x)) / 3, y + (2 * (v[1] - y)) / 3, v[2] + (2 * (v[0] - v[2])) / 3, v[3] + (2 * (v[1] - v[3])) / 3, v[2], v[3]]); x = v[2]; y = v[3]; continue; }
      if (o === "A") { const [rx, ry, ro, la, sw] = [n(), n(), n(), n(), n()], a = ax + n(), b = ay + n(), q = document.createElementNS(NS, "path"); q.setAttribute("d", `M${x} ${y}A${rx} ${ry} ${ro} ${la} ${sw} ${a} ${b}`); const L = q.getTotalLength(); let px = x, py = y;
        for (let k = 1; k <= 12; k++) { const w = q.getPointAtLength((L * k) / 12); out.push(["C", px + (w.x - px) / 3, py + (w.y - py) / 3, px + (2 * (w.x - px)) / 3, py + (2 * (w.y - py)) / 3, w.x, w.y]); px = w.x; py = w.y; } x = a; y = b; continue; }
      throw new Error("path " + op); }
    return out; };
  let body = "", defs = "", k = 0;
  root.querySelectorAll("use").forEach((u) => { const g = document.createElementNS(NS, "g"), t = root.querySelector(u.getAttribute("href") || u.getAttribute("xlink:href")); for (const n of u.attributes) if (!/href/.test(n.name)) g.setAttribute(n.name, n.value); g.append(t.cloneNode(true)); u.replaceWith(g); });
  root.querySelectorAll("path").forEach((el) => {
    if (el.closest("defs,clipPath,mask")) return;
    const cs = getComputedStyle(el), M = from.multiply(el.getScreenCTM()), z = Math.sqrt(Math.abs(M.a * M.d - M.b * M.c)), P = (x, y) => [M.a * x + M.c * y + M.e, M.b * x + M.d * y + M.f]; if (cs.fill === "none" && cs.stroke === "none") return;
    let d = "", at = null, st = null;
    abs(el.getAttribute("d")).forEach(([o, ...v]) => {
      if (o === "Z") { d += "Z"; at = st; return; } const p = []; for (let i = 0; i < v.length; i += 2) p.push(P(v[i], v[i + 1]));
      if (o === "M") { at = st = p[0]; d += `M${f(X(at[0]))} ${f(at[1])}`; return; }
      let q = [at, ...p]; const N = Math.max(1, Math.min(8, Math.ceil(Math.hypot(q[3][0] - at[0], q[3][1] - at[1]) / 3)));   // cut small, then each piece's points are moved
      for (let i = 0; i < N; i++) { const t = 1 / (N - i), m = (a, b) => [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t], a = m(q[0], q[1]), b = m(q[1], q[2]), e = m(q[2], q[3]), g = m(a, b), h = m(b, e), j = m(g, h); d += `C${[a, g, j].map((w) => f(X(w[0])) + " " + f(w[1])).join(" ")}`; q = [j, h, e, q[3]]; }
      at = p[2]; });
    let fill = cs.fill; const u = /url\("?#([^")]+)"?\)/.exec(fill);
    if (u) { const n = root.querySelector("#" + CSS.escape(u[1])).cloneNode(true), id = "wn-" + u[1].replace(/^.*-/, "") + "-" + k++, own = n.getAttribute("gradientTransform") || ""; n.id = id; n.setAttribute("gradientTransform", `matrix(${[M.a, M.b, M.c, M.d, M.e, M.f].map((v) => +v.toFixed(5)).join(" ")}) ${own}`); defs += n.outerHTML; fill = `url(#${id})`; }
    else if (fill !== "none") fill = "#" + fill.match(/\d+/g).slice(0, 3).map((v) => (+v).toString(16).padStart(2, "0")).join("");
    const sk = cs.stroke === "none" ? "" : ` stroke="#${cs.stroke.match(/\d+/g).slice(0, 3).map((v) => (+v).toString(16).padStart(2, "0")).join("")}" stroke-width="${f(parseFloat(cs.strokeWidth) * z)}" stroke-linecap="${cs.strokeLinecap}" stroke-linejoin="${cs.strokeLinejoin}"`;
    body += `<path fill="${fill}"${cs.fillRule === "evenodd" ? ' fill-rule="evenodd"' : ""}${sk} d="${d}"/>`;
  });
  return (defs ? `<defs>${defs}</defs>` : "") + `<g transform="translate(${more} 0)">${body}</g>`;
}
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
const n2 = (v) => +(+v).toFixed(3);
fs.writeFileSync(path.join(out, "frame.js"), "// quran-assets, qa/frame/frame.js, unchanged. Copyright 2026 Quran.ws, MIT License: https://github.com/quran-ws/quran-assets\n" + fs.readFileSync(path.join(src, "qa/frame/frame.js"), "utf8"));
const F = await import(pathToFileURL(path.join(src, "qa/frame/frame.js")).href.replace(/$/, "")).catch(async () => { fs.copyFileSync(path.join(src, "qa/frame/frame.js"), "/tmp/frame-build.mjs"); return import("/tmp/frame-build.mjs"); });
const { chromium } = createRequire(import.meta.url)("playwright"), b = await chromium.launch(), p = await b.newPage({ viewport: { width: 300, height: 140 }, deviceScaleFactor: 1 });
for (const [key, id] of Object.entries(THEMES)) {
  const mk = get("ayah-markers", id), hd = get("surah-headers", id), mf = get("margin-frames", id), pf = get("page-frames", id);
  if ([mk, hd, mf, pf].some((a) => a && a.license.status !== "confirmed")) throw new Error(id + ": a licence is not confirmed");
  const o = { width: 100 }, tab = F.markup(mf.slices, Object.fromEntries(Object.entries(mf.slices.files).map(([k, f]) => [k, rd(f)])), o), lay = F.layout(mf.slices, o), s = lay.slots[0];
  const box = tab.match(/viewBox="([^"]*)"/)[1];
  const v = { source: id, mark: { w: n2(mk.aspect * 100), cx: n2(mk.slots[0].cx), cy: n2(mk.slots[0].cy), svg: inner(rd(mk.variants.color)) },
    head: { w: n2(hd.aspect * 100), svg: inner(rd(hd.variants.color)) },
    tab: { box, w: n2(lay.box[0]), h: n2(lay.box[1]), slot: [s.x, s.y, s.w, s.h].map(n2), svg: inner(tab) } };
  if (pf) { const { files, grey, printed, ...g } = pf.slices; v.frame = { slices: { ...g, printed, files }, pieces: Object.fromEntries(Object.entries(files).map(([k, f]) => [k, rd(f)])) }; }
  // the drawing of an ayah's mark has a blank margin around it: the box of its ink
  await p.setContent(`<svg id="m" style="width:400px;height:400px" viewBox="0 0 100 100"><g>${v.mark.svg}</g></svg>`);
  v.mark.ink = (await p.evaluate(() => { const s = document.querySelector("#m"), r = s.firstChild.getBoundingClientRect(), o = s.getBoundingClientRect(); return [(r.left - o.left) / 4, (r.top - o.top) / 4, r.width / 4, r.height / 4]; })).map(n2);
  { const [c, s] = WIDE[key], [x, , w] = v.mark.ink, half = Math.max(v.mark.cx - x, x + w - v.mark.cx);
    v.num = { w: n2(v.mark.w + 2 * MORE), svg: await p.evaluate(widen, { cx: v.mark.cx, half, c, s, more: MORE }) }; }
  v.tab.shape = await p.evaluate(shape, { svg: v.tab.svg, box, h: v.tab.h });
  const uri = (a) => "data:image/svg+xml;base64," + Buffer.from(rd(a.variants.color)).toString("base64");
  const [ix, iy, iw, ih] = v.mark.ink, ms = `<svg height="86" width="${(86 * iw) / ih}" viewBox="${ix} ${iy} ${iw} ${ih}">${v.mark.svg}</svg>`;
  await p.setContent(`<body style="margin:0;background:none;display:flex;flex-direction:column;align-items:center;justify-content:space-between;height:140px;width:300px"><img style="width:300px" src="${uri(hd)}">${ms}</body>`); await p.waitForTimeout(150);
  fs.writeFileSync("/tmp/orn-thumb.png", await p.screenshot({ omitBackground: true }));
  fs.writeFileSync(path.join(out, key + ".json"), JSON.stringify(v));
  const url = await p.evaluate(async (d) => { const im = new Image(); im.src = d; await im.decode(); const c = document.createElement("canvas"); c.width = im.width; c.height = im.height; c.getContext("2d").drawImage(im, 0, 0); return c.toDataURL("image/webp", 0.86); }, "data:image/png;base64," + fs.readFileSync("/tmp/orn-thumb.png").toString("base64"));
  fs.writeFileSync(path.join(out, key + ".webp"), Buffer.from(url.split(",")[1], "base64"));
  console.log(key, JSON.stringify({ mark: [v.mark.w, v.mark.cx, v.mark.cy, v.mark.ink], head: v.head.w, tab: [v.tab.box, v.tab.w, v.tab.h, v.tab.slot] }));
}
await b.close();
