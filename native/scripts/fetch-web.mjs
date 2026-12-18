#!/usr/bin/env node
/* يبني native/www من موقع mobin.app المنشور: الصفحة نفسها وكل ما يُحفظ للعمل دون اتصال (data/offline.json)،
   فيكون في التطبيق ما على الموقع بالضبط، ويعمل المصحف ومحتواه دون إنترنت.

   ما يُنزَّل: ملفات public/ المحفوظة في المستودع، وما في data/offline.json (صفحات المصحف وفهارسه ومحتوى المشاريع)،
   وما يُبنى وقت النشر (version.json، quranlab-key.js، splash-line.svg)، وخطوط Google التي تطلبها الصفحة.
   ثم يُحقن في رأس index.html: native-config.js (من native/mobin.ios.json) وnative-bridge.js.

   الاستعمال: node scripts/fetch-web.mjs [--site https://mobin.app] [--skip pack1,pack2]
*/
import { execFileSync } from "node:child_process";
import { mkdir, writeFile, readFile, copyFile, rm, stat } from "node:fs/promises";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const here = dirname(fileURLToPath(import.meta.url));
const native = resolve(here, "..");
const repo = resolve(native, "..");
const out = join(native, "www");
const args = process.argv.slice(2);
const opt = (k, d) => { const i = args.indexOf(k); return i >= 0 ? args[i + 1] : d; };
const SITE = opt("--site", "https://mobin.app").replace(/\/+$/, "") + "/";
// The 1405 print is a view a reader may choose (229 MB of pages): left to the network unless asked for with --skip ""
const SKIP = new Set(String(opt("--skip", "mushaf-1405")).split(",").filter(Boolean));
const UA = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1";
const NOT_IN_APP = new Set(["admin.html", "stats.html", "CNAME", "sw.js"]);

let firstErr = "";
async function get(url, tries = 7) {
  for (let i = 1; ; i++) {
    try {
      const r = await fetch(url, { headers: { "User-Agent": UA }, redirect: "follow" });
      if (r.status === 404) return null;
      if (r.status === 429) { const wait = Math.min(60, +r.headers.get("retry-after") || 5 * i); await new Promise((res) => setTimeout(res, wait * 1000)); throw new Error("HTTP 429"); }
      if (!r.ok) throw new Error("HTTP " + r.status);
      return Buffer.from(await r.arrayBuffer());
    } catch (e) {
      if (i >= tries) { firstErr = firstErr || url + ": " + e.message; throw new Error(url + ": " + e.message); }
      await new Promise((res) => setTimeout(res, 1000 * i * i));
    }
  }
}
async function put(rel, buf) { const p = join(out, rel); await mkdir(dirname(p), { recursive: true }); await writeFile(p, buf); }

await rm(out, { recursive: true, force: true });
await mkdir(out, { recursive: true });

