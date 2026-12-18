// Эталон честен: commonmark.js из bin/deps проходит все примеры spec.txt (HTML побайтно).
"use strict";
const fs = require("fs");
const path = require("path");
const cm = require(path.resolve(process.env.MD_CALLOUTS_COMMONMARK));
const text = fs.readFileSync(process.argv[2], "utf8");
const re = /^`{32} example\n([\s\S]*?)^\.\n([\s\S]*?)^`{32}$/gm;
let m;
let all = 0;
const bad = [];
while ((m = re.exec(text))) {
  all++;
  const md = m[1].replace(/→/g, "\t");
  const html = m[2].replace(/→/g, "\t");
  if (new cm.HtmlRenderer().render(new cm.Parser().parse(md)) !== html) bad.push(all);
}
console.log(`эталон: ${all - bad.length}/${all} примеров спецификации`);
if (bad.length || all === 0) {
  console.error(`эталон не прошёл примеры: ${bad.join(" ")}`);
  process.exit(1);
}
