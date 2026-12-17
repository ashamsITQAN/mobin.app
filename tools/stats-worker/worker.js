// «مبين» usage counter: a Cloudflare Worker with one D1 database bound as DB.
// It keeps one row per day of plain sums, and nothing that tells one reader from another: no id, no address, no page names.
//   POST /hit    body (text/plain JSON): {d:"YYYY-MM-DD", n:0|1, o, p, s, rs, rm, l}
//                n: this device's first report of the day   o: app opens   p: pages read   s: seconds the app was in view
//                rs: recitation sessions   rm: seconds of recitation   l: letters recited
//                e: {key: count} the day's other counts (ayat heard, shares, notes, tags, views of each content...):
//                   short names of letters, or c.<content id>; see the app's STAT_EV
//   GET  /stats?days=90   the daily sums, newest first, and the other counts of those days, for the statistics page
// Requests from readers (the app's settings, «تواصل»): a development request, a change, or a problem.
//   POST /req           {type: dev|edit|bug, title, body, email, name, env}   ->  {id, key}
//   GET  /req?id=       header X-Key: the request and its messages, for the sender's own page (request.html#id.key)
//   POST /req/msg       {id, body}, header X-Key: the sender writes again
//   The project's own page (admin.html) with header Authorization: Bearer <ADMIN_KEY>, a secret set in the Cloudflare
//   dashboard only (Settings, Variables and Secrets), never in this file:
//   GET  /admin/reqs    every request, newest change first      GET /admin/req?id=   one, with its messages
//   POST /admin/reply   {id, body, status}                       POST /admin/status   {id, status}
// Reminders for the plans (Ahmad, 8 Dec 2026): Web Push sent by this worker on a schedule, a Cron Trigger every 5 minutes
// set in the dashboard (Settings, Triggers: */5 * * * *). The VAPID key pair is made by the worker itself on first use
// and kept in D1 (table vapid): no secret is set by hand. One row per device (its push endpoint) in table push, with the
// device's time zone and its reminders; a row is deleted when the push service says the subscription is gone.
//   GET  /push/key                  -> {key}: the public key (base64url) the app subscribes with
//   POST /push/sub   {sub, tz, rem} sub: the browser's PushSubscription JSON; tz: IANA zone; rem: [{id, at:"HH:MM",
//                                   every (days), start, from ("YYYY-MM-DD": not before), title, body, url}]
//   POST /push/unsub {endpoint}
// What is kept: the endpoint and its keys, the zone, and each reminder's time and text (a wird's place). No name, no email.
// The sender's email is kept so the project can write to them; it is shown only to the admin page. Nothing is mailed to
// the sender.
// Mail to Ahmad (17 Dec 2026, Ahmad: the messages did not reach his own mailbox): a new request, and each new message from a
// sender, is mailed to the project's own address through Cloudflare Email Routing, with Reply-To the sender. It needs, in
// the dashboard only (no address is written in this file): a Send Email binding named MAIL (Settings, Bindings), and two
// plain variables MAIL_FROM (an address on mobin.app, e.g. noreply@mobin.app) and MAIL_TO (a destination address already
// verified in mobin.app's Email Routing). Without them nothing is mailed and the rest works as before.
// Sums are capped per report so that one bad report cannot swamp a day; they are counts, not proof.
// Deployed by hand in the Cloudflare dashboard (worker mobin-stats, D1 database mobin-stats bound as DB, Workers logs off):
// https://mobin-stats.a-shams.workers.dev — keep this file and the deployed code the same.
import { EmailMessage } from "cloudflare:email";
const ORIGINS = ["https://mobin.app", "https://www.mobin.app"];
const CAP = { n: 1, o: 50, p: 2000, s: 86400, rs: 200, rm: 86400, l: 400000 };
const EV_KEY = /^[a-z]{1,4}$|^c[.][A-Za-z0-9_-]{1,60}$/, EV_CAP = 100000, EV_MAX = 80;
const TYPES = ["dev", "edit", "bug"], STATES = ["new", "work", "done", "closed"], REQ_DAY = 300;
const ABC = "abcdefghijkmnpqrstuvwxyz23456789";
const rid = (n) => { const a = crypto.getRandomValues(new Uint8Array(n)); return [...a].map((x) => ABC[x % ABC.length]).join(""); };
const str = (x, n) => (typeof x === "string" ? x.trim().slice(0, n) : "");
const isMail = (m) => m.length > 4 && m.length < 200 && m.indexOf("@") > 0 && m.indexOf(" ") < 0 && m.lastIndexOf(".") > m.indexOf("@");
const COLS = { n: "devices", o: "opens", p: "pages", s: "view_s", rs: "sessions", rm: "recite_s", l: "letters" };