// 1. what to bring
const files = new Set();
const tracked = execFileSync("git", ["ls-files", "public"], { cwd: repo, encoding: "utf8" }).split("\n").filter(Boolean);
for (const f of tracked) { const rel = f.replace(/^public\//, ""); if (!NOT_IN_APP.has(rel)) files.add(rel); }
["index.html", "version.json", "quranlab-key.js", "splash-line.svg", "data/offline.json"].forEach((f) => files.add(f));
const offline = JSON.parse((await get(SITE + "data/offline.json")).toString("utf8"));
const packSizes = {};
for (const [pack, p] of Object.entries(offline.packs)) {
  if (SKIP.has(pack)) continue;
  packSizes[pack] = [Object.keys(p.files).length, p.bytes];
  Object.keys(p.files).forEach((f) => files.add(f));
}

// 2. bring it, 10 at a time (GitHub Pages turns many at once away)
const list = [...files], missing = [];
let failed = [], done = 0, bytes = 0;
async function pass(items, width) {
  let next = 0; const bad = [];
  await Promise.all(Array.from({ length: width }, async () => {
    while (next < items.length) {
      const rel = items[next++];
      try {
        const buf = await get(SITE + rel.split("/").map(encodeURIComponent).join("/"));
        if (!buf) missing.push(rel); else { await put(rel, buf); bytes += buf.length; }
      } catch (e) { bad.push(rel); }
      if (++done % 500 === 0) console.log(`  ${done}/${list.length}`);
    }
  }));
  return bad;
}
failed = await pass(list, 10);
// what the site turned away (HTTP 429): again after a pause, fewer at a time
for (let round = 1; failed.length && round <= 3; round++) {
  console.log(`retrying ${failed.length} files (round ${round}) after a pause`);
  await new Promise((res) => setTimeout(res, 45000 * round));
  failed = await pass(failed, 3);
}
for (const must of ["index.html", "data/meta.json"]) {
  try { await stat(join(out, must)); } catch (e) { throw new Error("missing " + must + " from " + SITE); }
}

// 3. Google Fonts inside the app, so the text keeps its look without a connection
let html = (await readFile(join(out, "index.html"), "utf8"));
const fontLinks = [...html.matchAll(/https:\/\/fonts\.googleapis\.com\/css2\?[^"']+/g)].map((m) => m[0].replace(/&amp;/g, "&"));
let fi = 0;
for (const link of new Set(fontLinks)) {
  try {
    let css = (await get(link)).toString("utf8");
    const urls = [...new Set([...css.matchAll(/url\((https:\/\/fonts\.gstatic\.com\/[^)]+)\)/g)].map((m) => m[1]))];
    for (const u of urls) {
      const name = "fonts/" + u.replace(/^https:\/\/fonts\.gstatic\.com\//, "").replace(/[^A-Za-z0-9._-]+/g, "_");
      await put(name, await get(u)); css = css.split(u).join(name.replace(/^fonts\//, ""));
    }
    const cssName = `fonts/fonts-${++fi}.css`;
    await put(cssName, Buffer.from(css));
    html = html.split(link.replace(/&/g, "&amp;")).join(cssName).split(link).join(cssName);
    console.log(`fonts: ${urls.length} files from ${link.slice(0, 80)}…`);
  } catch (e) { console.warn("::warning::fonts not bundled (" + e.message + "); the app takes them online"); }
}

// 4. the bridge and its settings, first thing in <head>
const conf = JSON.parse(await readFile(join(native, "mobin.ios.json"), "utf8"));
const ver = await readFile(join(out, "version.json"), "utf8").then((t) => JSON.parse(t).v).catch(() => "");
const cfg = { googleIosClientId: process.env.GOOGLE_IOS_CLIENT_ID || conf.googleIosClientId || "", built: new Date().toISOString(), site: SITE, web: ver };
await put("native-config.js", Buffer.from("window.MOBIN_NATIVE=" + JSON.stringify(cfg) + ";\n"));
await copyFile(join(native, "web", "native-bridge.js"), join(out, "native-bridge.js"));
const inject = '\n<script src="native-config.js"></script>\n<script src="native-bridge.js"></script>';
const at = html.search(/<meta charset[^>]*>/i);
if (at >= 0) html = html.replace(/(<meta charset[^>]*>)/i, "$1" + inject);
else if (/<head>/i.test(html)) html = html.replace(/<head>/i, "<head>" + inject);
else throw new Error("index.html has no <head>");
await writeFile(join(out, "index.html"), html);

// 5. what came
const mb = (b) => (b / 1048576).toFixed(1) + " MB";
console.log(`site: ${SITE}  build: ${ver || "?"}`);
for (const [k, [n, b]] of Object.entries(packSizes)) console.log(`  pack ${k}: ${n} files, ${mb(b)}`);
console.log(`brought ${list.length - missing.length - failed.length} of ${list.length} files, ${mb(bytes)}`);
if (missing.length) console.log(`::notice::${missing.length} files not on the site (left to the network): ${missing.slice(0, 15).join(", ")}${missing.length > 15 ? " …" : ""}`);
console.log(`skipped packs: ${[...SKIP].join(", ") || "none"}`);
if (failed.length) { console.log("first error: " + firstErr); console.log(`::error::${failed.length} files failed: ${failed.slice(0, 15).join(", ")}`); process.exit(1); }
