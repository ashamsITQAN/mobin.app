// After «ابدأ الخطة»: «هل تريد الإشعار؟», the time, the device's leave; and each way out of it. The worker and the leave are played, nothing is sent.
// node tools/browser-tests/t_remstep.js [address of a server of public/, by default localhost:8124] [folder for pictures]
const { chromium, devices } = require("playwright"), at = process.argv[2] || "http://localhost:8124/", pics = process.argv[3];
(async () => {
  const b = await chromium.launch(); let bad = 0;
  const ok = (n, x, more = "") => { if (!x) bad++; console.log(x ? "ok  " : "FAIL", n, x ? "" : more); };
  const open = async (o, perm, says) => {
    const { defaultBrowserType, ...d } = o, c = await b.newContext({ ...d, serviceWorkers: "block" }), p = await c.newPage(), sent = [];
    p.on("pageerror", (e) => ok("no page error", false, e.message));
    await c.route("https://mobin-stats.a-shams.workers.dev/**", (r) => { if (r.request().url().includes("/push/")) sent.push([r.request().url().split("/push/")[1], r.request().postData()]); return r.fulfill({ status: 200, contentType: "application/json", headers: { "access-control-allow-origin": "*" }, body: '{"key":"BAAA"}' }); });
    await c.addInitScript(([perm, says]) => {
      localStorage.setItem("iqra-welcome", '"1"'); localStorage.setItem("iqra-apptour", '"1"');
      window.asked = 0; window.leave = perm; const N = function () {}; Object.defineProperty(N, "permission", { get: () => window.leave }); N.requestPermission = async () => { window.asked++; window.leave = says; return says; };
      Object.defineProperty(window, "Notification", { value: N, configurable: true }); window.PushManager = window.PushManager || function () {};
      const sub = { endpoint: "https://example.test/x", toJSON: () => ({ endpoint: "https://example.test/x" }), unsubscribe: async () => true };
      Object.defineProperty(navigator.serviceWorker, "ready", { value: Promise.resolve({ pushManager: { getSubscription: async () => sub } }) });
    }, [perm, says]);
    // (the app asks for an https address before it offers notifications)
    await c.route(/index\.html|\/$/, async (r) => { const q = await r.fetch(); return r.fulfill({ response: q, body: (await q.text()).replace('&& location.protocol === "https:"', "") }); });
    await p.goto(at, { waitUntil: "load" }); await p.waitForSelector("#spread .art svg g.word", { timeout: 20000, state: "attached" });
    await p.waitForFunction(() => { const s = document.querySelector("#splash"); return !s || !s.offsetHeight; }, null, { timeout: 15000 });
    await p.evaluate(() => document.querySelector("#me-open").click()); await p.locator("#ac-tabs button", { hasText: "الأهداف" }).click();
    return { c, p, sent, go: (t) => p.locator("#remstep button", { hasText: t }).click(), title: () => p.locator("#rs-t").innerText(), rem: () => p.evaluate(() => JSON.parse(localStorage.getItem("iqra-activity")).plans.map((x) => x.rem || null)), shut: () => p.locator("#remstep").isHidden() };
  };
  const start = (p) => p.locator(".plan-form .btn.main").click();
  const inside = (p) => p.evaluate(() => { const q = document.querySelector(".rs-panel").getBoundingClientRect(); return q.left >= 0 && q.right <= innerWidth && q.top >= 0 && q.bottom <= innerHeight; });
  await Promise.all([
    ...[["pixel", devices["Pixel 7"]], ["computer", { viewport: { width: 1280, height: 800 } }], ["sideways", devices["Pixel 7 landscape"]]].map(async ([n, o]) => {
      const t = await open(o, "default", "granted"), { p } = t; await start(p); const shot = (k) => pics && p.screenshot({ path: `${pics}/rem-${n}-${k}.png` });
      ok(n + ": asked after the plan", (await t.title()) === "هل تريد الإشعار بالورد اليومي؟"); ok(n + ": the plan is begun", (await t.rem()).length === 1); ok(n + ": inside", await inside(p)); await shot(1);
      await t.go("نعم"); ok(n + ": the time", (await t.title()).startsWith("متى")); ok(n + ": inside 2", await inside(p)); await p.fill("#remstep input", "20:45"); await shot(2);
      await t.go("التالي"); ok(n + ": then the leave, not asked before the tap", (await t.title()) === "فعّل الإشعارات على جهازك" && !(await p.evaluate(() => asked))); ok(n + ": inside 3", await inside(p)); await shot(3);
      await t.go("تفعيل الإشعارات"); await p.waitForTimeout(800); ok(n + ": asked once, kept", (await p.evaluate(() => asked)) === 1 && await t.shut() && JSON.stringify(await t.rem()) === '[{"on":true,"at":"20:45"}]', JSON.stringify(await t.rem()));
      const m = t.sent.find((x) => x[0] === "sub"); ok(n + ": told to the worker at 20:45", m && JSON.parse(m[1]).rem[0].at === "20:45", JSON.stringify(t.sent)); await shot(4);
      ok(n + ": the card's tick is on", await p.locator(".plan-rem input[type=checkbox]").isChecked()); await p.locator(".plan-rem input[type=checkbox]").uncheck(); ok(n + ": and turns off", (await t.rem())[0].on === false); await t.c.close();
    }),
    (async () => { const t = await open(devices["Pixel 7"], "default", "granted"); await start(t.p); await t.go("لا"); ok("no: closed, no reminder, never asked", await t.shut() && (await t.rem())[0] === null && !(await t.p.evaluate(() => asked)));
      t.p.on("dialog", (d) => d.accept()); await t.p.locator(".plan-open .btn").click(); await start(t.p); await t.p.keyboard.press("Escape"); ok("Escape leaves the steps alone", await t.shut() && await t.p.locator("#activity.open").count() === 1); await t.c.close(); })(),
    (async () => { const t = await open(devices["Pixel 7"], "granted", "granted"); await t.p.selectOption(".plan-form select[aria-label='نوع الختمة']", "hifz"); await t.p.selectOption(".plan-form select[aria-label='كل كم يوم ورد']", "7"); await start(t.p); ok("weekly: its own question", (await t.title()) === "هل تريد إشعارًا يوم كل ورد؟"); await t.go("نعم"); await t.go("التالي"); await t.p.waitForTimeout(500); ok("leave already given: no third step", await t.shut() && !(await t.p.evaluate(() => asked)) && (await t.rem())[0].on); await t.c.close(); })(),
    (async () => { const t = await open(devices["Pixel 7"], "default", "denied"); await start(t.p); await t.go("نعم"); await t.go("التالي"); await t.go("تفعيل"); ok("refused: told how", (await t.title()).includes("ممنوعة") && (await t.rem())[0] === null); if (pics) await t.p.screenshot({ path: pics + "/rem-denied.png" });
      await t.p.evaluate(() => { leave = "granted"; }); await t.go("سمحتُ بها"); await t.p.waitForTimeout(300); ok("then allowed: kept", (await t.rem())[0].on === true); await t.c.close(); })(),
    (async () => { const t = await open(devices["iPhone 15"], "default", "granted"); await start(t.p); await t.go("نعم"); ok("iPhone's browser: told to install", (await t.title()).includes("لا يمكن")); if (pics) await t.p.screenshot({ path: pics + "/rem-iphone.png" }); await t.p.goBack(); await t.p.waitForTimeout(300); ok("back closes it", await t.shut()); await t.c.close(); })(),
  ]);
  await b.close(); process.exit(bad ? 1 : 0);
})();
