// A phone's page in its theme's border, into full screen and out: the border and the writing's place keep their measure, the border
// is there at every step, and the writing stays inside it. node tools/browser-tests/t_border.js [folder for pictures]
const { chromium } = require("playwright"), fs = require("fs"), path = require("path"), assert = require("assert");
const out = process.argv[2], pub = path.join(__dirname, "../../public"), html = fs.readFileSync(pub + "/index.html", "utf8");
(async () => {
  const b = await chromium.launch(); let bad = 0;
  for (const theme of ["m1441", "m1405", "m1405g", "m1414", "m1443", "m1440", "yasin"]) {
    const c = await b.newContext({ viewport: { width: 402, height: 780 }, deviceScaleFactor: 2, hasTouch: true, isMobile: true, locale: "ar", serviceWorkers: "block", ignoreHTTPSErrors: true });
    await c.addInitScript((s) => { for (const [k, v] of Object.entries(s)) localStorage.setItem(k, v); }, { "iqra-apptour": "99", "iqra-news": "999", "iqra-welcome": "99", "iqra-ornament": theme, ["iqra-ornframe-" + theme]: "1" });
    await c.route(/workers\.dev|analytics|accounts\.google|gsi/, (r) => r.abort());
    await c.route(/^https:\/\/mobin\.app\/(\?.*)?(#.*)?$/, (r) => r.fulfill({ contentType: "text/html; charset=utf-8", body: html }));
    const p = await c.newPage(), errs = []; p.on("pageerror", (e) => errs.push(e.message));
    try {
      await p.goto("https://mobin.app/#p12", { waitUntil: "domcontentloaded" }); await p.addStyleTag({ content: "#splash{display:none!important}" });
      await p.waitForSelector('#spread .page[data-page="12"] .art.framed svg g.word', { timeout: 30000 }); await p.waitForTimeout(1500);
      const look = () => p.evaluate(() => { const a = document.querySelector('#spread .page[data-page="12"] .art'), s = getComputedStyle(a), r = a.getBoundingClientRect(), w = [...a.querySelectorAll("svg g.word")].map((x) => x.getBoundingClientRect());
        return { x: s.getPropertyValue("--fx"), y: s.getPropertyValue("--fy"), wide: a.clientWidth, high: a.clientHeight, there: s.getPropertyValue("--orn-frame").startsWith("url"), inside: Math.min(...w.map((q) => q.left - r.left), ...w.map((q) => r.right - q.right), ...w.map((q) => q.top - r.top), ...w.map((q) => r.bottom - q.bottom)) }; });
      const was = await look(); assert(was.there && was.inside > 0, "at first " + JSON.stringify(was)); if (out) await p.screenshot({ path: `${out}/${theme}-bar.png` });
      for (const on of [true, false]) {
        await p.evaluate(() => document.querySelector("#full-open").click()); await p.waitForTimeout(60);
        for (const wait of [0, 600]) { await p.waitForTimeout(wait); const now = await look(); if (process.env.SAY) console.log(theme, on, wait, was.inside.toFixed(2), now.inside.toFixed(2), was.high, now.high); assert(now.there, "the border is there"); assert.deepStrictEqual([now.x, now.y, now.wide], [was.x, was.y, was.wide]); assert(now.inside > -1, "inside " + now.inside); assert(on ? now.high > was.high + 20 : Math.abs(now.high - was.high) < 2); }
        if (out && on) await p.screenshot({ path: `${out}/${theme}-full.png` });
      }
      assert.deepStrictEqual(errs, []); console.log("ok", theme);
    } catch (e) { bad++; console.error(theme, e.message); }
    await c.close();
  }
  await b.close(); process.exit(bad ? 1 : 0);
})();
