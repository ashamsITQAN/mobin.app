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
// The sender's email is kept so the project can write to them; it is shown only to the admin page. No email is sent.
// Sums are capped per report so that one bad report cannot swamp a day; they are counts, not proof.
// Deployed by hand in the Cloudflare dashboard (worker mobin-stats, D1 database mobin-stats bound as DB, Workers logs off):
// https://mobin-stats.a-shams.workers.dev — keep this file and the deployed code the same.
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
async function reqHandle(req, env, url) {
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
return json(req, { ok: true });
}
return json(req, { ok: false }, 404);
}
async function ensure(db) {
  await db.prepare("CREATE TABLE IF NOT EXISTS ev (d TEXT NOT NULL, k TEXT NOT NULL, n INTEGER NOT NULL DEFAULT 0, PRIMARY KEY (d, k))").run();
  await db.prepare("CREATE TABLE IF NOT EXISTS days (d TEXT PRIMARY KEY, devices INTEGER NOT NULL DEFAULT 0, opens INTEGER NOT NULL DEFAULT 0, pages INTEGER NOT NULL DEFAULT 0, view_s INTEGER NOT NULL DEFAULT 0, sessions INTEGER NOT NULL DEFAULT 0, recite_s INTEGER NOT NULL DEFAULT 0, letters INTEGER NOT NULL DEFAULT 0)").run();
}

export default {
  async fetch(req, env) {
    const url = new URL(req.url);
    if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: cors(req) });
    try {
      if (url.pathname === "/req" || url.pathname.startsWith("/req/") || url.pathname.startsWith("/admin/")) return await reqHandle(req, env, url);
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
};
