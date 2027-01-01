// Offline support. Pages of the app itself come from the network first (so a new build shows at once) and fall back to
// the last copy. The app's other files are served from this build's cache and refreshed behind. What the reader chose to
// keep for use without a connection lives in a cache of its own that outlives builds: the page keeps it in step with the
// sources by the hashes in data/offline.json, and it is read here whenever this build's cache has no copy.
const CACHE = "iqra-__BUILD__", KEPT = "iqra-offline";
// The page itself must be here before this worker takes over: without it the older worker and its copy stay, so a weak
// connection at the time of a new build never leaves the reader with an app that does not open.
self.addEventListener("install", (e) => { self.skipWaiting(); e.waitUntil(caches.open(CACHE).then(async (c) => {
  await c.add(new Request("./", { cache: "reload" }));
  await Promise.allSettled(["manifest.webmanifest", "mobin-icon3-192.png", "quranlab-key.js", "install.js?v=__BUILD__", "engine.js?v=__BUILD__", "tikrar.js?v=__BUILD__"].map((f) => c.add(f)));
})); });
self.addEventListener("activate", (e) => e.waitUntil(caches.keys().then((ks) => Promise.all(ks.filter((k) => k !== CACHE && k !== KEPT).map((k) => caches.delete(k)))).then(() => self.clients.claim())));
// a kept copy as the page stored it: some are stored compressed to spare the device
const unkept = (kept) => (!kept || kept.headers.get("x-iqra-enc") !== "gzip" ? kept : new Response(kept.body.pipeThrough(new DecompressionStream("gzip")), { headers: { "Content-Type": kept.headers.get("Content-Type") || "application/octet-stream" } }));
const fonts = (u) => u.hostname === "fonts.googleapis.com" || u.hostname === "fonts.gstatic.com";
self.addEventListener("fetch", (e) => {
  const r = e.request, u = new URL(r.url);
  if (r.method !== "GET") return;
  if (fonts(u)) {   // the typefaces, so that text keeps its look without a connection
    e.respondWith(caches.open(KEPT).then((c) => c.match(r).then((hit) => { const net = fetch(r).then((res) => { if (res.ok || res.type === "opaque") c.put(r, res.clone()); return res; }).catch(() => hit); return hit || net; })));
    return;
  }
  if (u.origin !== location.origin) return;
  if (u.pathname.includes("/landing/")) return;   // the first visit's page, seen once: never kept, and never taken for the app's own page
  if (u.searchParams.has("h")) return;   // a file being fetched for keeping: always from the network
  if (r.mode === "navigate" || u.pathname.endsWith("version.json") || u.pathname.endsWith("data/offline.json")) {
    // only the app itself is kept as "./": the site's other pages (privacy, statistics, a reader's message) are kept as themselves
    const app = r.mode === "navigate" && /\/(index\.html)?$/.test(u.pathname);
    e.respondWith(fetch(r).then((res) => { if (res.ok && r.mode === "navigate") caches.open(CACHE).then((c) => c.put(app ? "./" : r, res.clone())); return res; })
      .catch(async () => (r.mode !== "navigate" ? caches.match(r, { ignoreSearch: true }) : (!app && (await caches.match(r, { ignoreSearch: true }))) || caches.match("./"))));
    return;
  }
  if (u.pathname.includes("/data/") && u.pathname.endsWith(".json")) {   // the app's small lists (reciters, timings, index): from the network first, so a new build never meets an older kept copy; kept or cached copies when offline
    e.respondWith(caches.open(CACHE).then((c) => fetch(r).then((res) => { if (res.ok) c.put(r, res.clone()); return res; }).catch(async () => (await c.match(r)) || unkept(await caches.open(KEPT).then((k) => k.match(r, { ignoreSearch: true }))) || Response.error())));
    return;
  }
  e.respondWith(caches.open(CACHE).then((c) => c.match(r).then(async (hit) => {
    if (hit) { fetch(r).then((res) => { if (res.ok) c.put(r, res.clone()); }).catch(() => {}); return hit; }
    const kept = await caches.open(KEPT).then((k) => k.match(r, { ignoreSearch: true }));
    if (kept) {   // kept current by the page; no copy is made in this build's cache
      if (kept.headers.get("x-iqra-enc") !== "gzip") return kept;
      return new Response(kept.body.pipeThrough(new DecompressionStream("gzip")), { headers: { "Content-Type": kept.headers.get("Content-Type") || "application/octet-stream" } });   // stored compressed to spare the device
    }
    return fetch(r).then((res) => { if (res.ok) c.put(r, res.clone()); return res; });
  })));
});

// The plans' reminders: a push from the worker (tools/stats-worker/worker.js) carries the title, the wird and the page
self.addEventListener("push", (e) => {
  let m = {}; try { m = e.data ? e.data.json() : {}; } catch (x) {}
  e.waitUntil(self.registration.showNotification(m.title || "مبين – القرآن الكريم", { body: m.body || "حان وقت وردك.", icon: "mobin-icon3-192.png", badge: "mobin-icon3-192.png", tag: m.tag || "wird", lang: "ar", dir: "rtl", data: { url: m.url || "./" } }));
});
self.addEventListener("notificationclick", (e) => {
  e.notification.close();
  const url = new URL((e.notification.data && e.notification.data.url) || "./", self.registration.scope).href;
  e.waitUntil(self.clients.matchAll({ type: "window", includeUncontrolled: true }).then((ws) => {
    const w = ws.find((x) => x.url.startsWith(self.registration.scope));
    if (w) return w.focus().then((f) => (f && f.navigate ? f.navigate(url) : f));
    return self.clients.openWindow(url);
  }));
});
