// The head and the foot of a page keep their share of it on a small tablet (Ahmad, 30 Dec 2026, a Huawei tablet of 1000 by
// 600), and stay as they were on a large screen and on a phone. The repository's page is shown over the live site's data.
// node tools/browser-tests/t_tablet_fit.js [folder for pictures]
const { chromium } = require("playwright"), fs = require("fs"), path = require("path"), assert = require("assert");
const out = process.argv[2], html = fs.readFileSync(path.join(__dirname, "../../public/index.html"), "utf8");
(async () => {
  const b = await chromium.launch();
  const run = async (name, o, check) => {
    const c = await b.newContext({ viewport: { width: o.w, height: o.h }, screen: { width: o.w, height: o.sh || o.h }, hasTouch: !!o.touch, isMobile: !!o.touch, locale: "ar", serviceWorkers: "block", ignoreHTTPSErrors: true });
    await c.addInitScript((s) => { for (const [k, v] of Object.entries(s)) localStorage.setItem(k, v); }, { "iqra-apptour": "99", "iqra-news": "99", "iqra-welcome": "99", "iqra-book": "1", "iqra-nextw": "1", "iqra-theme": "light", "iqra-view": o.view || "print" });
    await c.route(/workers\.dev|google|gsi/, (r) => r.abort());
    await c.route(/^https:\/\/mobin\.app\/(#.*)?$/, (r) => r.fulfill({ contentType: "text/html; charset=utf-8", body: html }));
    const p = await c.newPage(), errs = []; p.on("pageerror", (e) => errs.push(e.message));
    await p.goto(`https://mobin.app/#p${o.p || 31}`, { waitUntil: "domcontentloaded" }); await p.waitForSelector("#spread .page .head", { timeout: 60000 }); await p.waitForTimeout(4000);
    const at = () => p.evaluate(() => { const st = document.querySelector("#stage"); return { n: document.querySelector("#spread .page").dataset.page, over: st.scrollHeight - st.clientHeight, pages: [...document.querySelectorAll("#spread .page:not(.blank)")].map((g) => { const q = (s) => { const e = g.querySelector(s); return e ? e.getBoundingClientRect() : null; }, G = g.getBoundingClientRect(), H = q(".head"), F = q(".foot"), kids = [...g.querySelectorAll(".head>*,.head .hj>*,.foot>*")].map((e) => e.getBoundingClientRect());
      return { h: G.height, w: G.width, head: H.height, foot: F.height, share: (H.height + F.height) / G.height, inside: kids.every((r) => r.top >= G.top - .5 && r.bottom <= G.bottom + .5), apart: (() => { const [a, b] = [...g.querySelectorAll(".head>*")].map((e) => e.getBoundingClientRect()); return a.left >= b.right || b.left >= a.right; })(), num: parseFloat(getComputedStyle(g.querySelector(".foot b")).fontSize) }; }) }; });
    let a = await at(); if (out) await p.screenshot({ path: path.join(out, name + ".png") });
    for (const g of a.pages) { assert(g.inside, "head and foot hold what is in them"); assert(g.apart, "surah and juz apart"); assert(g.num >= 12); }
    check(a);
    if (o.turn) { await p.keyboard.press("ArrowLeft"); await p.waitForTimeout(2500); const t = await at(); assert.notEqual(t.n, a.n, "turned"); assert.equal(t.pages[0].head, a.pages[0].head); assert.equal(t.over, 0); }
    assert.deepStrictEqual(errs, []); await c.close(); console.log("ok", name);
  };
  const small = (a) => { assert.equal(a.pages.length, 2); assert.equal(a.over, 0); a.pages.forEach((g) => assert(g.share < 0.13, "share " + g.share)); };
  const cases = [
    ["tablet", { w: 1000, h: 577, sh: 600, touch: 1, turn: 1 }, small],
    ["tablet-opening", { w: 1000, h: 577, sh: 600, touch: 1, p: 1 }, small],
    ["tablet-banner", { w: 1000, h: 577, sh: 600, touch: 1, p: 603 }, small],
    ["tablet-large", { w: 1280, h: 777, sh: 800, touch: 1 }, small],
    ["computer", { w: 1920, h: 1000, turn: 1 }, (a) => { assert.equal(a.over, 0); a.pages.forEach((g) => assert.deepEqual([g.head, g.foot], [57, 38])); }],
    ["phone", { w: 390, h: 844, touch: 1 }, (a) => assert.deepEqual([a.pages[0].head, a.pages[0].foot], [35, 30])],
    ["phone-tafsir", { w: 390, h: 844, touch: 1, view: "tafsir" }, (a) => assert.deepEqual([a.pages[0].head, a.pages[0].foot], [57, 38])],
  ];
  const r = await Promise.allSettled(cases.map((x) => run(...x))); await b.close();
  const bad = r.filter((x) => x.status === "rejected"); r.forEach((x, i) => x.reason && console.log("FAILED", cases[i][0], x.reason.message)); process.exit(bad.length ? 1 : 0);
})();
