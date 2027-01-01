// «تثبيت نسخة الويب»: the button on the landing page, in the settings, in the logo's window; the browser's offer is used once; the steps elsewhere; gone once installed.
// node tools/browser-tests/t_install.js [address, by default a server of public/ on 8124] [folder for pictures]
const { chromium, devices } = require("playwright"), at = process.argv[2] || "http://localhost:8124/", pics = process.argv[3];
(async () => {
  const b = await chromium.launch(); let bad = 0;
  const ok = (n, x, more = "") => { if (!x) bad++; console.log(x ? "ok  " : "FAIL", n, more); };
  const UA = { mac: "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15", firefox: "Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:140.0) Gecko/20100101 Firefox/140.0", insta: "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148 Instagram 300.0" };
  const desk = { viewport: { width: 1440, height: 900 } };
  const site = [["computer", desk, "شريط العنوان"], ["iphone", devices["iPhone 15"], "زر المشاركة"], ["pixel", devices["Pixel 7"], "قائمة المتصفح"], ["narrow", { viewport: { width: 320, height: 640 }, userAgent: devices["Pixel 7"].userAgent }, "قائمة المتصفح"], ["mac", { ...desk, userAgent: UA.mac }, "Dock"], ["firefox", { ...desk, userAgent: UA.firefox }, "Edge"], ["insta", { ...devices["iPhone 15"], userAgent: UA.insta }, "سفاري"]].map(async ([n, o, want]) => {
    const { defaultBrowserType, ...d } = o, c = await b.newContext(d), p = await c.newPage(); p.on("pageerror", (e) => ok(n + ": no page error", false, e.message));
    await p.goto(at + "landing/", { waitUntil: "load" }); const go = p.locator(".hero [data-install]");
    ok(n + ": on the landing page, no overflow", await go.isVisible() && await p.evaluate(() => document.documentElement.scrollWidth <= innerWidth));
    if (pics) await p.screenshot({ path: `${pics}/inst-land-${n}.png` });
    await go.click(); await p.waitForTimeout(1500); const t = await p.locator("#pwa-how").innerText().catch(() => ""); ok(n + ": its steps", t.includes(want), t ? "" : "(none)");
    if (pics) await p.screenshot({ path: `${pics}/inst-how-${n}.png` });
    await p.locator("#pwa-how button").click(); await p.waitForTimeout(300); ok(n + ": closed", !(await p.locator("#pwa-how").count())); await c.close();
  });
  await Promise.all(site);
  // the app itself, with the browser's offer played
  await Promise.all([["computer", desk], ["iphone", devices["iPhone 15"]], ["sideways", devices["iPhone 15 landscape"]], ["small-sideways", devices["iPhone SE landscape"]]].map(async ([n, o]) => {
    const { defaultBrowserType, ...d } = o, c = await b.newContext(d); await c.addInitScript(() => { localStorage.setItem("iqra-welcome", '"1"'); localStorage.setItem("iqra-apptour", '"1"'); });
    const p = await c.newPage(); await p.goto(at, { waitUntil: "load" }); await p.waitForSelector("#spread .art svg g.word", { timeout: 20000, state: "attached" }).catch(() => {}); await p.waitForTimeout(1500);
    await p.waitForFunction(() => { const s = document.querySelector("#splash"); return !s || !s.offsetHeight; }, null, { timeout: 15000 }).catch(() => {}); await p.evaluate(() => { document.querySelector("#set-open").click(); }); await p.waitForTimeout(600);
    const go = p.locator("#set-mushaf > [data-install]"); ok(n + ": at the head of the settings", await go.isVisible());
    if (pics) await p.screenshot({ path: `${pics}/inst-set-${n}.png` });
    await p.evaluate(() => { window.asked = 0; const e = new Event("beforeinstallprompt", { cancelable: true }); e.prompt = async () => { window.asked++; return { outcome: "dismissed" }; }; dispatchEvent(e); window.held = e.defaultPrevented; });
    await go.click(); await p.waitForTimeout(300); ok(n + ": the browser's own offer, no steps", await p.evaluate(() => held && asked === 1 && !document.querySelector("#pwa-how")));
    await p.evaluate(() => { document.querySelector("#set-close").click(); document.querySelector("#about-open").click(); }); await p.waitForTimeout(900);
    ok(n + ": in the logo's window, once", await p.locator("#about [data-install]").count() === 1 && await p.locator("#about [data-install]").isVisible());
    const r = await p.evaluate(() => { const t = document.querySelector(".ab-top"), a = t.getBoundingClientRect(); return [...t.querySelectorAll(".mobin-mark, .stores > *, .sh-close")].every((x) => { const q = x.getBoundingClientRect(); return q.left >= a.left - 1 && q.right <= a.right + 1 && q.top >= a.top - 1 && q.bottom <= a.bottom + 1; }); }); ok(n + ": inside its window", r);
    if (pics) await p.screenshot({ path: `${pics}/inst-about-${n}.png` });
    await p.evaluate(() => dispatchEvent(new Event("appinstalled"))); ok(n + ": gone once installed", !(await p.locator("#about [data-install]").isVisible())); await c.close();
  }));
  await b.close(); process.exit(bad ? 1 : 0);
})();
