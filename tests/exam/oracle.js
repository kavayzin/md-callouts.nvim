// Эталон выносок: независимый разбор CommonMark 0.31.2 — commonmark.js (эталонная реализация
// автора спецификации), закреплённый в bin/deps. Разбор плагина с ним не связан.
//
// Вход — путь к JSON {"symbols": "<знаки видов>", "docs": ["<документ>", ...]}.
// Выход (stdout) — JSON: для каждого документа список выносок {row, col, sym, last}:
//   row  — строка маркера (с 0); col — байт символа в строке (с 0); sym — символ;
//   last — последняя строка текста пункта (абзаца, с которого пункт начинается).
//
// Закон: выноска — пункт, первый блок которого — абзац (или setext-заголовок из него),
// начатый в строке маркера; первый знак абзаца в исходнике — символ вида, за ним пробел,
// таб или конец строки. Экранированный символ (`\!`) начинается с `\` и выноской не будет.
"use strict";
const fs = require("fs");
const path = require("path");

const dist = process.env.MD_CALLOUTS_COMMONMARK;
if (!dist) {
  process.stderr.write("oracle.js: нет MD_CALLOUTS_COMMONMARK (путь к dist/commonmark.js из bin/deps)\n");
  process.exit(2);
}
const commonmark = require(path.resolve(dist));

function callouts(doc, symbols) {
  const lines = doc.split("\n");
  const parser = new commonmark.Parser();
  const root = parser.parse(doc);
  const out = [];
  const walker = root.walker();
  let ev;
  while ((ev = walker.next())) {
    const node = ev.node;
    if (!ev.entering || node.type !== "item") continue;
    const first = node.firstChild;
    if (!first || (first.type !== "paragraph" && first.type !== "heading")) continue;
    const row = node.sourcepos[0][0] - 1;
    if (first.sourcepos[0][0] - 1 !== row) continue;
    const line = lines[row];
    // Абзац начат в строке маркера: его первый знак — первый непробельный после начала абзаца.
    let i = first.sourcepos[0][1] - 1;
    while (i < line.length && (line[i] === " " || line[i] === "\t")) i++;
    const cp = line.codePointAt(i);
    if (cp === undefined) continue;
    const sym = String.fromCodePoint(cp);
    if (!symbols.includes(sym)) continue;
    const next = line[i + sym.length];
    if (!(next === undefined || next === " " || next === "\t")) continue;
    let last = first.sourcepos[1][0] - 1;
    if (first.type === "heading") last -= 1; // строка подчёркивания setext — не текст
    out.push({ row, col: Buffer.byteLength(line.slice(0, i)), sym, last });
  }
  return out;
}

const input = JSON.parse(fs.readFileSync(process.argv[2], "utf8"));
process.stdout.write(JSON.stringify(input.docs.map((d) => callouts(d, input.symbols))));
