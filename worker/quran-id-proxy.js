// A small Cloudflare Worker that lets mobin.app talk to Quran ID from the browser (Ahmad, 16 Dec 2026).
// Quran Foundation's servers do not answer the browser across origins (the trial page got "Failed to fetch"),
// so this passes the same requests on and adds the CORS headers. It holds no secret: Mobin uses a public client
// with PKCE, so a stolen request is worth nothing without the code verifier kept in the reader's own tab.
//   POST /{env}/token        -> {oauth}/oauth2/token   (code exchange and refresh)
//   POST /{env}/revoke       -> {oauth}/oauth2/revoke
//   ANY  /{env}/auth/...     -> {api}/auth/...         (User APIs: bookmarks, notes, reading sessions ...)
// {env} is "prelive" or "prod". Only the origins below may use it.
const ORIGINS = ["https://mobin.app", "https://ashamsitqan.github.io"];
const HOSTS = {
  prelive: { oauth: "https://prelive-oauth2.quran.foundation", api: "https://apis-prelive.quran.foundation" },
  prod: { oauth: "https://oauth2.quran.foundation", api: "https://apis.quran.foundation" },
};
const PASS = ["content-type", "x-auth-token", "x-client-id", "accept", "if-none-match"];

export default {
  async fetch(req) {
    const origin = req.headers.get("Origin") || "";
    const cors = ORIGINS.includes(origin) ? {
      "Access-Control-Allow-Origin": origin, "Vary": "Origin",
      "Access-Control-Allow-Methods": "GET, POST, PUT, PATCH, DELETE, OPTIONS",
      "Access-Control-Allow-Headers": PASS.join(", "), "Access-Control-Max-Age": "86400",
      "Access-Control-Expose-Headers": "x-qf-error-code, etag",
    } : null;
    if (!cors) return new Response("origin not allowed", { status: 403 });
    if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: cors });

    const u = new URL(req.url), [, env, ...rest] = u.pathname.split("/"), h = HOSTS[env], tail = rest.join("/");
    let target;
    if (h && (tail === "token" || tail === "revoke") && req.method === "POST") target = h.oauth + "/oauth2/" + tail;
    else if (h && tail.startsWith("auth/")) target = h.api + "/" + tail + u.search;
    if (!target) return new Response("not found", { status: 404, headers: cors });

    const headers = new Headers();
    for (const k of PASS) { const v = req.headers.get(k); if (v) headers.set(k, v); }
    const res = await fetch(target, { method: req.method, headers, body: ["GET", "HEAD"].includes(req.method) ? undefined : await req.arrayBuffer() });
    const out = new Headers(res.headers);
    for (const [k, v] of Object.entries(cors)) out.set(k, v);
    out.delete("set-cookie");
    return new Response(res.body, { status: res.status, headers: out });
  },
};
