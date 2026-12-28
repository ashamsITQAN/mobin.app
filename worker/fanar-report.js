// A small Cloudflare Worker that sends Mobin's "report a mistake" to Fanar (Ahmad, 17 Dec 2026).
// Fanar's new public endpoint POST {api}/issue-reports/ takes the report from the app, not from a Fanar account:
// the app is the sender and must send its API key (X-API-Key). A key must never sit in the page (anyone could read it),
// so the page sends the report here and this worker adds the key, kept as a secret in the Cloudflare dashboard.
//   POST /issue-reports/  ->  https://api.cms.itqan.dev/issue-reports/   (body and answer passed as they are)
//   GET  /recitations/…   ->  the same path in Fanar, with the key (28 Dec 2026, Ahmad: Fanar should know Mobin's use of
//                             its content, with the same key). Fanar then names the app in the sound files' addresses (c=).
//                             Reading only; if this fails, the page asks Fanar itself without a key.
// Docs: https://staging-docs-cms-itqan-dev.pages.dev/docs/guides/issue-reports/
// Set up by hand in the Cloudflare dashboard: a worker named mobin-fanar-report with this code, and a secret
// FANAR_API_KEY (Settings → Variables and Secrets; the key from cms.itqan.dev → API Keys). Keep this file and the
// deployed code the same. It stores nothing and logs nothing.
const ORIGINS = ["https://mobin.app", "https://ashamsitqan.github.io"];
const FANAR = "https://api.cms.itqan.dev", TARGET = FANAR + "/issue-reports/";
const PASS = ["content-type", "accept-language", "x-external-user-id", "x-client-version"];

export default {
  async fetch(req, env) {
    const origin = req.headers.get("Origin") || "";
    const cors = ORIGINS.includes(origin) ? {
      "Access-Control-Allow-Origin": origin, "Vary": "Origin",
      "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
      "Access-Control-Allow-Headers": PASS.join(", "), "Access-Control-Max-Age": "86400",
      "Access-Control-Expose-Headers": "retry-after",
    } : null;
    if (!cors) return new Response("origin not allowed", { status: 403 });
    if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: cors });
    const json = { ...cors, "Content-Type": "application/json" };
    const url = new URL(req.url), read = req.method === "GET" && /^\/recitations\/(\d+\/)?$/.test(url.pathname);
    if (!read && (req.method !== "POST" || url.pathname !== "/issue-reports/"))
      return new Response(JSON.stringify({ error_name: "not_found", message: "not found", extra: null }), { status: 404, headers: json });
    if (!env.FANAR_API_KEY)
      return new Response(JSON.stringify({ error_name: "no_key", message: "FANAR_API_KEY is not set on the worker", extra: null }), { status: 503, headers: json });

    if (read) {
      const ask = new Headers({ "X-API-Key": env.FANAR_API_KEY, "X-Client-Name": "mobin" });
      const lang = req.headers.get("Accept-Language"); if (lang) ask.set("Accept-Language", lang);
      const got = await fetch(FANAR + url.pathname + url.search, { headers: ask });
      const back = new Headers({ ...cors, "Content-Type": got.headers.get("Content-Type") || "application/json" });
      for (const k of ["Cache-Control", "Retry-After"]) { const v = got.headers.get(k); if (v) back.set(k, v); }
      back.set("Vary", "Origin, Accept-Language");
      return new Response(got.body, { status: got.status, headers: back });
    }

    const headers = new Headers({ "X-API-Key": env.FANAR_API_KEY, "X-Client-Name": "mobin" });
    for (const k of PASS) { const v = req.headers.get(k); if (v) headers.set(k, v); }
    const body = await req.text();
    if (body.length > 16000) return new Response(JSON.stringify({ error_name: "validation_error", message: "too long", extra: null }), { status: 400, headers: json });
    const res = await fetch(TARGET, { method: "POST", headers, body });
    const out = new Headers({ "Content-Type": res.headers.get("Content-Type") || "application/json" });
    const ra = res.headers.get("Retry-After"); if (ra) out.set("Retry-After", ra);
    for (const [k, v] of Object.entries(cors)) out.set(k, v);
    return new Response(res.body, { status: res.status, headers: out });
  },
};
