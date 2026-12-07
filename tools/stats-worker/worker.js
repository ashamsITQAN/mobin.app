// «مبين» usage counter: a Cloudflare Worker with one D1 database bound as DB.
// It keeps one row per day of plain sums, and nothing that tells one reader from another: no id, no address, no page names.
//   POST /hit    body (text/plain JSON): {d:"YYYY-MM-DD", n:0|1, o, p, s, rs, rm, l}
//                n: this device's first report of the day   o: app opens   p: pages read   s: seconds the app was in view
//                rs: recitation sessions   rm: seconds of recitation   l: letters recited
//                e: {key: count} the day's other counts (ayat heard, shares, notes, tags, views of each content...):
//                   short names of letters, or c.<content id>; see the app's STAT_EV
//   GET  /stats?days=90   the daily sums, newest first, and the other counts of those days, for the statistics page
// Sums are capped per report so that one bad report cannot swamp a day; they are counts, not proof.
// Deployed by hand in the Cloudflare dashboard (worker mobin-stats, D1 database mobin-stats bound as DB, Workers logs off):
// https://mobin-stats.a-shams.workers.dev — keep this file and the deployed code the same.
const ORIGINS = ["https://mobin.app", "https://www.mobin.app"];
const CAP = { n: 1, o: 50, p: 2000, s: 86400, rs: 200, rm: 86400, l: 400000 };
const EV_KEY = /^[a-z]{1,4}$|^c[.][A-Za-z0-9_-]{1,60}$/, EV_CAP = 100000, EV_MAX = 80;
const COLS = { n: "devices", o: "opens", p: "pages", s: "view_s", rs: "sessions", rm: "recite_s", l: "letters" };

const cors = (req) => {
  const o = req.headers.get("Origin") || "";
  return { "Access-Control-Allow-Origin": ORIGINS.includes(o) ? o : ORIGINS[0], "Access-Control-Allow-Methods": "GET, POST, OPTIONS", "Access-Control-Allow-Headers": "Content-Type", "Vary": "Origin" };
};
const json = (req, body, status = 200) => new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json; charset=utf-8", "Cache-Control": "no-store", ...cors(req) } });
const day = (t) => new Date(t).toISOString().slice(0, 10);

async function ensure(db) {
  await db.prepare("CREATE TABLE IF NOT EXISTS ev (d TEXT NOT NULL, k TEXT NOT NULL, n INTEGER NOT NULL DEFAULT 0, PRIMARY KEY (d, k))").run();
  await db.prepare("CREATE TABLE IF NOT EXISTS days (d TEXT PRIMARY KEY, devices INTEGER NOT NULL DEFAULT 0, opens INTEGER NOT NULL DEFAULT 0, pages INTEGER NOT NULL DEFAULT 0, view_s INTEGER NOT NULL DEFAULT 0, sessions INTEGER NOT NULL DEFAULT 0, recite_s INTEGER NOT NULL DEFAULT 0, letters INTEGER NOT NULL DEFAULT 0)").run();
}

export default {
  async fetch(req, env) {
    const url = new URL(req.url);
    if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: cors(req) });
    try {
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
