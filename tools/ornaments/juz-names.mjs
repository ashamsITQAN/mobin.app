// The thirty juz' names as the mushaf of 1441 prints them at the head of its pages: public/juz-names/NN.svg, from quran.ws's
// quran-assets (assets/running-heads/hafs-kfgqpc-1441). Only the frame is new: the same height as the surahs' names
// (scripts/surah_names.py), the writing at their size and standing on their line. Nothing of the ink itself is changed.
// Usage: node tools/ornaments/juz-names.mjs <quran-assets clone>
import fs from "fs"; import path from "path";
const src = path.join(process.argv[2], "assets/running-heads/hafs-kfgqpc-1441"), out = new URL("../../public/juz-names/", import.meta.url).pathname;
const HIGH = 23.654, K = 1.22, LINE = 16.8, SIDE = 0.45;   // K and LINE: measured on the surahs' names, printed heads against page headers
fs.mkdirSync(out, { recursive: true });
for (let n = 1; n <= 30; n++) {
  const f = "juz-" + String(n).padStart(2, "0") + ".svg", t = fs.readFileSync(path.join(src, f), "utf8"), [, w] = /viewBox="0 0 ([\d.]+) [\d.]+"/.exec(t), base = +/data-baseline="([\d.]+)"/.exec(t)[1];
  const paths = [...t.replace(/<metadata>[\s\S]*?<\/metadata>/, "").matchAll(/<path\b[^>]*>/g)].map((m) => m[0]); if (paths.length !== 1 || /transform=/.test(t.replace(/<metadata>[\s\S]*?<\/metadata>/, ""))) throw new Error(f);
  const d = / d="([^"]+)"/.exec(paths[0])[1], rule = /fill-rule="evenodd"/.test(t) ? ' fill-rule="evenodd"' : "";
  fs.writeFileSync(path.join(out, String(n).padStart(2, "0") + ".svg"), `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${(w * K + 2 * SIDE).toFixed(3)} ${HIGH}"><path transform="matrix(${K} 0 0 ${K} ${SIDE} ${(LINE - base * K).toFixed(3)})" d="${d}"${rule}/></svg>\n`);
}
