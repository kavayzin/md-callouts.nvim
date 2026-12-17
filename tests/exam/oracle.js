// Эталон выносок: независимый разбор CommonMark 0.31.2 — commonmark.js (эталонная реализация
// автора спецификации), закреплённый в bin/deps. Разбор плагина с ним не связан.
//
// Вход — путь к JSON {"symbols": ["<символ вида>", ...], "docs": ["<документ>", ...]}.
// Выход (stdout) — JSON: для каждого документа список выносок {row, marker, col, len, sym, last, from}:
//   row    — строка маркера (с 0);
//   marker — байт начала маркера пункта в строке (`-`, `*`, `+` или первая цифра номера);
//   col    — байт начала записи символа; len — длина записи в байтах (с обратными косыми);
//   sym    — символ: запись без косых экранирования;
//   last   — последняя строка текста пункта (абзаца, с которого пункт начинается);
//   from   — для строк row+1..last байт, с которого в строке начинается текст абзаца (после
//            префиксов контейнеров и отступа).
//
// Модель символа (решение владельца 7809742004, словарь #1):
//   - пункт — выноска, если его первый блок — абзац (или setext-заголовок из него), начатый в строке
//     маркера, и первое слово абзаца — символ одного из видов;
//   - слово — знаки от начала абзаца до пробела, таба или конца строки (целиком, не префикс);
//   - обратная косая перед знаком пунктуации ASCII — запись этого знака (`\+` — символ `+`);
//     перед любым другим знаком и в конце слова косая остаётся знаком слова (`\a` — это `\a`);
//   - ссылки на знаки (`&#33;`, `&amp;`) — не запись символа: слово сравнивается как есть;
//   - строки документа — строки буфера: конец строки решил Neovim. Знаки \f, \v и \r внутри строки —
//     обычные знаки слова (находка Э-8 вердикта 7813791596): commonmark.js сам считает \r концом
//     строки, поэтому разбор получает \r заменённым на U+0001 — тот же один байт без смысла разметки.
"use strict";
const fs = require("fs");
const path = require("path");

function load() {
  const dist = process.env.MD_CALLOUTS_COMMONMARK;
  if (!dist) {
    process.stderr.write("oracle.js: нет MD_CALLOUTS_COMMONMARK (путь к dist/commonmark.js из bin/deps)\n");
    process.exit(2);
  }
  return require(path.resolve(dist));
}
const commonmark = load();

// Пунктуация ASCII по CommonMark 0.31.2 (раздел «Backslash escapes»).
const PUNCT = "!\"#$%&'()*+,-./:;<=>?@[\\]^_`{|}~";

// Байт первого непробельного знака строки не левее offset (знаки JS — UTF-16).
function textStart(line, offset) {
  let i = offset;
  while (i < line.length && (line[i] === " " || line[i] === "\t")) i++;
  return Buffer.byteLength(line.slice(0, i));
}

// Запись слова → символ: косая перед пунктуацией ASCII снимается, остальное как есть.
function decode(word) {
  let out = "";
  for (let i = 0; i < word.length; i++) {
    if (word[i] === "\\" && i + 1 < word.length && PUNCT.includes(word[i + 1])) {
      out += word[i + 1];
      i++;
    } else {
      out += word[i];
    }
  }
  return out;
}

function callouts(doc, symbols) {
  const kinds = new Set(symbols);
  const lines = doc.split("\n");
  const parser = new commonmark.Parser();
  const parsed = doc.replace(/\r/g, "\u0001");
  // Строки текста каждого абзаца: commonmark.js кладёт строку в абзац через addLine, offset —
  // место после префиксов контейнеров. Ключ — строка и столбец начала абзаца (setext-заголовок
  // из абзаца наследует его sourcepos).
  const rows = new Map();
  const addLine = parser.addLine;
  parser.addLine = function () {
    if (this.tip.type === "paragraph") {
      const key = this.tip.sourcepos[0][0] + ":" + this.tip.sourcepos[0][1];
      if (!rows.has(key)) rows.set(key, []);
      rows.get(key).push([this.lineNumber - 1, textStart(this.currentLine, this.offset)]);
    }
    return addLine.call(this);
  };
  const root = parser.parse(parsed);
  const out = [];
  const walker = root.walker();
  let ev;
  while ((ev = walker.next())) {
    const node = ev.node;
    if (!ev.entering || node.type !== "item") continue;
    const first = node.firstChild;
    if (!first || (first.type !== "paragraph" && first.type !== "heading")) continue;
    // заголовок ATX (`- # x`) — не абзац; setext-заголовок из абзаца занимает две строки и больше
    if (first.type === "heading" && first.sourcepos[0][0] === first.sourcepos[1][0]) continue;
    const row = node.sourcepos[0][0] - 1;
    if (first.sourcepos[0][0] - 1 !== row) continue;
    const line = lines[row];
    // Маркер: sourcepos пункта — столбец (с 1) знака маркера в строке.
    const m = node.sourcepos[0][1] - 1;
    if (!/^([-+*]|[0-9])/.test(line.slice(m))) {
      throw new Error(`oracle.js: в начале пункта не маркер: ${JSON.stringify({ row, m, line })}`);
    }
    // Абзац начат в строке маркера: слово — от первого непробельного знака до пробела или таба.
    let i = first.sourcepos[0][1] - 1;
    while (i < line.length && (line[i] === " " || line[i] === "\t")) i++;
    let j = i;
    while (j < line.length && line[j] !== " " && line[j] !== "\t") j++;
    if (j === i) continue;
    const word = line.slice(i, j);
    const sym = decode(word);
    if (!kinds.has(sym)) continue;
    let last = first.sourcepos[1][0] - 1;
    if (first.type === "heading") last -= 1; // строка подчёркивания setext — не текст
    const col = Buffer.byteLength(line.slice(0, i));
    const text = rows.get(first.sourcepos[0][0] + ":" + first.sourcepos[0][1]) || [];
    // Самопроверка обёртки: строки абзаца — ровно row..last, первая начинается словом.
    if (text.length !== last - row + 1 || text.some((t, k) => t[0] !== row + k) || text[0][1] !== col) {
      throw new Error(`oracle.js: строки абзаца не сошлись с sourcepos: ${JSON.stringify({ row, last, col, text })}`);
    }
    out.push({
      row,
      marker: Buffer.byteLength(line.slice(0, m)),
      col,
      len: Buffer.byteLength(word),
      sym,
      last,
      from: text.slice(1).map((t) => t[1]),
    });
  }
  return out;
}

module.exports = { callouts, decode };

if (require.main === module) {
  const input = JSON.parse(fs.readFileSync(process.argv[2], "utf8"));
  process.stdout.write(JSON.stringify(input.docs.map((d) => callouts(d, input.symbols))));
}
