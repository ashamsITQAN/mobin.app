// «تعرّف على مبين»: writes public/about.html from article.md beside it, then the landing page (its list of sections).
// npm i markdown-it (anywhere node finds it), then: node tools/article/build.js
// article.md is the text as Ahmad posts it in Itqan's community; SITE changes the few words that speak to that community.
const fs = require("fs"), path = require("path"), M = require("markdown-it")({ html: false });
const pub = path.join(__dirname, "../../public"), src = fs.readFileSync(path.join(__dirname, "article.md"), "utf8");
const SITE = [
  [/قبل نحو شهر نشرت هنا (\[[^\]]*\]\([^)]*\))، وكان نسخة تجريبية تُفتح من المتصفح\. اليوم صار اسمه «مبين»، وهو/, "بدأ «مبين» باسم «اقرأ»، نسخةً تجريبية تُفتح من المتصفح، ورويت قصته في مجتمع إتقان: $1. ثم صار اسمه «مبين»، وهو"],
  ["بدأ من تعليقاتكم", "بدأ من تعليقات إخوتي هناك"],
  ["خرجت من هذا المجتمع", "خرجت من مجتمع إتقان"],
  ["وأكرر هنا ما قلته في المقال الأول: ما يعرضه", "وتنبيه مهم: ما يعرضه"],
  ["إخوة هذا المجتمع", "إخوة مجتمع إتقان"],
  ["وانقدوه كما نقدتم أول نسخة", "وانقدوه"],
  ["اكتبوا هنا، أو من داخل التطبيق", "اكتبوا لي من داخل التطبيق"],
  ["واكتبوا لي هنا أو من «تواصل معنا»", "واكتبوا لي من «تواصل معنا»"],
  ['@"Quran Lab"#1864', "[Quran Lab](https://quranlab.ai)"],
  [/\*\*في هذا المقال:\*\*.*\n/, "@@TOC@@\n"],
];
let s = src.replace(/^# .*\n+/, "");
for (const [a, b] of SITE) { const t = s.replace(a, b); if (t === s) throw new Error("not found in article.md, mend SITE: " + a); s = t; }
// The phone's apps draw the same text themselves, from data/about.json (mobile/lib/ui/article.dart): without the ways to
// get the app, which their reader has, and without a store's name (Apple refuses an app that names another's).
const APP = [
  [/- \*\*آيفون وآيباد:\*\*[\s\S]*?\(https:\/\/mobin\.app\/\)\n\n/, ""],
  ["وهو منشور للجميع في آب ستور وGoogle Play، ومعه الموقع", "وهو منشور للجميع على الجوال وفي الموقع"],
  ["على الآيفون والأندرويد والمتصفح", "على الجوال والمتصفح"],
  ["، ويُعدّ معه نوع التطبيق: آيفون أو أندرويد", "، ويُعدّ معه نوع التطبيق"],
  [/\n\[App Store\].*\n?/, "\n"],
  ["@@TOC@@\n", ""],
];
// a picture's own size keeps its place while it loads
const size = (f) => { const b = fs.readFileSync(path.join(pub, "article", f)); for (let i = 2; ;) { const m = b[i + 1]; if (m >= 0xc0 && m <= 0xcf && ![0xc4, 0xc8, 0xcc].includes(m)) return [b.readUInt16BE(i + 7), b.readUInt16BE(i + 5)]; i += 2 + b.readUInt16BE(i + 2); } };
let a = s;
for (const [x, b] of APP) { const t = a.replace(x, b); if (t === a) throw new Error("not found, mend APP: " + x); a = t; }
if (/Google Play|أندرويد|App Store|آب ستور/.test(a)) throw new Error("a store is named in the apps' text: " + a.match(/.{30}(Google Play|أندرويد|App Store|آب ستور).{30}/));
{
  // words: ["plain", ["b", "heavy"], ["a", "link", "address"]]
  const words = (t) => { const out = []; let b = false, link = null; for (const c of t.children) { if (c.type === "strong_open") b = true; else if (c.type === "strong_close") b = false; else if (c.type === "link_open") link = c.attrGet("href"); else if (c.type === "link_close") link = null; else { const x = c.type === "softbreak" || c.type === "hardbreak" ? "\n" : c.content; if (x) out.push(link ? ["a", x, link] : b ? ["b", x] : x); } } return out; };
  const out = []; let list = 0, num = 0, quote = false, table = null;
  const T = M.parse(a, {});
  T.forEach((t, i) => {
    if (t.type === "bullet_list_open") list++; else if (t.type === "bullet_list_close") list--;
    else if (t.type === "ordered_list_open") { list++; num = 1; } else if (t.type === "ordered_list_close") { list--; num = 0; }
    else if (t.type === "blockquote_open") quote = true; else if (t.type === "blockquote_close") quote = false;
    else if (t.type === "table_open") out.push({ k: "table", rows: (table = []) }); else if (t.type === "table_close") table = null;
    else if (t.type === "tr_open") table.push([]);
    else if (t.type === "hr") out.push({ k: "hr" });
    else if (t.type === "inline") {
      const p = T[i - 1], img = t.children.find((c) => c.type === "image");
      if (table) table[table.length - 1].push(words(t));
      else if (img) { const f = img.attrGet("src").split("/").pop(), [w, h] = size(f); out.push({ k: "img", src: f, w, h, alt: img.content }); }
      else out.push({ k: /^h/.test(p.tag) ? p.tag : quote ? "quote" : list ? "li" : "p", t: words(t), ...(list && num ? { n: num++ } : {}) });
    } else if (/^(fence|code)/.test(t.type)) throw new Error("the apps do not draw " + t.type);
  });
  fs.writeFileSync(path.join(pub, "data", "about.json"), JSON.stringify({ blocks: out }));
}
const toc = []; let n = 0;
let h = M.render(s)
  .replace(/<h2>(.*?)<\/h2>/g, (_, t) => { toc.push(`<li><a href="#art-${++n}">${t.replace(/^[٠-٩]+\. /, "").replace(/:.*/, "")}</a></li>`); return `<h2 id="art-${n}">${t}</h2>`; })
  .replace(/<img src="https:\/\/mobin\.app\/article\/([^"]+)" alt="([^"]*)">/g, (_, f, alt) => { const [w, x] = size(f); return `<a class="pic" href="/article/${f}" target="_blank" rel="noopener"><img src="/article/${f}" width="${w}" height="${x}" alt="${alt}" loading="lazy" decoding="async"></a>`; })
  .replace(/<a href="http/g, '<a target="_blank" rel="noopener" href="http')
  .replace(/<table>/g, '<div class="scroll"><table>').replace(/<\/table>/g, "</table></div>");
h = h.replace(/<p>@@TOC@@<\/p>/, () => `<nav class="toc" aria-label="أقسام المقال"><ul>${toc.join("")}</ul></nav>`);
fs.writeFileSync(path.join(pub, "about.html"), `<!DOCTYPE html>
<html lang="ar" dir="rtl">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>تعرّف على مبين – القرآن الكريم</title>
<!-- made by tools/article/build.js: do not edit here -->
<meta name="description" content="جولة بالصور في مميزات تطبيق «مبين» للقرآن الكريم: المصحف والتفسير والاستماع والحفظ والتسميع والختمات.">
<link rel="canonical" href="https://mobin.app/about.html">
<link rel="icon" type="image/png" sizes="192x192" href="/mobin-icon3-192.png">
<meta property="og:type" content="article"><meta property="og:title" content="تعرّف على مبين"><meta property="og:url" content="https://mobin.app/about.html"><meta property="og:image" content="https://mobin.app/mobin-card.png?v=4">
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=IBM+Plex+Sans+Arabic:wght@400;600;700&display=swap">
<link rel="stylesheet" href="/article/article.css">
<style>
:root{color-scheme:light dark;--ink:light-dark(#22282a,#e9ece6);--accent:light-dark(#0d6858,#7fd0bd);--line:light-dark(#d9d3c4,#3a4a46)}
*{box-sizing:border-box}body{margin:0;background:light-dark(#fffdf8,#14201d);color:var(--ink);font:17px/1.85 "IBM Plex Sans Arabic","Segoe UI",Tahoma,sans-serif;overflow-x:clip}
main{max-width:860px;margin:auto;padding:24px 18px 72px}h1{font-size:clamp(30px,6vw,42px);line-height:1.35;margin:12px 0 20px}
.top{display:inline-block;padding:8px 0;color:var(--accent)}
</style>
</head>
<body><main><a class="top" href="/">افتح المصحف ←</a><h1>تعرّف على مبين</h1>
<div class="mqal" id="art">
${h}</div></main></body>
</html>
`);
require("child_process").execFileSync("python3", [path.join(__dirname, "../landing/build.py")], { stdio: "inherit" });
console.log(n, "sections");
