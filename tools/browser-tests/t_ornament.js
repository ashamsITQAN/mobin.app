// The surah's header and the page's number in the ayah's own ornament, and the first word of the next page (Ahmad, 30 Dec 2026):
// on a phone, by night, as a book, in the other views, on a tablet, in the settings, and in what is shared (picture and PDF).
// The page of the repository is shown over the live site's data.  node tools/browser-tests/t_ornament.js [folder for pictures] [one case's number]
const { chromium } = require("playwright"), fs = require("fs"), path = require("path"), assert = require("assert");
const out = process.argv[2], html = fs.readFileSync(path.join(__dirname, "../../public/index.html"), "utf8").replace("async function docRange(", "window.TT = { docRange: (...a) => docRange(...a), paintDoc: (...a) => paintDoc(...a), printDoc: (...a) => printDoc(...a) };\nasync function docRange(");
(async () => {
  const b = await chromium.launch();
  const open = async (o = {}) => {
    const size = o.size || { width: 360, height: 740 };
    const c = await b.newContext({ viewport: size, deviceScaleFactor: 2, hasTouch: true, isMobile: true, locale: "ar", serviceWorkers: "block", ignoreHTTPSErrors: true });
    await c.addInitScript((s) => { if (localStorage.getItem("zz")) return; for (const [k, v] of Object.entries({ zz: "1", "iqra-apptour": "99", "iqra-news": "99", "iqra-welcome": "99", newsseen: "99", welcome: "99", ...s })) localStorage.setItem(k, v); }, { "iqra-nextw": o.off ? "0" : "1", "iqra-book": o.book ? "1" : "0", "iqra-theme": o.dark ? "dark" : "light", "iqra-view": o.view || "print", "iqra-mushaf": o.ed || "1439" });
    await c.route(/workers\.dev|google|gsi/, (r) => r.abort());
    await c.route(/^https:\/\/mobin\.app\/(#.*)?$/, (r) => r.fulfill({ contentType: "text/html; charset=utf-8", body: html }));
    const p = await c.newPage(); p.errs = []; p.on("pageerror", (e) => p.errs.push(e.message));
    await p.goto("https://mobin.app/#p" + (o.page || 293), { waitUntil: "domcontentloaded" }); await p.waitForSelector("#spread g.word", { timeout: 40000 }); await p.addStyleTag({ content: "#splash{display:none!important}" }); await p.waitForTimeout(1800);
    p.shot = async (n) => out && p.screenshot({ path: path.join(out, n + ".png") });
    p.look = () => p.evaluate(() => [...document.querySelectorAll("#spread .page[data-page]")].map((pg) => { const r = (q) => { const e = pg.querySelector(q); if (!e) return null; const x = e.getBoundingClientRect(); return [x.left, x.top, x.right, x.bottom].map((v) => +v.toFixed(1)); }; return { n: +pg.dataset.page, page: (() => { const x = pg.getBoundingClientRect(); return [x.left, x.top, x.right, x.bottom]; })(), foot: r(".foot"), num: r(".foot .orn"), next: r(".nextw"), headers: pg.querySelectorAll(".art .bn-orn").length, name: r(".art g.surah-name"), frame: r(".art .bn-orn") }; }));
    return p;
  };
  const right = (a) => { assert(a.num[1] >= a.foot[1] && a.num[3] <= a.foot[3], "the number's frame is inside the foot"); assert(Math.abs((a.num[0] + a.num[2]) / 2 - (a.foot[0] + a.foot[2]) / 2) < 1, "in the middle"); if (a.next) { assert(a.next[2] < a.num[0] - 8, "the word clear of the number"); assert(a.next[0] >= a.page[0] && a.next[1] >= a.foot[1] - 1 && a.next[3] <= a.foot[3] + 1, "the word inside the foot"); } if (a.frame) assert(a.name[0] > a.frame[0] && a.name[2] < a.frame[2] && Math.abs((a.name[1] + a.name[3] - a.frame[1] - a.frame[3]) / 2) < 1.5, "the name in its frame"); };
  const inside = (a) => assert(a.frame[0] >= a.page[0] && a.frame[2] <= a.page[2], "the header inside the page " + JSON.stringify(a));
  const done = (p, n) => { assert.deepStrictEqual(p.errs, [], n); console.log("ok", n); return p.context().close(); };
  const see = (n, o, want) => async () => { const p = await open(o), a = await p.look(); await p.shot(n); a.forEach(right); want(a); await done(p, n); };
  const cases = [
    see("phone", {}, ([a]) => { assert.equal(a.headers, 1); assert(a.next); }),
    see("night-book", { page: 50, dark: true, book: true }, ([a]) => { assert.equal(a.headers, 1); assert(a.next); }),
    see("three", { page: 604, book: true }, ([a]) => { assert.equal(a.headers, 3); assert(!a.next, "nothing follows the last page"); }),
    see("quarter", { page: 81 }, ([a]) => assert(a.next)),
    see("off", { page: 83, off: true }, ([a]) => assert(!a.next)),
    see("tablet", { page: 83, book: true, size: { width: 1180, height: 800 } }, (a) => { assert.equal(a.length, 2); assert(a.every((x) => x.next)); }),
    see("side", { page: 293, size: { width: 780, height: 360 } }, (a) => assert(a.length)),
    see("1405", { page: 599, ed: "1405" }, ([a]) => { assert.equal(a.headers, 2); inside(a); }),
    see("1405-book", { page: 604, ed: "1405", dark: true, book: true }, ([a]) => { assert.equal(a.headers, 3); inside(a); }),
    see("1405-flow", { page: 599, ed: "1405", view: "flow" }, ([a]) => { assert(a.headers); inside(a); }),
    see("flow", { page: 293, view: "flow" }, ([a]) => assert(a.headers)),
    async () => { const p = await open({ page: 293, view: "tafsir" }); await p.evaluate(() => document.querySelectorAll(".tv-surah").forEach((x) => x.scrollIntoView({ block: "center" }))); await p.shot("tafsir"); assert(await p.evaluate(() => !!document.querySelector(".tv-surah .orn"))); await done(p, "tafsir"); },
    async () => { const p = await open({ page: 82, off: true });   // the settings: the option, its picture, and the page behind it
      await p.evaluate(() => { document.querySelector("#set-open").click(); document.querySelector('#set-tabs [data-v="mushaf"]').click(); document.querySelector("#nextw-row").scrollIntoView({ block: "center" }); }); await p.waitForTimeout(900);
      const g = await p.evaluate(() => { const r = (q) => { const x = document.querySelector(q).getBoundingClientRect(); return [x.left, x.top, x.right, x.bottom]; }; return { pic: r("#nextw-pic"), num: r("#nextw-pic .orn"), w: r("#nextw-pic .nextw") }; });
      await p.shot("settings"); assert(g.w[2] < g.num[0] && g.w[0] >= g.pic[0] && g.num[2] <= g.pic[2] && g.w[1] >= g.pic[1] && g.w[3] <= g.pic[3], "the picture " + JSON.stringify(g));
      await p.evaluate(() => document.querySelector("#set-nextw").click()); await p.waitForTimeout(500); assert((await p.look())[0].next, "turned on");
      await p.evaluate(() => document.querySelector("#set-nextw").click()); await p.waitForTimeout(200); assert(!(await p.look())[0].next, "turned off"); await done(p, "settings"); },
    async () => { for (const ed of ["1439", "1405"]) { const p = await open({ page: 293, ed });   // shared: the picture and the PDF
      const png = await p.evaluate(async () => { const d = await TT.docRange(18, 1, 3); window.dd = d; return (await TT.paintDoc(d, 0)).canvases[0].toDataURL(); }); if (out) fs.writeFileSync(path.join(out, "share" + ed + ".png"), Buffer.from(png.split(",")[1], "base64"));
      await p.evaluate(() => { window.print = () => {}; TT.printDoc(window.dd); }); await p.waitForTimeout(600);
      const h = await p.evaluate(() => { const s = document.querySelector("#printdoc .hdr > svg"); return s && [s.querySelectorAll(":scope > path").length, s.querySelectorAll("svg path").length, document.querySelectorAll("#printdoc .bn-orn").length]; });
      assert(h && h[0] === 2 && h[1] > 0 && h[2] === 0, "the header of the PDF " + JSON.stringify(h)); if (out) { await p.pdf({ path: path.join(out, "share" + ed + ".pdf"), format: "A4", printBackground: true }); } await done(p, "share " + ed); } },
  ];
  const q = process.argv[3] ? [cases[+process.argv[3]]] : cases.slice(), fails = []; await Promise.all([1, 2, 3, 4].map(async () => { while (q.length) { const f = q.shift(); try { await f(); } catch (e) { fails.push(e); console.log("FAILED", e.message.slice(0, 400)); } } }));
  await b.close(); process.exit(fails.length ? 1 : 0);
})();
