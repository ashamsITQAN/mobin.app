// The colour given to the phone's clock and buttons (meta theme-color) is the colour at the screen's top edge, in every state.
// node tools/browser-tests/t_edge.js [folder for pictures]
const { chromium } = require("playwright"), fs = require("fs"), path = require("path"), assert = require("assert");
const html = fs.readFileSync(path.join(__dirname, "../../public/index.html"), "utf8");
// Chrome paints Android's own buttons with the manifest's theme_color, one colour day and night; without it they follow the phone's light or dark mode.
assert(!("theme_color" in JSON.parse(fs.readFileSync(path.join(__dirname, "../../public/manifest.webmanifest"), "utf8"))));
(async () => {
  const b = await chromium.launch();
  await Promise.all([[0, 0, "top"], [1, 0, "top"], [0, 1, "top"], [1, 1, "top"], [0, 0, "foot"], [1, 1, "foot"]].map(async ([book, dark, at]) => {
    const c = await b.newContext({ viewport: { width: 360, height: 740 }, deviceScaleFactor: 1, hasTouch: true, isMobile: true, locale: "ar", serviceWorkers: "block", ignoreHTTPSErrors: true }), errs = [];
    await c.addInitScript((s) => { for (const [k, v] of Object.entries(s)) localStorage.setItem(k, v); }, { "iqra-apptour": "99", "iqra-news": "999", "iqra-welcome": "99", "iqra-bar-at": at, "iqra-book": book ? "1" : "0", "iqra-theme": dark ? "dark" : "light" });
    await c.route(/workers\.dev|google|gsi/, (r) => r.abort());
    await c.route(/^https:\/\/mobin\.app\/(#.*)?$/, (r) => r.fulfill({ contentType: "text/html; charset=utf-8", body: html }));
    const p = await c.newPage(); p.on("pageerror", (e) => errs.push(e.message));
    await p.goto("https://mobin.app/#p598", { waitUntil: "domcontentloaded" });
    const meta = () => p.evaluate(() => document.querySelector('meta[name="theme-color"]').content);
    assert.equal(await meta(), "#f6e3c4", "the opening screen");
    await p.waitForSelector("#spread g.word", { timeout: 60000 }); await p.waitForFunction(() => { const s = document.getElementById("splash"); return !s || s.classList.contains("out"); }, null, { timeout: 30000 }); await p.waitForTimeout(1500);
    const edge = async (n) => {   // the picture's own pixel at the top left corner, against the colour given to the phone
      const shot = (await p.screenshot(process.argv[2] ? { path: `${process.argv[2]}/${n}.png` } : {})).toString("base64");
      const px = await p.evaluate(async (d) => { const i = new Image(); i.src = "data:image/png;base64," + d; await i.decode(); const k = document.createElement("canvas"); k.width = i.width; k.height = i.height; const x = k.getContext("2d"); x.drawImage(i, 0, 0); return [[2, 1], [2, i.height - 1]].map(([a, b]) => [...x.getImageData(a, b, 1, 1).data].slice(0, 3)); }, shot);
      const m = await meta(); console.log(n, m, "top", px[0], "foot", px[1], await p.evaluate(() => document.body.className)); assert.deepStrictEqual(m.match(/\d+/g).slice(0, 3).map(Number), px[0], n);
    };
    const n = `${book ? "book" : "plain"}-${dark ? "dark" : "light"}-${at}`;
    await edge(n); await p.evaluate(() => document.getElementById("full-open").click()); await p.waitForTimeout(500); await edge(n + "-full");
    if (!dark) { await p.evaluate(() => document.getElementById("theme-go").click()); await p.waitForTimeout(400); await edge(n + "-full-then-dark"); }
    assert.deepStrictEqual(errs, []); await c.close();
  }));
  await b.close(); console.log("ok");
})().catch((e) => { console.error(e); process.exit(1); });
