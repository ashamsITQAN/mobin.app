// The size of every theme's ayah mark, in page units: 20 high on the current pages, where the letters crowded it, and as it was
// (1.08 of the page's own ring) on the 1405 pages (Ahmad, 2 Jan 2027).
// node tools/browser-tests/t_marksize.js [folder for pictures]
const { chromium } = require("playwright"), fs = require("fs"), path = require("path"), assert = require("assert");
const out = process.argv[2], pub = path.join(__dirname, "../../public"), html = fs.readFileSync(pub + "/index.html", "utf8");
const themes = (process.env.THEMES || "m1441 m1405 m1405c m1405g m1414 m1443 m1440 yasin").split(" ");
(async () => {
  const b = await chromium.launch(); let bad = 0;
  await Promise.all([0, 1].map(async (lane) => { for (const theme of themes.filter((_, i) => i % 2 === lane)) {
    const size = {};
    try {
      for (const ed of ["1439", "1405"]) for (const n of [585, 2]) {
        const c = await b.newContext({ viewport: { width: 412, height: 883 }, deviceScaleFactor: 2.625, hasTouch: true, isMobile: true, locale: "ar", serviceWorkers: "block", ignoreHTTPSErrors: true });
        await c.addInitScript((s) => { for (const [k, v] of Object.entries(s)) localStorage.setItem(k, v); }, { "iqra-apptour": "99", "iqra-news": "999", "iqra-welcome": "99", "iqra-ornament": theme, "iqra-mushaf": ed });
        await c.route(/workers\.dev|analytics|accounts\.google|gsi/, (r) => r.abort());
        await c.route(/^https:\/\/mobin\.app\/(\?.*)?(#.*)?$/, (r) => r.fulfill({ contentType: "text/html; charset=utf-8", body: html }));
        const p = await c.newPage(), errs = []; p.on("pageerror", (e) => errs.push(e.message));
        await p.goto("https://mobin.app/#p" + n, { waitUntil: "domcontentloaded" }); await p.addStyleTag({ content: "#splash{display:none!important}" });
        await p.waitForSelector(`#spread .page[data-page="${n}"] .art svg use.ou`, { timeout: 40000 }); await p.waitForTimeout(1200);
        const r = await p.evaluate((n) => { const s = document.querySelector(`#spread .page[data-page="${n}"] .art svg`), u = Math.abs(s.getScreenCTM().d); return [...new Set([...s.querySelectorAll('g.ayah-mark use.ou')].map((x) => (x.getBoundingClientRect().height / u).toFixed(1)))].map(Number).sort((a, b) => a - b); }, n);
        size[ed + "/" + n] = r; assert.deepStrictEqual(errs, []);
        if (out && n === 585) await p.screenshot({ path: `${out}/${theme}-${ed}.png` });
        await c.close();
      }
      const green = theme === "m1405g", near = (a, b) => a.length === b.length && a.every((x, i) => Math.abs(x - b[i]) < 0.11);
      assert(near(size["1439/585"], green ? [16.7] : [20]), JSON.stringify(size)); assert(near(size["1439/2"], green ? [13] : [15.5]), JSON.stringify(size));
      assert(near(size["1405/585"], [19.7, 20, 20.2, 23.2]), JSON.stringify(size)); assert(near(size["1405/2"], [17.8]), JSON.stringify(size)); console.log("ok", theme, JSON.stringify(size));
    } catch (e) { bad++; console.error(theme, e.message, JSON.stringify(size)); }
  } }));
  await b.close(); process.exit(bad ? 1 : 0);
})();
