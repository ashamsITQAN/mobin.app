// The landing page: once for a visitor's first time, never for a reader, a deep link, the installed app or a robot.
// node tools/browser-tests/t_landing.js [address, by default a server of public/ on 8124] [folder for pictures]
const { chromium, devices } = require("playwright"), at = process.argv[2] || "http://localhost:8124/", pics = process.argv[3];
(async () => {
  const b = await chromium.launch({ args: ["--disable-blink-features=AutomationControlled"] }); let bad = 0;
  const ok = (n, x, more = "") => { if (!x) bad++; console.log(x ? "ok  " : "FAIL", n, more); };
  const open = async (o = {}, keys = {}) => { const { defaultBrowserType, ...d } = o, c = await b.newContext(d); await c.addInitScript((k) => { Object.defineProperty(navigator, "webdriver", { get: () => false }); if (!sessionStorage.t) { sessionStorage.t = 1; for (const x in k) localStorage.setItem(x, k[x]); } }, keys); return c; };
  const go = async (c, path = "") => { const p = await c.newPage(); p.on("pageerror", (e) => p.url().includes("landing") && ok("no page error", false, e.message)); await p.goto(at + path, { waitUntil: "commit" }).catch(() => {}); await p.waitForTimeout(2500); return p; };
  const landed = (p) => new URL(p.url()).pathname.endsWith("/landing/");
  await Promise.all([
    (async () => { const c = await open(), p = await go(c); ok("first visit: landing", landed(p)); await p.click(".hero a.main"); await p.waitForTimeout(2500); ok("the button goes on to the mushaf", !landed(p), p.url()); const q = await go(c); ok("second visit: the mushaf", !landed(q)); })(),
    (async () => { ok("a reader of before: the mushaf", !landed(await go(await open({}, { "iqra-page": "5" })))); })(),
    (async () => { ok("a link to a page of the mushaf", !landed(await go(await open(), "#p50"))); })(),
    (async () => { ok("a link with a query", !landed(await go(await open(), "?x=1"))); })(),
    (async () => { ok("a robot: the site itself", !landed(await go(await open({ userAgent: "Mozilla/5.0 (compatible; Googlebot/2.1)" })))); })(),
    ...[["iphone", devices["iPhone 15"], "apps.apple.com"], ["pixel", devices["Pixel 7"], ""], ["computer", { viewport: { width: 1440, height: 900 } }, "apps.apple.com"], ["badge-lost", devices["iPhone 15"], "apps.apple.com"]].map(async ([n, d, want]) => {
      const c = await open(d); if (at.includes("localhost")) await c.route(/toolbox\.marketingtools/, (r) => (n === "badge-lost" ? r.abort() : r.fulfill({ contentType: "image/svg+xml", body: '<svg xmlns="http://www.w3.org/2000/svg" width="120" height="40"><rect width="120" height="40" rx="7"/><text x="12" y="26" fill="#fff" font-size="13">test badge</text></svg>' })));
      const p = await go(c); const got = await p.evaluate(() => [[...document.querySelectorAll(".hero .stores a")].filter((a) => a.offsetHeight).map((a) => a.host).join(" "), document.documentElement.scrollWidth - innerWidth, [...document.images].filter((i) => i.loading !== "lazy" && !(i.complete && i.naturalWidth) && i.offsetHeight).map((i) => i.src).join(), !document.querySelector("#fold").error, [...document.querySelectorAll(".hero .stores a")].filter((a) => a.offsetHeight).map((a) => a.innerText).join("|")]);
      ok(n + ": its stores, no overflow, no lost picture", got[0] === want && got[1] <= 0 && !got[2] && got[3], JSON.stringify(got));
      const soon = await p.evaluate(() => { const e = document.querySelector(".hero .soon"); return !!(e && e.offsetHeight); });   // Google Play: «قريبًا» until it is public
      ok(n + ": Android «قريبًا» where it belongs", soon === (n === "pixel" || n === "computer"));
      if (pics) await p.screenshot({ path: `${pics}/land-${n}.png` });
    }),
  ]);
  await b.close(); process.exit(bad ? 1 : 0);
})();
