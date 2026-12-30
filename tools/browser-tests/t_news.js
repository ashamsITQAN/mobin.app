// «جديد التطبيق»: the last seven things and «المزيد»; the window at the opening tells of new features only (Ahmad, 30 Dec 2026).
// node tools/browser-tests/t_news.js [folder for pictures]
const { chromium } = require("playwright"), fs = require("fs"), path = require("path"), assert = require("assert");
const out = process.argv[2], html = fs.readFileSync(path.join(__dirname, "../../public/index.html"), "utf8").replace("let newsList = [], newsAt = 0;", "let newsList = [], newsAt = 0; window.TT = { NEWS };");
(async () => {
  const b = await chromium.launch();
  const open = async (seen, q = "?tour") => {
    const c = await b.newContext({ viewport: { width: 360, height: 740 }, deviceScaleFactor: 2, hasTouch: true, isMobile: true, locale: "ar", serviceWorkers: "block", ignoreHTTPSErrors: true });
    await c.setDefaultTimeout(8000); await c.addInitScript((n) => { if (localStorage.getItem("zz")) return; for (const [k, v] of Object.entries({ zz: "1", "iqra-apptour": "99", "iqra-news": n, "iqra-welcome": "1", "iqra-page": "3" })) localStorage.setItem(k, v); }, String(seen));
    await c.route(/workers\.dev|google|gsi/, (r) => r.abort());
    await c.route(/^https:\/\/mobin\.app\/(\?.*)?(#.*)?$/, (r) => r.fulfill({ contentType: "text/html; charset=utf-8", body: html }));
    const p = await c.newPage(); p.errs = []; p.on("pageerror", (e) => p.errs.push(e.message));
    await p.goto("https://mobin.app/" + q + "#p3", { waitUntil: "domcontentloaded" }); await p.waitForSelector("#spread g.word", { timeout: 40000 }); await p.waitForTimeout(3500);
    return p;
  };
  const shown = (p) => p.evaluate(() => document.querySelector("#news").classList.contains("open"));
  const kept = (p) => p.evaluate(() => [localStorage["iqra-news"], String(TT.NEWS[0].n)]);
  const cases = [
    async () => { const p = await open(67), want = await p.evaluate(() => TT.NEWS.filter((x) => x.n > 67).flatMap((x) => x.items).filter((i) => i[2] !== 0).map((i) => i[0])), got = []; assert(await shown(p)); if (out) await p.screenshot({ path: out + "/glimpse.png" });
      for (;;) { got.push(await p.textContent("#news-body b")); const last = (await p.textContent("#news-ok")) === "تم"; await p.click("#news-ok"); if (last) break; } assert.deepStrictEqual(got, want); assert(!(await shown(p))); const k = await kept(p); assert.equal(k[0], k[1]); assert.deepStrictEqual(p.errs, []); console.log("ok features only:", got.join("، ")); },
    async () => { const p = await open(67, ""); await p.evaluate(() => { document.querySelector("#set-open").click(); document.querySelector('#set-tabs [data-v="news"]').click(); }); await p.waitForTimeout(500);
      const n = () => p.locator("#news-all .news-one").count(), total = await p.evaluate(() => TT.NEWS.flatMap((x) => x.items).length); assert.equal(await n(), 7); if (out) { await p.locator("#news-more").scrollIntoViewIfNeeded(); await p.screenshot({ path: out + "/list.png" }); }
      let c = 0; while (await p.locator("#news-more").isVisible()) { await p.click("#news-more"); c++; assert.equal(await n(), Math.min(total, 7 + 20 * c)); } assert.equal(await n(), total);
      await p.evaluate(() => { document.querySelector('#set-tabs [data-v="look"]').click(); document.querySelector('#set-tabs [data-v="news"]').click(); }); assert.equal(await n(), 7); assert.deepStrictEqual(p.errs, []); console.log("ok list", total); },
    async () => { const p = await open(1e6); assert(!(await shown(p))); console.log("ok nothing new"); },
    async () => { const q = html.replace("const NEWS = [", 'const NEWS = [\n  { n: 1000, d: "x", items: [["إصلاح", "وصف", 0]] },'); const c = await b.newContext({ serviceWorkers: "block", ignoreHTTPSErrors: true }); await c.addInitScript(() => { for (const [k, v] of Object.entries({ "iqra-apptour": "99", "iqra-news": localStorage["iqra-news"] || "999", "iqra-welcome": "1", "iqra-page": "3" })) localStorage.setItem(k, v); }); await c.route(/workers\.dev|google|gsi/, (r) => r.abort()); await c.route(/^https:\/\/mobin\.app\/(\?.*)?(#.*)?$/, (r) => r.fulfill({ contentType: "text/html; charset=utf-8", body: q })); const g = await c.newPage(); await g.goto("https://mobin.app/?tour#p3"); await g.waitForSelector("#spread g.word", { timeout: 40000 }); await g.waitForTimeout(3500); assert(!(await shown(g))); assert.equal(await g.evaluate(() => localStorage["iqra-news"]), "1000"); console.log("ok a mended fault alone opens nothing"); },
  ];
  const r = await Promise.allSettled(cases.map((f) => f())); r.forEach((x) => x.status === "rejected" && console.log("FAILED", x.reason.message.slice(0, 500)));
  await b.close(); process.exit(r.some((x) => x.status === "rejected") ? 1 : 0);
})();
