// «القارئ المفضل» in the settings' «التسميع والتلاوة» (Ahmad, 30 Dec 2026). node tools/browser-tests/t_favrec.js [folder for pictures]
const { chromium } = require("playwright"), fs = require("fs"), path = require("path"), assert = require("assert");
const out = process.argv[2], html = fs.readFileSync(path.join(__dirname, "../../public/index.html"), "utf8").replace("const FAV_NONE =", "window.HZ = () => ({ ...hz });\nconst FAV_NONE =");
const REC = [["11", "قارئ أول"], ["22", "قارئ ثانٍ"], ["33", "قارئ ثالث"]].map(([id, n]) => ({ id, name: n + " · حفص عن عاصم", timed: true, who: n, riw: "حفص عن عاصم", pub: "مصدر" }));
(async () => {
  const b = await chromium.launch(), c = await b.newContext({ viewport: { width: 360, height: 740 }, deviceScaleFactor: 2, hasTouch: true, isMobile: true, locale: "ar", serviceWorkers: "block", ignoreHTTPSErrors: true });
  await c.addInitScript((R) => { if (localStorage.getItem("zz")) return; for (const [k, v] of Object.entries({ zz: "1", "iqra-apptour": "99", "iqra-news": "999", "iqra-welcome": "1", "iqra-hifz": JSON.stringify({ reciter: "11" }), "iqra-reciters3": JSON.stringify({ t: Date.now(), list: R }) })) localStorage.setItem(k, v); }, REC);
  await c.route(/workers\.dev|google|gsi/, (r) => r.abort());
  await c.route(/^https:\/\/mobin\.app\/(\?.*)?(#.*)?$/, (r) => r.fulfill({ contentType: "text/html; charset=utf-8", body: html.replace("function loadReciters() {", `async function loadReciters() { return ${JSON.stringify(REC)}; }\nfunction loadReciters0() {`) }));
  const p = await c.newPage(), errs = []; p.on("pageerror", (e) => errs.push(e.message)); p.setDefaultTimeout(8000);
  const go = async () => { await p.goto("https://mobin.app/?x=" + Math.random() + "#p3", { waitUntil: "domcontentloaded" }); await p.waitForSelector("#spread g.word", { timeout: 40000 }); await p.addStyleTag({ content: "#splash{display:none!important}" }); await p.waitForTimeout(1200); };
  const set = async () => { await p.evaluate(() => { document.querySelector("#set-open").click(); document.querySelector('#set-tabs [data-v="recite"]').click(); }); await p.waitForSelector("#set-favrec-btn"); await p.waitForTimeout(300); };
  const rec = () => p.evaluate(() => HZ().reciter), said = () => p.textContent("#set-favrec-btn b");
  await go(); assert.equal(await rec(), "11"); await set(); assert.equal(await said(), "آخر قارئ استمعت إليه"); if (out) await p.screenshot({ path: out + "/fav0.png" });
  await p.click("#set-favrec-btn"); await p.waitForTimeout(200); assert.equal(await p.locator("#rp-list .rp-item").count(), 4); if (out) await p.screenshot({ path: out + "/fav1.png" });
  await p.locator("#rp-list .rp-item").nth(2).click(); assert.equal(await said(), "قارئ ثانٍ"); assert.equal(await rec(), "22"); assert.equal(await p.evaluate(() => localStorage["iqra-favrec"]), "22"); if (out) { await p.waitForTimeout(200); await p.screenshot({ path: out + "/fav2.png" }); }
  // another one on the way (the listening window): kept till the app is opened again, and the favourite stands
  await p.evaluate(() => { document.querySelector("#set-close")?.click(); }); await p.evaluate(() => document.querySelector("#lis-go").click()); await p.waitForSelector("#ln-reciter-btn"); assert.equal(await p.evaluate(() => document.querySelector("#ln-reciter").value), "22");
  await p.evaluate(() => { const s = document.querySelector("#ln-reciter"); s.value = "33"; s.dispatchEvent(new Event("change", { bubbles: true })); }); assert.equal(await rec(), "33");
  await go(); assert.equal(await rec(), "22"); await set(); assert.equal(await said(), "قارئ ثانٍ");
  // none again: the last one used
  await p.click("#set-favrec-btn"); await p.locator("#rp-list .rp-item").nth(0).click(); await p.evaluate(() => { document.querySelector("#lis-go").click(); }); await p.waitForTimeout(500); await p.evaluate(() => { const s = document.querySelector("#ln-reciter"); s.value = "33"; s.dispatchEvent(new Event("change", { bubbles: true })); }); await go(); assert.equal(await rec(), "33");
  // the star in the list of a listening: the favourite stands first and stays in sight; who is heard now is not changed
  const list = () => p.evaluate(() => [...document.querySelectorAll("#rp-list li")].map((x) => x.querySelector("b").textContent + (x.classList.contains("fav") ? "*" : ""))), fav = () => p.evaluate(() => localStorage["iqra-favrec"]);
  await p.evaluate(() => document.querySelector("#lis-go").click()); await p.click("#ln-reciter-btn"); await p.waitForTimeout(200);
  assert.deepStrictEqual(await list(), ["قارئ أول", "قارئ ثانٍ", "قارئ ثالث"]); if (out) await p.screenshot({ path: out + "/star0.png" });
  await p.locator(".rp-star").nth(1).click(); assert.deepStrictEqual(await list(), ["قارئ ثانٍ*", "قارئ أول", "قارئ ثالث"]); assert.equal(await fav(), "22"); assert.equal(await rec(), "33"); assert.ok(await p.isVisible("#recpick")); if (out) await p.screenshot({ path: out + "/star1.png" });
  await p.addStyleTag({ content: "#recpick .rp-panel{max-height:260px!important}" }); await p.evaluate(() => { document.querySelector("#rp-list").scrollTop = 9999; }); assert.ok(await p.evaluate(() => { const f = document.querySelector(".fav").getBoundingClientRect(), l = document.querySelector("#rp-list").getBoundingClientRect(); return f.top >= l.top - 1 && f.top < l.top + 10; }), "in sight");
  await p.locator(".fav .rp-star").click(); assert.deepStrictEqual(await list(), ["قارئ أول", "قارئ ثانٍ", "قارئ ثالث"]); assert.equal(await fav(), "");
  await p.locator(".rp-star").nth(2).click(); await p.locator(".fav .rp-item").click(); assert.equal(await p.isVisible("#recpick"), false); await go(); assert.equal(await rec(), "33"); await set(); assert.equal(await said(), "قارئ ثالث");
  await p.click("#set-favrec-btn"); assert.equal(await p.locator(".rp-star").count(), 0); assert.deepStrictEqual(await list(), ["آخر قارئ استمعت إليه", "قارئ ثالث", "قارئ أول", "قارئ ثانٍ"]);
  assert.deepStrictEqual(errs, []); console.log("ok favourite reciter"); await b.close();
})().catch((e) => { console.log("FAILED", e.message.slice(0, 600)); process.exit(1); });
