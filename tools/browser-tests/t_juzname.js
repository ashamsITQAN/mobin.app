// The juz's drawn name at the head of the page: there on every size of screen, on the page, clear of the surah's name and the bookmark,
// and the written «الجزء» in its place where the drawing cannot be fetched. Usage: node tools/browser-tests/t_juzname.js
const { chromium } = require("playwright"), fs = require("fs"), path = require("path"), assert = require("assert");
const pub = path.join(__dirname, "../../public/"), html = fs.readFileSync(pub + "index.html", "utf8");
const SIZES = [[320, 640], [390, 844], [800, 1280], [844, 390], [1000, 600], [1500, 900]], PAGES = [2, 342, 415, 490, 515, 542, 549, 554, 582];
(async () => {
  const b = await chromium.launch(); let bad = 0;
  await Promise.all([...SIZES.map((s) => [s, 0]), [[390, 844], 1]].map(async ([[width, height], gone]) => {
    const name = `${width}x${height}${gone ? " no drawing" : ""}`;
    try {
      const c = await b.newContext({ viewport: { width, height }, serviceWorkers: "block", locale: "ar" });
      await c.addInitScript(() => { for (const [k, v] of [["iqra-apptour", "99"], ["iqra-news", "999"], ["iqra-welcome", "1"], ["iqra-view", "print"]]) localStorage.setItem(k, v); });
      await c.route(/workers\.dev|google|gsi/, (r) => r.abort());
      await c.route(/^https:\/\/mobin\.app\/(#.*)?$/, (r) => r.fulfill({ contentType: "text/html; charset=utf-8", body: html }));
      await c.route(/^https:\/\/mobin\.app\/juz-names\//, (r) => (gone ? r.fulfill({ status: 404, body: "" }) : r.fulfill({ contentType: "image/svg+xml", body: fs.readFileSync(path.join(pub, new URL(r.request().url()).pathname)) })));
      const p = await c.newPage(); await p.goto("https://mobin.app/#p2", { waitUntil: "domcontentloaded" });
      for (const n of gone ? [2] : PAGES) {
        if (n !== 2) { await p.goto("about:blank"); await p.goto("https://mobin.app/#p" + n, { waitUntil: "domcontentloaded" }); }
        await p.waitForFunction(([n, gone]) => { const pg = document.querySelector(`#spread .page[data-page="${n}"]`); return pg && pg.querySelector(".art svg") && pg.querySelector(".head button.drawn") && (gone ? !pg.querySelector(".juz.wait") : pg.querySelector(".juz.drawn")); }, [n, gone], { timeout: 30000 });
        const x = await p.evaluate((n) => { const pg = document.querySelector(`#spread .page[data-page="${n}"]`), R = (e) => { const r = e.getBoundingClientRect(); return [r.left, r.right, r.height]; }; return { pg: R(pg), at: [".head .juz", ".head button[data-surah]", ".head .pmark"].map((q) => R(pg.querySelector(q))), said: pg.querySelector(".juz").getAttribute("aria-label"), text: pg.querySelector(".juz").textContent }; }, n);
        const o = x.at.slice().sort((a, b) => a[0] - b[0]);
        assert(o[0][0] >= x.pg[0] - 1 && o[2][1] <= x.pg[1] + 1, `page ${n}: on the page ${JSON.stringify(x)}`);
        assert(o[0][1] <= o[1][0] + 2 && o[1][1] <= o[2][0] + 2, `page ${n}: apart ${JSON.stringify(x)}`);
        assert(/^الجزء [٠-٩]+$/.test(x.said)); if (gone) assert.equal(x.text, x.said);
      }
      console.log("ok", name); await c.close();
    } catch (e) { bad = 1; console.log("FAILED", name, e.message.slice(0, 400)); }
  }));
  await b.close(); process.exit(bad);
})();
