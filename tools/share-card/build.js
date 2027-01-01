// Draws the card of «شارك التطبيق» into public/share-card.jpg (1080 × 1350): node tools/share-card/build.js
// The logo comes from public/index.html, the line from tools/landing/line.svg, the screens from public/landing/; qr.svg is the code of https://mobin.app/
const fs = require("fs"), path = require("path"), { chromium } = require("playwright");
const at = (f) => path.join(__dirname, f), read = (f) => fs.readFileSync(at(f), "utf8");
const mark = read("../../public/index.html").match(/<symbol id="mobin-mark"[^>]*>([\s\S]*?)<\/symbol>/)[1];
const tmp = at("card.tmp.html");
fs.writeFileSync(tmp, read("card.html").replace(/<!--[\s\S]*?-->/, "").replace("{{mark}}", () => mark).replace("{{line}}", () => read("../landing/line.svg").replace(/^<\?xml[^>]*>\s*/, "")).replace("{{qr}}", () => read("qr.svg")));
(async () => {
  const b = await chromium.launch();
  try {
    const p = await b.newPage({ viewport: { width: 1080, height: 1350 } });
    await p.goto("file://" + tmp); await p.evaluate(() => document.fonts.ready);
    if (!(await p.evaluate(() => document.fonts.check('700 40px "IBM Plex Sans Arabic"', "قرآن")))) throw new Error("the typeface did not come");
    await p.evaluate(() => { const s = document.querySelector(".line svg"), r = s.getBBox(), m = r.height * 0.08; s.setAttribute("viewBox", `${r.x - m} ${r.y - m} ${r.width + 2 * m} ${r.height + 2 * m}`); });
    await p.screenshot({ path: at("../../public/share-card.jpg"), type: "jpeg", quality: 90 });
  } finally { await b.close(); fs.unlinkSync(tmp); }
})();
