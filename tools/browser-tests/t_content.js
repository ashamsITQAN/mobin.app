// «المحتوى» in the settings: the subjects one above the other, their switches and downloads (Ahmad, 30 Dec 2026).
// node tools/browser-tests/t_content.js [folder for pictures]. The page is this copy's; its data come from mobin.app, the packs cut to 4 files.
const { chromium } = require("playwright"), fs = require("fs"), path = require("path"), assert = require("assert");
const out = process.argv[2], html = fs.readFileSync(path.join(__dirname, "../../public/index.html"), "utf8").replace("window.__iqra = {", "window.__hid = () => [...hidden]; window.__iqra = {");
(async () => {
  const b = await chromium.launch(), errs = [];
  const open = async (dark, wide) => {
    const c = await b.newContext({ viewport: wide ? { width: 1200, height: 800 } : { width: 360, height: 740 }, deviceScaleFactor: 2, hasTouch: !wide, isMobile: !wide, locale: "ar", serviceWorkers: "block", ignoreHTTPSErrors: true });
    await c.addInitScript((d) => { if (localStorage.getItem("zz")) return; for (const [k, v] of Object.entries({ zz: "1", "iqra-apptour": "99", "iqra-news": "999", "iqra-welcome": "1", "iqra-theme": d ? "dark" : "light" })) localStorage.setItem(k, v); }, dark);
    await c.route(/workers\.dev|google|gsi/, (r) => r.abort());
    await c.route(/offline\.json/, async (r) => { const q = await r.fetch(), j = await q.json(); for (const k in j.packs) j.packs[k].files = Object.fromEntries(Object.entries(j.packs[k].files).slice(0, 4)); await r.fulfill({ json: j }); });
    await c.route(/^https:\/\/mobin\.app\/(\?.*)?(#.*)?$/, (r) => r.fulfill({ contentType: "text/html; charset=utf-8", body: html }));
    const p = await c.newPage(); p.on("pageerror", (e) => errs.push(e.message)); p.setDefaultTimeout(8000);
    p.go = async () => { await p.goto("https://mobin.app/?x=" + Math.random() + "#p3", { waitUntil: "domcontentloaded" }); await p.waitForSelector("#spread g.word", { timeout: 40000 }); await p.addStyleTag({ content: "#splash{display:none!important}" }); await p.waitForTimeout(800); };
    p.set = async () => { await p.evaluate(() => { document.querySelector("#set-open").click(); document.querySelector('#set-tabs [data-v="content"]').click(); }); await p.waitForSelector('.cx[data-k="qiraat"] .cx-dl button', { timeout: 20000 }); await p.waitForTimeout(300); };
    await p.go(); await p.set(); return p;
  };
  const shot = (p, n) => out && p.screenshot({ path: `${out}/${n}.png` });
  const one = async () => {
    const p = await open(true), hid = () => p.evaluate(() => __hid().sort()), text = (s) => p.locator(s).first().innerText();
    assert.deepStrictEqual(await p.$$eval(".cx", (l) => l.map((x) => x.querySelector("b").textContent)), ["المصحف", "التفاسير", "اللغة", "التجويد", "القراءات", "المتشابهات", "السورة والصفحة", "تعليقاتي وتدبراتي", "التلاوات"]);
    const was = await hid(); await shot(p, "c0");
    // the mushaf: both prints
    await p.click("#cx-mushaf"); assert.equal(await p.locator("#cxb-mushaf .cx-it").count(), 2); await shot(p, "c1");
    await p.click('[data-u="print-other"] button'); await p.waitForSelector('[data-u="print-other"] button.have'); assert.equal(await text('[data-say="print-other"]'), "تعمل بلا إنترنت");
    assert.ok(await p.evaluate(async () => (await (await caches.open("iqra-offline")).keys()).some((k) => k.url.includes("/pages-1405/"))));
    await p.click('[data-u="print-other"] button'); await shot(p, "c2"); await p.click(".cx-del .btn"); await p.waitForFunction(() => !document.querySelector('[data-u="print-other"] button.have')); assert.ok(!(await p.evaluate(async () => (await (await caches.open("iqra-offline")).keys()).some((k) => k.url.includes("/pages-1405/")))));
    // the tafsirs: one switched off, then the whole subject off and on again as it was
    await p.click("#cx-tafsir"); assert.equal(await p.locator(".cx.open").count(), 1); const names = await p.$$eval("#cxb-tafsir .cx-n b", (l) => l.map((x) => x.textContent)); assert.equal(names[0], "المختصر"); await shot(p, "c3");
    await p.click("#show-tafsir-altabari"); assert.deepStrictEqual(await hid(), [...was, "tafsir-altabari"].sort()); assert.match(await text('.cx[data-k="tafsir"] .cx-hd small'), /٦ من ٧/); assert.equal(await p.evaluate(() => document.activeElement.id), "show-tafsir-altabari");
    await p.click("#sec-tafsir"); assert.equal((await hid()).length, was.length + 7); await shot(p, "c4"); await p.click("#sec-tafsir"); assert.deepStrictEqual(await hid(), [...was, "tafsir-altabari"].sort());
    await p.click("#cxb-tafsir .cx-all"); await p.waitForFunction(() => document.querySelectorAll("#cxb-tafsir .cx-dl button.have").length === 6 && document.querySelector("#cxb-tafsir .cx-all").hidden, null, { timeout: 30000 });
    // the language: the book of rare words
    await p.click("#cx-lugha"); await p.locator("#gh-books .gb").nth(1).locator("input").click(); assert.equal(await p.evaluate(() => localStorage["iqra-gharibbook"]), "ghareeb-mukhtasar"); await p.evaluate(() => document.querySelector("#cx-lugha").scrollIntoView()); await shot(p, "c5");
    await p.click("#show-gharib"); assert.ok((await hid()).includes("ghareeb")); assert.equal(await p.locator("#gh-books").count(), 0); await p.click("#show-gharib");
    // the surah's introduction and its parts; a subject with nothing to open
    await p.click("#cx-surah"); await p.click("#show-surah-intro-fadail"); assert.ok((await hid()).includes("surah-intro-fadail")); await shot(p, "c6"); await p.click("#show-surah-intro-fadail");
    await p.locator('.cx[data-k="mut"] .cx-n').click(); assert.ok((await hid()).includes("mutashabihat")); assert.match(await text('.cx[data-k="mut"] small'), /موقوف/); await p.click("#sec-mut");
    await p.click("#cx-tajweed"); await shot(p, "c7"); await p.click("#cx-rec"); await p.waitForTimeout(600); assert.ok(await p.isVisible("#offr-pick")); await shot(p, "c8");
    // the window shows what is on; what is kept stands after opening again
    await p.go(); await p.set(); assert.deepStrictEqual(await hid(), [...was, "tafsir-altabari"].sort()); await p.click("#cx-tafsir"); await p.waitForFunction(() => document.querySelectorAll("#cxb-tafsir .cx-dl button.have").length === 6);
    assert.ok(await p.evaluate(() => { const b = document.querySelector("#set-content"); return b.scrollWidth <= b.clientWidth; }), "nothing wider than the panel");
    await p.click("#set-help"); await p.waitForTimeout(500); await shot(p, "c9");
  };
  const two = async () => { const p = await open(false); await p.click("#cx-surah"); await shot(p, "d1"); await p.evaluate(() => { document.querySelector('#set-tabs [data-v="look"]').click(); document.querySelector("#wm-book").click(); }); await p.waitForTimeout(300); assert.ok(await p.isVisible("#gh-books")); await shot(p, "d2"); };
  const three = async () => { const p = await open(false, true); await p.click("#cx-lugha"); await p.waitForTimeout(300); await shot(p, "w1"); };
  await Promise.all([one(), two(), three()]); assert.deepStrictEqual(errs, []); console.log("ok the content's settings"); await b.close();
})().catch((e) => { console.log("FAILED", e.stack.slice(0, 900)); process.exit(1); });
