// The marks beside the page (juz, hizb, quarters, prostration, pause) in the ayah's ornament made taller: which stand where, that
// none covers another or passes the page's head or foot, in both prints; and the strip a phone opens as the page is held aside.
// node tools/browser-tests/t_margin.js [folder for pictures]
const { chromium } = require("playwright"), fs = require("fs"), path = require("path"), assert = require("assert");
const out = process.argv[2], html = fs.readFileSync(path.join(__dirname, "../../public/index.html"), "utf8");
(async () => {
  const b = await chromium.launch();
  const open = async (ed, size, o = {}) => {
    const c = await b.newContext({ viewport: size, deviceScaleFactor: 2, hasTouch: !!o.touch, isMobile: !!o.touch, locale: "ar", serviceWorkers: "block", ignoreHTTPSErrors: true });
    await c.addInitScript((s) => { for (const [k, v] of Object.entries(s)) localStorage.setItem(k, v); }, { "iqra-apptour": "99", "iqra-news": "999", "iqra-welcome": "99", "iqra-mushaf": ed, "iqra-theme": o.dark ? "dark" : "light", "iqra-book": o.book ? "1" : "0", "iqra-wmark": "", ...o.more });
    await c.route(/workers\.dev|analytics|accounts\.google|gsi/, (r) => r.abort());
    await c.route(/^https:\/\/mobin\.app\/(\?.*)?(#.*)?$/, (r) => r.fulfill({ contentType: "text/html; charset=utf-8", body: html }));
    const p = await c.newPage(); p.errs = []; p.on("pageerror", (e) => p.errs.push(e.message));
    p.to = async (n) => { await p.goto(`https://mobin.app/?n=${n}#p${n}`, { waitUntil: "domcontentloaded" }); await p.addStyleTag({ content: "#splash{display:none!important}" });
      await p.waitForSelector(`#spread .page[data-page="${n}"] g.word`, { timeout: 30000 }); await p.evaluate(() => document.fonts.ready); await p.waitForTimeout(1200); };
    p.marks = (n) => p.evaluate((n) => { const g = document.querySelector(`#spread .page[data-page="${n}"]`), q = g.getBoundingClientRect(); return [...g.querySelectorAll(".mtab")].map((t) => { const r = t.getBoundingClientRect(); return { t: [...t.querySelectorAll("b,small")].map((x) => x.textContent).join(" "), top: r.top - q.top, end: q.bottom - r.bottom, w: r.width, h: r.height, wide: Math.max(...[...t.querySelectorAll("b,small")].map((x) => x.getBoundingClientRect().width)) / (r.width || 1) }; }); }, n);
    p.shot = (n) => out && p.screenshot({ path: `${out}/${n}.png` });
    return p;
  };
  const right = (l, want, n) => { assert.deepStrictEqual(l.map((x) => x.t), want, n); l.forEach((x, i) => { if (!x.h) return; assert(x.top > -1 && x.end > -1, n + ": inside the page"); assert(Math.abs(x.h / x.w - 1.63) < .03, n + ": its shape"); assert(x.wide < .72, n + ": the writing inside " + x.wide); if (i) assert(x.top >= l[i - 1].top + l[i - 1].h + 4, n + ": apart"); }); };
  const done = (p, n) => { assert.deepStrictEqual(p.errs, [], n); console.log("ok", n); return p.context().close(); };
  const wide = { width: 1366, height: 820 };
  const cases = [
    ...["1439", "1405"].map((ed) => async () => {
      const p = await open(ed, wide);
      for (const [n, w] of [[22, ["الجزء ٢"]], [293, ["سجدة", "سكتة"]], [567, ["سكتة جائزة"]], [62, ["الجزء ٤"]]]) { await p.to(n); right(await p.marks(n), w, ed + " " + n); await p.shot(ed + "-" + n); }
      await done(p, ed + " wide");
    }),
    ...[[176, 251, 272, 309, 334], [341, 365, 379, 416, 454], [480, 528, 589, 597, 598]].map((pages) => async () => {   // the fifteen prostrations in the 1405 print
      const p = await open("1405", wide); let seen = 0;
      for (const n of pages) { await p.to(n); const l = await p.marks(n); seen += l.filter((x) => x.t === "سجدة").length; right(l, l.map((x) => x.t), "1405 " + n); }
      assert.equal(seen, pages.includes(597) ? 4 : 5, "prostrations " + pages); await done(p, "1405 prostrations " + pages);
    }),
    async () => { const p = await open("1439", { width: 1000, height: 600 }, { touch: true, book: true }); await p.to(22); right(await p.marks(22), ["الجزء ٢"], "small tablet"); await p.shot("tablet"); await done(p, "small tablet"); },
    ...["1439", "1405", "slide"].map((ed) => async () => {   // ("slide": the book look with its pages sliding, in a theme with its border)
      const p = await open(ed === "slide" ? "1439" : ed, { width: 390, height: 844 }, { touch: true, dark: ed !== "slide", book: ed === "slide", more: ed === "slide" ? { "iqra-bookturn": "slide", "iqra-ornament": "m1443", "iqra-ornframe-m1443": "1" } : {} }); await p.to(293); const s = await p.context().newCDPSession(p), at = (x) => [{ x, y: 420 }];
      await s.send("Input.dispatchTouchEvent", { type: "touchStart", touchPoints: at(250) }); for (let i = 1; i <= 6; i++) { await s.send("Input.dispatchTouchEvent", { type: "touchMove", touchPoints: at(250 - i * 20) }); await p.waitForTimeout(30); }
      await p.waitForTimeout(200); const l = await p.evaluate(() => [...document.querySelectorAll(".mtab:not(.gap)")].map((t) => { const r = t.getBoundingClientRect(); return [t.querySelector("b").textContent, r.left, r.right, r.height]; }).filter((x) => x[2] > 0 && x[1] < innerWidth)); await p.shot("phone-" + ed);
      assert.equal(await p.evaluate(() => [...document.querySelectorAll(".mtab")].filter((t) => { const r = t.getBoundingClientRect(); return r.width > 0 && r.left < innerWidth && r.right > 0; }).length), 2, "each once"); assert.deepStrictEqual(l.map((x) => x[0]), ["سجدة", "سكتة"]); l.forEach((x) => assert(x[1] > 250 && x[2] <= 391 && (ed === "slide" || Math.round(x[3]) === 82), "in the strip " + x)); await s.send("Input.dispatchTouchEvent", { type: "touchEnd", touchPoints: [] }); await done(p, "phone " + ed);
    }),
  ];
  const bad = (await Promise.allSettled(cases.map((f) => f()))).filter((r) => r.status === "rejected"); bad.forEach((r) => console.error(r.reason));
  await b.close(); process.exit(bad.length ? 1 : 0);
})();
