/* مبين على آيفون: جسر بين الصفحة (public/index.html كما هي على mobin.app) وما يقدّمه الجهاز نفسه.
   يُحقن في أول www/index.html عند البناء (native/scripts/fetch-web.mjs)، ولا يعمل إلا داخل التطبيق.
   الصفحة تسأل عنه بـ NATIVE = !!window.MobinNative.

   1. ملف غير مضمَّن في التطبيق يُطلب من mobin.app (ولا يُنسخ شيء عن فنار هنا: الملفات كما نُشرت).
   2. الدخول بحساب Google للمزامنة مع Drive: بنافذة Google الأصلية، لأن Google يمنع الدخول داخل webview.
      يقوم مقام google.accounts.oauth2 في الصفحة، فلا يتغيّر كود المزامنة.
   3. المشاركة بورقة المشاركة في الجهاز (صورة، فيديو، ملف النسخة الاحتياطية).
   4. تذكير الورد بإشعارات الجهاز المجدولة عليه (بدل Web Push).
*/
(() => {
  const C = window.Capacitor;
  if (!C || !C.isNativePlatform || !C.isNativePlatform()) return;
  const P = (n) => (C.Plugins && C.Plugins[n]) || C.registerPlugin(n);
  const cfg = window.MOBIN_NATIVE || {};
  const SITE = "https://mobin.app/";
  const N = (window.MobinNative = { platform: C.getPlatform(), site: SITE, built: cfg.built || "" });

  /* 1. fetch: ما ليس في التطبيق يُجلب من الموقع */
  const netFetch = window.fetch.bind(window);
  window.fetch = async (input, init) => {
    const raw = typeof input === "string" ? input : input instanceof URL ? input.href : input && input.url;
    let u; try { u = new URL(raw, location.href); } catch (e) { return netFetch(input, init); }
    const method = ((init && init.method) || (input && input.method) || "GET").toUpperCase();
    if (u.origin !== location.origin || method !== "GET") return netFetch(input, init);
    try { const r = await netFetch(input, init); if (r.ok || r.status === 304) return r; } catch (e) {}
    return netFetch(SITE + u.pathname.replace(/^\/+/, "") + u.search, init);
  };

  /* 2. Google: initTokenClient({client_id, scope, callback, error_callback}).requestAccessToken({prompt}) */
  const SL = () => P("SocialLogin");
  let gInit = null;
  const gReady = () => gInit || (gInit = SL().initialize({ google: { iOSClientId: cfg.googleIosClientId, mode: "online" } }).catch((e) => { gInit = null; throw e; }));
  const gQuiet = async () => { try { const r = await SL().getAuthorizationCode({ provider: "google" }); return (r && r.accessToken) || ""; } catch (e) { return ""; } };
  window.google = window.google || {};
  window.google.accounts = window.google.accounts || {};
  window.google.accounts.oauth2 = {
    initTokenClient: (o) => ({
      requestAccessToken: async (opt) => {
        const fail = (type) => { if (o.error_callback) o.error_callback({ type }); else if (o.callback) o.callback({ error: type }); };
        if (!cfg.googleIosClientId) return fail("no_ios_client");
        try {
          await gReady();
          let tok = await gQuiet();
          if (!tok && !(opt && opt.prompt === "none")) {
            const r = await SL().login({ provider: "google", options: { scopes: String(o.scope || "").split(/\s+/).filter(Boolean) } });
            const at = r && r.result && r.result.accessToken;
            tok = (at && (at.token || at)) || "";
          }
          if (!tok || typeof tok !== "string") return fail(opt && opt.prompt === "none" ? "interaction_required" : "token");
          o.callback({ access_token: tok, expires_in: 3000 });
        } catch (e) { fail(/cancel/i.test(String(e && (e.message || e))) ? "popup_closed" : "popup_failed_to_open"); }
      },
    }),
    revoke: async (_t, done) => { try { await gReady(); await SL().logout({ provider: "google" }); } catch (e) {} if (done) done(); },
  };

  /* 3. المشاركة: الملفات تُكتب في ذاكرة التطبيق المؤقتة ثم تُفتح ورقة المشاركة */
  const b64 = (blob) => new Promise((res, rej) => { const fr = new FileReader(); fr.onload = () => res(String(fr.result).split(",")[1] || ""); fr.onerror = () => rej(fr.error); fr.readAsDataURL(blob); });
  navigator.canShare = (d) => !!d;
  navigator.share = async (d) => {
    d = d || {};
    const fs = P("Filesystem"), files = [];
    for (const f of d.files || []) {
      const name = String(f.name || "mobin").replace(/[\\/:*?"<>|]+/g, "-");
      const w = await fs.writeFile({ path: "share/" + name, data: await b64(f), directory: "CACHE", recursive: true });
      files.push(w.uri);
    }
    try {
      await P("Share").share({ title: d.title, text: d.text, url: d.url, ...(files.length ? { files } : {}) });
    } catch (e) {
      if (/cancel/i.test(String(e && (e.message || e)))) throw new DOMException("cancelled", "AbortError");
      throw e;
    }
  };

  /* 4. تذكير الورد: إشعارات مجدولة على الجهاز. rems كما تبنيها الصفحة (pushRems):
     {id, at:"HH:MM", every:أيام, from:"YYYY-MM-DD" يوم الورد الحالي, title, body, url:"./#pNNN"} */
  const LN = () => P("LocalNotifications");
  N.notifyAllowed = async (ask) => {
    try {
      let s = await LN().checkPermissions();
      if (s.display !== "granted" && ask) s = await LN().requestPermissions();
      return s.display === "granted";
    } catch (e) { return false; }
  };
  N.reminders = async (rems) => {
    try {
      const pend = await LN().getPending();
      if (pend.notifications && pend.notifications.length) await LN().cancel({ notifications: pend.notifications.map((n) => ({ id: n.id })) });
      if (!rems || !rems.length) return true;
      // iOS keeps 64 pending notifications at most: the next occurrences of each plan, shared between plans
      const per = Math.max(1, Math.min(30, Math.floor(60 / rems.length))), now = Date.now(), list = [];
      rems.forEach((r) => {
        const [h, m] = String(r.at || "06:00").split(":").map(Number), every = Math.max(1, +r.every || 1);
        const d = new Date(String(r.from) + "T00:00:00");
        if (isNaN(d)) return;
        for (let k = 0, guard = 0; k < per && guard < 400; guard++, d.setDate(d.getDate() + every)) {
          const at = new Date(d); at.setHours(h || 0, m || 0, 0, 0);
          if (at.getTime() <= now) continue;
          list.push({ id: list.length + 1, title: r.title, body: r.body, schedule: { at, allowWhileIdle: true }, extra: { url: r.url || "" } });
          k++;
        }
      });
      if (list.length) await LN().schedule({ notifications: list });
      return true;
    } catch (e) { return false; }
  };
  try {
    LN().addListener("localNotificationActionPerformed", (a) => {
      const url = (a && a.notification && a.notification.extra && a.notification.extra.url) || "";
      const h = url.split("#")[1];
      if (h) location.hash = h;
    });
  } catch (e) {}
})();