const cors = (req) => {
  const o = req.headers.get("Origin") || "";
  return { "Access-Control-Allow-Origin": ORIGINS.includes(o) ? o : ORIGINS[0], "Access-Control-Allow-Methods": "GET, POST, OPTIONS", "Access-Control-Allow-Headers": "Content-Type, Authorization, X-Key", "Vary": "Origin" };
};
const json = (req, body, status = 200) => new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json; charset=utf-8", "Cache-Control": "no-store", ...cors(req) } });
const day = (t) => new Date(t).toISOString().slice(0, 10);

async function ensureReq(db) {
await db.prepare("CREATE TABLE IF NOT EXISTS req (id TEXT PRIMARY KEY, k TEXT NOT NULL, t INTEGER NOT NULL, u INTEGER NOT NULL, type TEXT NOT NULL, title TEXT NOT NULL, email TEXT NOT NULL, name TEXT NOT NULL DEFAULT '', status TEXT NOT NULL DEFAULT 'new', env TEXT NOT NULL DEFAULT '', na INTEGER NOT NULL DEFAULT 1, nu INTEGER NOT NULL DEFAULT 0)").run();
await db.prepare("CREATE TABLE IF NOT EXISTS msg (n INTEGER PRIMARY KEY AUTOINCREMENT, rid TEXT NOT NULL, t INTEGER NOT NULL, who TEXT NOT NULL, body TEXT NOT NULL)").run();
}
const TYPE_AR = { dev: "طلب تطوير", edit: "طلب تعديل", bug: "مشكلة في التطبيق" };
const b64 = (t) => { const u = new TextEncoder().encode(t); let s = ""; for (let i = 0; i < u.length; i += 0x8000) s += String.fromCharCode(...u.subarray(i, i + 0x8000)); return btoa(s); };
const hdr = (t) => "=?UTF-8?B?" + b64(t.replace(/[\r\n]+/g, " ")) + "?=";
const safeMail = (m) => (isMail(m) && !/[\r\n<>",;]/.test(m) ? m : "");
async function mailAhmad(env, r, text, first) {   // best effort: a failure here never fails the request
  if (!env.MAIL || !env.MAIL_FROM || !env.MAIL_TO) return;
  try {
    const subject = `[مبين] ${first ? "" : "رد جديد: "}${TYPE_AR[r.type] || r.type}: ${r.title}`;
    const lines = [`النوع: ${TYPE_AR[r.type] || r.type}`, `العنوان: ${r.title}`, `من: ${r.name || "(بلا اسم)"} <${r.email}>`, `رقم الطلب: ${r.id}`];
    if (r.env) lines.push(`الجهاز: ${r.env}`);
    lines.push("", text, "", "للرد من صفحة الإدارة: https://mobin.app/admin.html", "(الرد على هذه الرسالة يذهب إلى بريد المرسل مباشرة، لا إلى صفحة طلبه.)");
    const from = env.MAIL_FROM, rt = safeMail(r.email);
    const raw = [`From: ${hdr("مبين – التواصل")} <${from}>`, `To: <${env.MAIL_TO}>`, ...(rt ? [`Reply-To: <${rt}>`] : []), `Subject: ${hdr(subject)}`,
      `Message-ID: <${r.id}.${Date.now()}@${from.split("@")[1]}>`, `Date: ${new Date().toUTCString()}`, "MIME-Version: 1.0",
      "Content-Type: text/plain; charset=UTF-8", "Content-Transfer-Encoding: base64", "", b64(lines.join("\n")).replace(/.{76}/g, "$&\r\n")].join("\r\n");
    await env.MAIL.send(new EmailMessage(from, env.MAIL_TO, raw));
  } catch (e) { console.log("mail failed: " + (e && e.message)); }
}
async function reqHandle(req, env, url, ctx) {
const db = env.DB, now = Date.now(), p = url.pathname;
await ensureReq(db);
const body = req.method === "POST" ? JSON.parse((await req.text()).slice(0, 12000) || "{}") : {};
const msgs = async (id) => (await db.prepare("SELECT t, who, body FROM msg WHERE rid = ? ORDER BY n").bind(id).all()).results || [];
if (p.startsWith("/admin/")) {
const auth = req.headers.get("Authorization") || "";
if (!env.ADMIN_KEY) return json(req, { ok: false, why: "no-admin-key" }, 503);
if (auth !== "Bearer " + env.ADMIN_KEY) return json(req, { ok: false, why: "auth" }, 401);
if (p === "/admin/reqs") return json(req, { reqs: (await db.prepare("SELECT id, t, u, type, title, email, name, status, na FROM req ORDER BY u DESC LIMIT 1000").all()).results || [] });
const id = str(url.searchParams.get("id") || body.id, 20);
const r = await db.prepare("SELECT * FROM req WHERE id = ?").bind(id).first();
if (!r) return json(req, { ok: false }, 404);
if (p === "/admin/req") { await db.prepare("UPDATE req SET na = 0 WHERE id = ?").bind(id).run(); delete r.k; return json(req, { req: r, msgs: await msgs(id) }); }
const st = STATES.includes(body.status) ? body.status : r.status;
if (p === "/admin/reply") {
const text = str(body.body, 8000); if (!text) return json(req, { ok: false }, 400);
await db.batch([db.prepare("INSERT INTO msg (rid, t, who, body) VALUES (?, ?, 'a', ?)").bind(id, now, text), db.prepare("UPDATE req SET u = ?, status = ?, nu = 1, na = 0 WHERE id = ?").bind(now, st, id)]);
return json(req, { ok: true });
}
if (p === "/admin/status") { await db.prepare("UPDATE req SET status = ?, u = ? WHERE id = ?").bind(st, now, id).run(); return json(req, { ok: true }); }
return json(req, { ok: false }, 404);
}
if (!ORIGINS.includes(req.headers.get("Origin") || "")) return json(req, { ok: false }, 403);
if (p === "/req" && req.method === "POST") {
const type = TYPES.includes(body.type) ? body.type : "", title = str(body.title, 150), text = str(body.body, 8000), email = str(body.email, 200), name = str(body.name, 80), envs = str(body.env, 600);
if (body.hp) return json(req, { ok: true, id: "x", key: "x" });
if (!type || !title || !text || !isMail(email)) return json(req, { ok: false, why: "fields" }, 400);
const today = (await db.prepare("SELECT COUNT(*) AS c FROM req WHERE t > ?").bind(now - 864e5).first()).c;
if (today >= REQ_DAY) return json(req, { ok: false, why: "busy" }, 429);
const id = rid(8), k = rid(20);
await db.batch([db.prepare("INSERT INTO req (id, k, t, u, type, title, email, name, env) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)").bind(id, k, now, now, type, title, email, name, envs), db.prepare("INSERT INTO msg (rid, t, who, body) VALUES (?, ?, 'u', ?)").bind(id, now, text)]);
ctx.waitUntil(mailAhmad(env, { id, type, title, email, name, env: envs }, text, true));
return json(req, { ok: true, id, key: k });
}
const id = str(url.searchParams.get("id") || body.id, 20), key = req.headers.get("X-Key") || "";
const r = await db.prepare("SELECT * FROM req WHERE id = ?").bind(id).first();
if (!r || !key || r.k !== key) return json(req, { ok: false }, 404);
if (p === "/req" && req.method === "GET") {
if (r.nu) await db.prepare("UPDATE req SET nu = 0 WHERE id = ?").bind(id).run();
return json(req, { req: { id: r.id, t: r.t, u: r.u, type: r.type, title: r.title, name: r.name, status: r.status }, msgs: await msgs(id) });
}
if (p === "/req/msg" && req.method === "POST") {
const text = str(body.body, 8000); if (!text) return json(req, { ok: false }, 400);
const n = (await db.prepare("SELECT COUNT(*) AS c FROM msg WHERE rid = ?").bind(id).first()).c;
if (n >= 100) return json(req, { ok: false, why: "busy" }, 429);
await db.batch([db.prepare("INSERT INTO msg (rid, t, who, body) VALUES (?, ?, 'u', ?)").bind(id, now, text), db.prepare("UPDATE req SET u = ?, na = 1, status = CASE WHEN status = 'closed' THEN 'new' ELSE status END WHERE id = ?").bind(now, id)]);
ctx.waitUntil(mailAhmad(env, r, text, false));
return json(req, { ok: true });
}
return json(req, { ok: false }, 404);
}
// ——— reminders (Web Push: RFC 8291 aes128gcm, with VAPID, RFC 8292)
const PUSH_HOST = /^(fcm\.googleapis\.com|updates\.push\.services\.mozilla\.com|web\.push\.apple\.com|[a-z0-9-]+\.notify\.windows\.com)$/;
const PUSH_RUN = 40;   // sends in one run at most (a Worker's subrequests are limited); the rest go in the next runs
const te = new TextEncoder();
const b64u = (buf) => btoa(String.fromCharCode(...new Uint8Array(buf))).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
const unb64u = (x) => Uint8Array.from(atob(x.replace(/-/g, "+").replace(/_/g, "/") + "=".repeat((4 - (x.length % 4)) % 4)), (c) => c.charCodeAt(0));
const cat = (...a) => { const o = new Uint8Array(a.reduce((n, x) => n + x.length, 0)); let i = 0; for (const x of a) { o.set(x, i); i += x.length; } return o; };
async function ensurePush(db) {
  await db.prepare("CREATE TABLE IF NOT EXISTS vapid (id INTEGER PRIMARY KEY, pub TEXT NOT NULL, priv TEXT NOT NULL)").run();
  await db.prepare("CREATE TABLE IF NOT EXISTS push (endpoint TEXT PRIMARY KEY, p256dh TEXT NOT NULL, auth TEXT NOT NULL, tz TEXT NOT NULL, rem TEXT NOT NULL, u INTEGER NOT NULL)").run();
}
async function vapid(db) {
  let r = await db.prepare("SELECT pub, priv FROM vapid WHERE id = 1").first();
  if (!r) {
    const k = await crypto.subtle.generateKey({ name: "ECDSA", namedCurve: "P-256" }, true, ["sign", "verify"]);
    await db.prepare("INSERT OR IGNORE INTO vapid (id, pub, priv) VALUES (1, ?, ?)").bind(b64u(await crypto.subtle.exportKey("raw", k.publicKey)), JSON.stringify(await crypto.subtle.exportKey("jwk", k.privateKey))).run();
    r = await db.prepare("SELECT pub, priv FROM vapid WHERE id = 1").first();
  }
  return { pub: r.pub, key: await crypto.subtle.importKey("jwk", JSON.parse(r.priv), { name: "ECDSA", namedCurve: "P-256" }, false, ["sign"]) };
}
async function vapidAuth(v, endpoint) {
  const enc = (o) => b64u(te.encode(JSON.stringify(o)));
  const unsigned = enc({ typ: "JWT", alg: "ES256" }) + "." + enc({ aud: new URL(endpoint).origin, exp: Math.floor(Date.now() / 1000) + 12 * 3600, sub: "https://mobin.app" });
  const sig = await crypto.subtle.sign({ name: "ECDSA", hash: "SHA-256" }, v.key, te.encode(unsigned));
  return `vapid t=${unsigned}.${b64u(sig)}, k=${v.pub}`;
}
async function hkdf(salt, ikm, info, len) {
  const k = await crypto.subtle.importKey("raw", ikm, "HKDF", false, ["deriveBits"]);
  return new Uint8Array(await crypto.subtle.deriveBits({ name: "HKDF", hash: "SHA-256", salt, info }, k, len * 8));
}
async function pushEncrypt(p256dh, authSecret, text) {
  const ua = unb64u(p256dh), auth = unb64u(authSecret);
  const as = await crypto.subtle.generateKey({ name: "ECDH", namedCurve: "P-256" }, true, ["deriveBits"]);
  const asPub = new Uint8Array(await crypto.subtle.exportKey("raw", as.publicKey));
  const uaKey = await crypto.subtle.importKey("raw", ua, { name: "ECDH", namedCurve: "P-256" }, false, []);
  const shared = new Uint8Array(await crypto.subtle.deriveBits({ name: "ECDH", public: uaKey }, as.privateKey, 256));
  const ikm = await hkdf(auth, shared, cat(te.encode("WebPush: info\0"), ua, asPub), 32);
  const salt = crypto.getRandomValues(new Uint8Array(16));
  const cek = await hkdf(salt, ikm, te.encode("Content-Encoding: aes128gcm\0"), 16), nonce = await hkdf(salt, ikm, te.encode("Content-Encoding: nonce\0"), 12);
  const key = await crypto.subtle.importKey("raw", cek, "AES-GCM", false, ["encrypt"]);
  const ct = new Uint8Array(await crypto.subtle.encrypt({ name: "AES-GCM", iv: nonce }, key, cat(te.encode(text), new Uint8Array([2]))));
  const head = new Uint8Array(21); head.set(salt); new DataView(head.buffer).setUint32(16, 4096); head[20] = 65;
  return cat(head, asPub, ct);
}
async function pushSend(v, row, msg) {
  const r = await fetch(row.endpoint, { method: "POST", headers: { Authorization: await vapidAuth(v, row.endpoint), TTL: "43200", Urgency: "normal", "Content-Encoding": "aes128gcm", "Content-Type": "application/octet-stream" }, body: await pushEncrypt(row.p256dh, row.auth, JSON.stringify(msg)) });
  return r.status;
}
const DATE = /^\d{4}-\d{2}-\d{2}$/;
const localNow = (t, tz) => { const p = Object.fromEntries(new Intl.DateTimeFormat("en-CA", { timeZone: tz, year: "numeric", month: "2-digit", day: "2-digit", hour: "2-digit", minute: "2-digit", hourCycle: "h23" }).formatToParts(t).map((x) => [x.type, x.value])); return { date: `${p.year}-${p.month}-${p.day}`, min: +p.hour * 60 + +p.minute }; };
const okZone = (tz) => { try { new Intl.DateTimeFormat("en", { timeZone: tz }); return !!tz; } catch (e) { return false; } };
async function pushHandle(req, env, url) {
  const db = env.DB; await ensurePush(db);
  if (req.method === "GET" && url.pathname === "/push/key") return json(req, { key: (await vapid(db)).pub });
  if (!ORIGINS.includes(req.headers.get("Origin") || "") || req.method !== "POST") return json(req, { ok: false }, 403);
  const text = await req.text(); if (text.length > 12000) return json(req, { ok: false }, 413);
  const b = JSON.parse(text || "{}");
  if (url.pathname === "/push/unsub") { await db.prepare("DELETE FROM push WHERE endpoint = ?").bind(str(b.endpoint, 1000)).run(); return json(req, { ok: true }); }
  if (url.pathname !== "/push/sub") return json(req, { ok: false }, 404);
  const sub = b.sub || {}, endpoint = str(sub.endpoint, 1000), keys = sub.keys || {}, p256dh = str(keys.p256dh, 200), auth = str(keys.auth, 100), tz = str(b.tz, 64);
  let host = ""; try { host = new URL(endpoint).hostname; } catch (e) {}
  if (!endpoint.startsWith("https://") || !PUSH_HOST.test(host) || !p256dh || !auth || !okZone(tz)) return json(req, { ok: false, why: "fields" }, 400);
  const old = await db.prepare("SELECT rem FROM push WHERE endpoint = ?").bind(endpoint).first(), sent = {};
  if (old) try { JSON.parse(old.rem).forEach((r) => { if (r.sent) sent[r.id] = r.sent; }); } catch (e) {}
  const rem = (Array.isArray(b.rem) ? b.rem : []).slice(0, 12).map((r) => ({ id: str(r.id, 24), at: /^\d\d:\d\d$/.test(r.at) ? r.at : "", every: Math.max(1, Math.min(30, Math.floor(Number(r.every) || 1))),
    start: DATE.test(r.start) ? r.start : "", from: DATE.test(r.from) ? r.from : "", title: str(r.title, 80), body: str(r.body, 300), url: /^(\.\/|#)/.test(r.url || "") ? str(r.url, 200) : "./" })).filter((r) => r.id && r.at && r.title);
  rem.forEach((r) => { if (sent[r.id]) r.sent = sent[r.id]; });
  if (!old && (await db.prepare("SELECT COUNT(*) AS c FROM push").first()).c >= 50000) return json(req, { ok: false, why: "busy" }, 429);
  await db.prepare("INSERT INTO push (endpoint, p256dh, auth, tz, rem, u) VALUES (?, ?, ?, ?, ?, ?) ON CONFLICT(endpoint) DO UPDATE SET p256dh = excluded.p256dh, auth = excluded.auth, tz = excluded.tz, rem = excluded.rem, u = excluded.u")
    .bind(endpoint, p256dh, auth, tz, JSON.stringify(rem), Date.now()).run();
  return json(req, { ok: true, n: rem.length });
}
// every 5 minutes: each reminder whose time came in the last 15 minutes and was not yet sent today, on that device's calendar
async function pushRun(env) {
  const db = env.DB; await ensurePush(db);
  const rows = (await db.prepare("SELECT * FROM push WHERE rem != '[]'").all()).results || []; if (!rows.length) return;
  const v = await vapid(db), now = Date.now(); let n = 0;
  for (const row of rows) {
    if (n >= PUSH_RUN) break;
    let rem; try { rem = JSON.parse(row.rem); } catch (e) { continue; }
    const loc = localNow(now, row.tz); let changed = false, gone = false;
    for (const r of rem) {
      if (n >= PUSH_RUN) break;
      const [h, m] = r.at.split(":").map(Number), late = (loc.min - (h * 60 + m) + 1440) % 1440;
      if (late >= 15 || r.sent === loc.date || (r.from && loc.date < r.from) || (r.start && loc.date < r.start)) continue;
      if (r.start && r.every > 1 && Math.round((Date.parse(loc.date) - Date.parse(r.start)) / 864e5) % r.every) continue;
      n += 1; const st = await pushSend(v, row, { title: r.title, body: r.body, url: r.url, tag: r.id });
      if (st === 404 || st === 410) { gone = true; break; }
      if (st < 300) { r.sent = loc.date; changed = true; }
    }
    if (gone) await db.prepare("DELETE FROM push WHERE endpoint = ?").bind(row.endpoint).run();
    else if (changed) await db.prepare("UPDATE push SET rem = ? WHERE endpoint = ?").bind(JSON.stringify(rem), row.endpoint).run();
  }
}
async function ensure(db) {
  await db.prepare("CREATE TABLE IF NOT EXISTS ev (d TEXT NOT NULL, k TEXT NOT NULL, n INTEGER NOT NULL DEFAULT 0, PRIMARY KEY (d, k))").run();
  await db.prepare("CREATE TABLE IF NOT EXISTS days (d TEXT PRIMARY KEY, devices INTEGER NOT NULL DEFAULT 0, opens INTEGER NOT NULL DEFAULT 0, pages INTEGER NOT NULL DEFAULT 0, view_s INTEGER NOT NULL DEFAULT 0, sessions INTEGER NOT NULL DEFAULT 0, recite_s INTEGER NOT NULL DEFAULT 0, letters INTEGER NOT NULL DEFAULT 0)").run();
}

export default {
  async fetch(req, env, ctx) {
    const url = new URL(req.url);
    if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: cors(req) });
    try {
      if (url.pathname === "/req" || url.pathname.startsWith("/req/") || url.pathname.startsWith("/admin/")) return await reqHandle(req, env, url, ctx);
      if (url.pathname.startsWith("/push/")) return await pushHandle(req, env, url);
      if (req.method === "POST" && url.pathname === "/hit") {
        if (!ORIGINS.includes(req.headers.get("Origin") || "")) return json(req, { ok: false }, 403);
        const text = await req.text();
        if (text.length > 2000) return json(req, { ok: false }, 413);
        const b = JSON.parse(text), now = Date.now();
        // the reader's own date, if it is within a day of ours (time zones); otherwise ours
        const d = [day(now - 864e5), day(now), day(now + 864e5)].includes(b.d) ? b.d : day(now);
        const v = {};
        for (const k of Object.keys(CAP)) { const x = Math.floor(Number(b[k]) || 0); v[k] = Math.max(0, Math.min(CAP[k], x)); }
        const ev = Object.entries(b.e && typeof b.e === "object" ? b.e : {}).filter(([k]) => EV_KEY.test(k)).slice(0, EV_MAX)
          .map(([k, x]) => [k, Math.max(0, Math.min(EV_CAP, Math.floor(Number(x) || 0)))]).filter(([, x]) => x > 0);
        if (!Object.values(v).some(Boolean) && !ev.length) return json(req, { ok: true });
        await ensure(env.DB);
        const cols = Object.keys(CAP).map((k) => COLS[k]);
        await env.DB.batch([
          env.DB.prepare(`INSERT INTO days (d, ${cols.join(", ")}) VALUES (?, ${cols.map(() => "?").join(", ")}) ON CONFLICT(d) DO UPDATE SET ${cols.map((c) => `${c} = ${c} + excluded.${c}`).join(", ")}`)
            .bind(d, ...Object.keys(CAP).map((k) => v[k])),
          ...ev.map(([k, x]) => env.DB.prepare("INSERT INTO ev (d, k, n) VALUES (?, ?, ?) ON CONFLICT(d, k) DO UPDATE SET n = n + excluded.n").bind(d, k, x)),
        ]);
        return json(req, { ok: true });
      }
      if (req.method === "GET" && url.pathname === "/stats") {
        const n = Math.max(1, Math.min(400, parseInt(url.searchParams.get("days") || "90", 10) || 90));
        await ensure(env.DB);
        const r = await env.DB.prepare("SELECT * FROM days ORDER BY d DESC LIMIT ?").bind(n).all();
        const e = await env.DB.prepare("SELECT d, k, n FROM ev WHERE d IN (SELECT d FROM days ORDER BY d DESC LIMIT ?)").bind(n).all();
        return json(req, { days: r.results || [], ev: e.results || [] });
      }
      return json(req, { ok: false }, 404);
    } catch (e) {
      return json(req, { ok: false }, 400);
    }
  },
  async scheduled(event, env, ctx) { ctx.waitUntil(pushRun(env)); },
};
