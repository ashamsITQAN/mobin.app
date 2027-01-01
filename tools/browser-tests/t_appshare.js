// «شارك التطبيق»: opened from the settings and from the logo's window; what is shared, copied and saved.
// node tools/browser-tests/t_appshare.js [folder for pictures]
const { chromium } = require("playwright"), fs = require("fs"), path = require("path"), assert = require("assert");
const out = process.argv[2], pub = path.join(__dirname, "../../public"), html = fs.readFileSync(path.join(pub, "index.html"), "utf8");
(async () => {
  const b = await chromium.launch();
  const open = async (o) => {
    const c = await b.newContext({ locale: "ar", serviceWorkers: "block", ignoreHTTPSErrors: true, ...o });
    await c.addInitScript(() => { for (const [k, v] of Object.entries({ "iqra-apptour": "99", "iqra-news": "1000000", "iqra-welcome": "1", "iqra-page": "3" })) localStorage.setItem(k, v);
      window.sent = []; navigator.canShare = () => true; navigator.share = async (d) => { window.sent.push({ text: d.text, files: (d.files || []).map((f) => [f.name, f.type, f.size]) }); }; navigator.clipboard.writeText = async (t) => { window.copied = t; }; });
    await c.route(/workers\.dev|google\.com|gsi|apple/, (r) => r.abort());
    await c.route(/mobin\.app\/share-card\.jpg/, (r) => r.fulfill({ contentType: "image/jpeg", body: fs.readFileSync(path.join(pub, "share-card.jpg")) }));
    await c.route(/^https:\/\/mobin\.app\/(\?.*)?(#.*)?$/, (r) => r.fulfill({ contentType: "text/html; charset=utf-8", body: html }));
    const p = await c.newPage(); p.errs = []; p.on("pageerror", (e) => p.errs.push(e.message));
    await p.goto("https://mobin.app/#p3", { waitUntil: "domcontentloaded" }); await p.waitForSelector("#spread g.word", { timeout: 40000 }); await p.waitForSelector("#splash", { state: "detached", timeout: 15000 });
    return p;
  };
  const shot = async (p, n) => { if (out) await p.screenshot({ path: path.join(out, n + ".png") }); };
  const links = ["https://mobin.app/", "apps.apple.com/app/id6851667647", "play.google.com/store/apps/details?id=mobin.app", "youtube.com/@mobin_app", "t.me/mobindotapp"];
  const inView = (p) => p.evaluate(() => [...document.querySelectorAll("#appshare .sh-nav .btn:not([hidden])")].every((x) => { const r = x.getBoundingClientRect(); return r.width > 0 && r.left >= 0 && r.right <= innerWidth && r.bottom <= innerHeight; }));
  const cases = {
    phone: async () => {
      const p = await open({ viewport: { width: 360, height: 740 }, deviceScaleFactor: 2, hasTouch: true, isMobile: true, userAgent: "Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 Chrome/140 Mobile Safari/537.36" });
      await p.click("#set-open"); await p.waitForTimeout(500); await shot(p, "phone-settings"); await p.click("#set-share"); await p.waitForTimeout(900); await shot(p, "phone"); assert(await inView(p));
      await p.locator("#appshare .as-links").scrollIntoViewIfNeeded(); await shot(p, "phone-end");
      await p.click("#as-send"); const s = await p.evaluate(() => window.sent); assert.equal(s.length, 1); assert.deepEqual(s[0].files.map((f) => f.slice(0, 2)), [["mobin.jpg", "image/jpeg"]]); links.forEach((l) => assert(s[0].text.includes(l), l));
      await p.click("#as-close"); assert(!(await p.evaluate(() => document.querySelector("#appshare").classList.contains("open")))); assert.deepEqual(p.errs, []);
    },
    computer: async () => {
      const p = await open({ viewport: { width: 1280, height: 800 } });
      await p.click("#about-open"); await p.waitForTimeout(500); await shot(p, "about"); await p.click("#ab-share"); await p.waitForTimeout(900); await shot(p, "computer"); assert(await inView(p));
      assert(await p.locator("#as-send").isHidden()); await p.click("#as-copy"); const t = await p.evaluate(() => window.copied); links.forEach((l) => assert(t.includes(l), l));
      const [d] = await Promise.all([p.waitForEvent("download"), p.click("#as-save")]); assert.equal(d.suggestedFilename(), "mobin.jpg"); assert.deepEqual(p.errs, []);
    },
    sideways: async () => {
      const p = await open({ viewport: { width: 740, height: 360 }, hasTouch: true, isMobile: true });
      await p.evaluate(() => document.querySelector("#set-share").click()); await p.waitForTimeout(900); await shot(p, "sideways"); assert(await inView(p)); assert.deepEqual(p.errs, []);
    },
  };
  let bad = 0; for (const [n, f] of Object.entries(cases)) await f().then(() => console.log("ok " + n), (e) => { bad = 1; console.log("FAILED " + n, e.message.slice(0, 500)); });
  await b.close(); process.exit(bad);
})();
