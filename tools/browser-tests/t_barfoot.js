// The bar at the foot of an upright phone (Ahmad, 30 Dec 2026): where it stands, the page above it, the swipes the other way
// round, the player over it, and the same phone held sideways. The page of the repository is shown over the live site's data.
// node tools/browser-tests/t_barfoot.js [folder for pictures]
const { chromium } = require("playwright"), fs = require("fs"), path = require("path"), assert = require("assert");
const out = process.argv[2], html = fs.readFileSync(path.join(__dirname, "../../public/index.html"), "utf8");
(async () => {
  const b = await chromium.launch();
  const open = async (o = {}) => {
    const size = o.size || { width: 360, height: 772 };
    const c = await b.newContext({ viewport: size, deviceScaleFactor: 1, hasTouch: true, isMobile: true, locale: "ar", serviceWorkers: "block", ignoreHTTPSErrors: true });
    await c.addInitScript((s) => { if (localStorage.getItem("zz")) return; for (const [k, v] of Object.entries({ zz: "1", "iqra-apptour": "99", "iqra-news": "99", "iqra-welcome": "99", newsseen: "99", welcome: "99", ...s })) localStorage.setItem(k, v); }, { "iqra-bar-at": o.at || "foot", "iqra-book": o.book ? "1" : "0", "iqra-theme": o.theme || "light", "iqra-view": o.view || "print" });
    await c.route(/workers\.dev|google|gsi/, (r) => r.abort());
    await c.route(/^https:\/\/mobin\.app\/(#.*)?$/, (r) => r.fulfill({ contentType: "text/html; charset=utf-8", body: html }));
    const p = await c.newPage(), s = await c.newCDPSession(p); p.errs = []; p.on("pageerror", (e) => p.errs.push(e.message));
    await s.send("Emulation.setSafeAreaInsetsOverride", { insets: { top: 28, bottom: o.inset ?? 48 } });
    await p.goto("https://mobin.app/#p82", { waitUntil: "domcontentloaded" }); await p.waitForSelector("#spread g.word", { timeout: 60000 }); await p.waitForTimeout(4500);
    p.swipe = async (from, to) => { const x = size.width / 2, at = (y) => [{ x, y }]; await s.send("Input.dispatchTouchEvent", { type: "touchStart", touchPoints: at(from) }); for (let i = 1; i <= 5; i++) await s.send("Input.dispatchTouchEvent", { type: "touchMove", touchPoints: at(from + (to - from) * i / 5) }); await s.send("Input.dispatchTouchEvent", { type: "touchEnd", touchPoints: [] }); await p.waitForTimeout(700); };
    p.at = () => p.evaluate(() => { const r = (q) => { const e = document.querySelector(q); if (!e || !e.getClientRects().length) return null; const x = e.getBoundingClientRect(); return [x.left, x.top, x.right, x.bottom].map((v) => Math.round(v * 10) / 10); }; return { bar: r("body>.bar"), page: r("#spread .page"), foot: r("#spread .foot"), head: r("#spread .head"), player: r("#player"), dock: r("#find-open"), full: document.body.classList.contains("full"), tool: r("#set-open"), over: document.documentElement.scrollWidth - innerWidth }; });
    p.shot = async (n) => out && p.screenshot({ path: path.join(out, n + ".png") });
    return p;
  };
  const done = (p, n) => { assert.deepStrictEqual(p.errs, [], n); console.log("ok", n); return p.context().close(); };
  const cases = [
    ...[false, true].map((book) => async () => {
      const n = book ? "book" : "plain", p = await open({ book }); let a = await p.at(); await p.shot(n);
      assert.equal(a.bar[3], 772); assert(a.tool[3] <= 772 - 48, "the tools stand over the phone's buttons"); assert(a.page[1] >= 28 && a.page[1] <= 32); assert(a.page[3] <= a.bar[1]); assert.equal(a.over, 0);
      await p.swipe(560, 300); assert(!(await p.at()).full, "up does nothing with the bar there");
      await p.swipe(300, 560); a = await p.at(); await p.shot(n + "-full"); assert(a.full && !a.bar, "down: full screen"); assert(a.page[3] <= 772 - 48 + 1 && a.page[3] > 715);
      await p.swipe(300, 560); assert((await p.at()).full, "down does nothing in full screen");
      await p.swipe(560, 300); a = await p.at(); assert(!a.full && a.bar[3] === 772, "up: the bar is back");
      await p.touchscreen.tap(180, 40 + 12); await p.waitForTimeout(500);
      await p.evaluate(() => { document.querySelector("#player").hidden = false; dispatchEvent(new Event("resize")); }); await p.waitForTimeout(700); a = await p.at(); await p.shot(n + "-player");
      assert(a.player[3] <= a.bar[1] && a.page[3] <= a.player[1], "page, player, bar");
      await done(p, n);
    }),
    async () => { const p = await open(); await p.touchscreen.tap(180, 400); await p.waitForTimeout(700); const a = await p.at(); await p.shot("search"); assert(a.dock && a.dock[3] <= a.bar[1], "the floating search is over the bar"); await done(p, "search"); },
    async () => { const p = await open({ at: "top" }); let a = await p.at(); assert.equal(a.bar[1], 28); await p.swipe(560, 300); assert((await p.at()).full, "top: up enters"); await p.swipe(300, 560); assert(!(await p.at()).full, "top: down leaves");
      // chosen in the settings
      await p.evaluate(() => { document.querySelector("#set-open").click(); document.querySelector('#set-tabs [data-v="look"]').click(); document.querySelector("#bar-in").click(); }); await p.waitForTimeout(500); await p.shot("settings-top");
      await p.tap('#seg-barat [data-v="foot"]'); await p.waitForTimeout(600); await p.shot("settings-foot"); a = await p.at(); assert.equal(a.bar[3], 772); assert.equal(a.over, 0);
      assert.equal(await p.getAttribute('#seg-barat [data-v="foot"]', "aria-pressed"), "true"); assert.match(await p.textContent("#tb-in"), /أسفل/); assert.match(await p.textContent("#tb-out"), /أعلى/);
      await p.tap("#tb-reset"); await p.waitForTimeout(500); assert.equal((await p.at()).bar[1], 28); await done(p, "settings"); },
    async () => { const p = await open({ size: { width: 772, height: 360 }, inset: 20 }); const a = await p.at(); assert.equal(a.bar[1], 28, "sideways: at the top"); await done(p, "sideways"); },
    async () => { const p = await open({ view: "tafsir" }); let a = await p.at(); await p.shot("tafsir"); assert.equal(a.bar[3], 772); assert(await p.evaluate(() => { const s = document.querySelector("#stage"); return s.getBoundingClientRect().bottom <= document.querySelector("body>.bar").getBoundingClientRect().top + .5; })); await done(p, "tafsir"); },
    async () => { const p = await open({ size: { width: 320, height: 568 }, inset: 0, theme: "dark", book: true }); const a = await p.at(); await p.shot("small-dark"); assert.equal(a.bar[3], 568); assert(a.page[3] <= a.bar[1]); assert.equal(a.over, 0); await done(p, "small"); },
  ];
  const r = await Promise.allSettled(cases.map((f) => f())); await b.close();
  const bad = r.filter((x) => x.status === "rejected"); bad.forEach((x) => console.log("FAILED", x.reason.message)); process.exit(bad.length ? 1 : 0);
})();
