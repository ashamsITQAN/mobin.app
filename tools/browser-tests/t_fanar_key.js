// Fanar knows Mobin's use: requests go through the worker that adds the app's key, every sound file carries the app's public
// name (c=), and all of it still works when the worker fails, and for a recitation kept on the device. Runs the local
// index.html at the live address, with the worker's own code (worker/fanar-report.js) run here and Fanar's answer to a key
// played by the test: node tools/browser-tests/t_fanar_key.js
const { chromium } = require("playwright"), fs = require("fs"), path = require("path");
const html = fs.readFileSync(path.join(__dirname, "../../public/index.html"), "utf8")
  .replace("window.__iqra = {", "setTimeout(() => { window.__t = { loadTrack, loadReciters, offrTracks, offrPull, offrState, offrGot, KEPT }; }); window.__iqra = {");
(async () => {
  const worker = (await import("data:text/javascript," + encodeURIComponent(fs.readFileSync(path.join(__dirname, "../../worker/fanar-report.js"), "utf8")))).default;
  const b = await chromium.launch({ args: ["--autoplay-policy=no-user-gesture-required"] });
  let bad = 0; const ok = (n, v) => { console.log(v ? "ok  " : "FAIL", n); if (!v) bad++; };
  for (const name of ["worker", "worker down", "worker refused"]) {
    const cx = await b.newContext({ serviceWorkers: "block" }), pg = await cx.newPage(), errs = [], apis = [], sounds = [];
    pg.on("pageerror", (e) => errs.push(String(e)));
    await cx.route("https://mobin.app/", (r) => r.fulfill({ contentType: "text/html", body: html }));
    await cx.route("https://mobin-fanar-report.a-shams.workers.dev/**", async (r) => {
      apis.push("worker");
      if (name === "worker down") return r.abort();
      const q = r.request(), real = globalThis.fetch;
      globalThis.fetch = async (u, o) => {   // Fanar, as it answers a key; here with another app's name, as its cache may give
        if (o.headers.get("X-API-Key") !== "good") return new Response('{"error_name":"invalid_api_key"}', { status: 401 });
        const res = await r.fetch({ url: u, headers: { "accept-language": o.headers.get("accept-language") || "ar" } });
        return new Response((await res.text()).replace(/(storage\.cms\.itqan\.dev[^"?]*\.mp3)[^"]*"/g, '$1?c=another-app"'), { status: res.status(), headers: { "Content-Type": "application/json" } });
      };
      const res = await worker.fetch(new Request(q.url(), { headers: { Origin: "https://mobin.app", "Accept-Language": "ar" } }), { FANAR_API_KEY: name === "worker" ? "good" : "bad" });
      globalThis.fetch = real;
      return r.fulfill({ status: res.status, headers: Object.fromEntries(res.headers), body: await res.text() });
    });
    await cx.route("https://api.cms.itqan.dev/**", (r) => { apis.push("direct"); return r.continue(); });
    await cx.route("https://storage.cms.itqan.dev/**", (r) => { sounds.push(r.request().url()); return r.continue(); });
    await pg.goto("https://mobin.app/", { waitUntil: "domcontentloaded" }); await pg.waitForFunction(() => window.__t, null, { timeout: 15000 });
    const want = "c=mobinapp-221c";   // whatever name the answer carries
    const out = await pg.evaluate(async () => {
      const { loadTrack, loadReciters, offrTracks, offrPull, offrState, offrGot, KEPT } = window.__t;
      const t = await loadTrack("199", 112), a = new Audio(); a.src = t.url;
      const dur = await new Promise((res) => { a.onloadedmetadata = () => res(a.duration); a.onerror = () => res(0); setTimeout(() => res(-1), 12000); });
      const list = await loadReciters(), rec = list.find((x) => x.id === "199"), tr = (await offrTracks("199")).filter((x) => x.surah_number === 112);
      const job = await offrPull(rec, tr), st = await offrState(await caches.open(KEPT), "199");
      const again = await loadTrack("199", 112);
      return { url: t.url, dur, at: !!t.at, failed: job.failed, saved: st.surahs[112].url, got: offrGot(st, tr[0]), kept: !!again.kept };
    });
    ok(name + ": the sound's address names the app: " + out.url, out.url.endsWith("?" + want));
    ok(name + ": it loads, with its timings (" + out.dur + ")", out.dur > 0 && out.at);
    ok(name + ": kept on the device under its bare address and played from there", !out.failed && !/[?]/.test(out.saved) && out.got === 2 && out.kept);
    ok(name + ": every sound request names the app (" + sounds.length + ")", sounds.length > 1 && sounds.every((u) => u.includes(want)));
    ok(name + ": API requests " + JSON.stringify(apis), apis.includes("worker") && apis.includes("direct") === (name !== "worker"));
    ok(name + ": no page errors " + errs.join(" | "), !errs.length);
    await cx.close();
  }
  await b.close(); process.exit(bad ? 1 : 0);
})();
