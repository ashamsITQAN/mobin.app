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
// a picture's own size keeps its place while it loads
const size = (f) => { const b = fs.readFileSync(path.join(pub, "article", f)); for (let i = 2; ;) { const m = b[i + 1]; if (m >= 0xc0 && m <= 0xcf && ![0xc4, 0xc8, 0xcc].includes(m)) return [b.readUInt16BE(i + 7), b.readUInt16BE(i + 5)]; i += 2 + b.readUInt16BE(i + 2); } };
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
