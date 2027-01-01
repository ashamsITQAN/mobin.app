// The app's script must at least parse, and its braces must balance: a line cut short by a stray comment once shipped a blank app.
const fs = require("fs"), vm = require("vm");
const html = fs.readFileSync(__dirname + "/../public/index.html", "utf8");
const scripts = [...html.matchAll(/<script>([\s\S]*?)<\/script>/g)].map((m) => m[1]);
if (!scripts.length) { console.error("no inline script found"); process.exit(1); }
scripts.forEach((s, i) => { new vm.Script(s, { filename: "index.html script " + i }); });
for (const f of ["engine.js", "install.js", "sw.js"]) new vm.Script(fs.readFileSync(__dirname + "/../public/" + f, "utf8"), { filename: f });
// tikrar.js is the Tikrar component (an ES module, a copy of its release): it must load and give its plan.
import(require("url").pathToFileURL(__dirname + "/../public/tikrar.js").href).then((T) => {
  const got = T.planText(T.plan([{ start: 0, end: 1000 }, { start: 1000, end: 2500 }], { talqin: 2, wasl: 1, sard: 1 }));
  if (got !== "talqin:0-0x2@0-1000;talqin:1-1x2@1000-2500;wasl:0-1x1@0-2500;sard:0-1x1@0-2500") { console.error("tikrar.js: unexpected plan", got); process.exit(1); }
  console.log("syntax ok:", scripts.length, "inline script(s), engine.js, sw.js, tikrar.js " + T.VERSION);
}).catch((e) => { console.error("tikrar.js:", e.message); process.exit(1); });
