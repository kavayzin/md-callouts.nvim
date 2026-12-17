-- Генератор случайных markdown-документов с явным зерном для законов и дифференциального экзамена.
-- Один и тот же номер зерна даёт тот же документ на любой машине: свой ГПСЧ, без math.random.
-- Документы бьют в слабые места разбора пункта: маркеры и отступы, вложенность и цитаты,
-- ленивое продолжение, блоки кода (``` ~~~ и отступом), HTML-блоки, экранирование, табы, юникод.
local M = {}

-- Генератор Парка — Миллера: точен в double, одинаков в LuaJIT и Lua 5.1.
local function rng(seed)
  local x = seed % 2147483646 + 1
  local r = {}
  function r.int(n)
    x = (x * 16807) % 2147483647
    return x % n + 1
  end
  function r.pick(list)
    return list[r.int(#list)]
  end
  function r.chance(p)
    return r.int(1000) <= p * 1000
  end
  return r
end
M.rng = rng

local bullets = { "-", "*", "+" }
local ordered = { "1.", "1)", "2.", "3)", "9.", "10.", "123456789.", "0)", "1234567890." }
-- Что стоит после маркера и пробела: символы видов экзамена (tests/exam/probe.lua) — простые,
-- составные, из трёх знаков, записанные с косой, — и всё, что на них похоже: экранированная косая,
-- косая перед буквой, ссылка на знак, слово длиннее символа (`!x`, `!!!`), разметка блоков, и слова
-- со знаками \f, \v, \r: для эталона это знаки слова, а `%s` Lua режет по ним (находка Э-8 вердикта
-- 7813791596). \r не стоит в конце строки: файл цепочки Э3 читается без смены fileformat.
local heads = {
  "!",
  "?",
  "&",
  "~",
  "@",
  "$",
  "%",
  "!!",
  "->",
  "=>",
  "?!",
  "<->",
  "b",
  "^",
  "\\+",
  "\\-",
  "\\#",
  "\\>",
  "\\*",
  "1\\.",
  "\\\\",
  "\\!",
  "\\\\!",
  "\\\\+",
  "\\?",
  "\\a",
  "\\b",
  "\\!!",
  "!\\",
  "\\-\\>",
  "&#33;",
  "*",
  "+",
  "-",
  "#",
  ">",
  "1.",
  "1)",
  "`",
  "[",
  "[ ]",
  "[x]",
  "!!!",
  "!x",
  "!?",
  "<-",
  "---",
  "~~~",
  "```",
  "",
  "!\f",
  "\f!",
  "!\v",
  "!\r!",
  "!!\f",
  "->\v",
  "+\r+",
}
local words = {
  "купить",
  "молоко",
  "text",
  "x",
  "🔥",
  "日本",
  "é",
  "*em*",
  "`code`",
  "[link](u)",
  "<b>",
  "\\*",
  "&amp;",
  "!",
  "?",
  "!!",
  "->",
  "\\+",
  "-",
  "*",
}
local gaps = { " ", " ", " ", "  ", "   ", "    ", "     ", "\t", " \t", "\t\t", "", "\f", " \v" }
local indents = { "", "", "", " ", "  ", "   ", "    ", "      ", "\t", "  \t" }

local function text(r)
  local t = {}
  for _ = 1, r.int(4) - 1 do
    t[#t + 1] = r.pick(words)
  end
  return table.concat(t, r.pick({ " ", " ", "  ", "\t" }))
end

local function marker(r)
  if r.chance(0.65) then
    return r.pick(bullets)
  end
  return r.pick(ordered)
end

-- Строка пункта: [отступ][> ...][маркер][пробелы][голова][пробел][текст].
local function item_line(r)
  local s = r.pick(indents)
  if r.chance(0.2) then
    s = s .. r.pick({ "> ", ">", "> > ", ">  ", "> - " })
  end
  s = s .. marker(r)
  if r.chance(0.15) then
    s = s .. r.pick(gaps) .. marker(r) -- вложенный пункт в той же строке
  end
  local tail = r.pick(heads)
  if tail ~= "" then
    tail = tail .. r.pick({ " ", " ", " ", "", "\t", "  " }) .. text(r)
  end
  return s .. r.pick(gaps) .. tail
end

local function other_line(r)
  local k = r.int(14)
  if k == 1 then
    return ""
  elseif k == 2 then
    return r.pick(indents) .. r.pick({ "```", "~~~", "````", "``` lua", "~~~~ x", "```a`b" })
  elseif k == 3 then
    return r.pick(indents) .. text(r) -- ленивое продолжение или абзац
  elseif k == 4 then
    return r.pick({ "<div>", "<!--", "-->", "</div>", "<pre>", "</pre>", "<x-y>" })
  elseif k == 5 then
    return r.pick({ "---", "***", "___", "===", "- - -", "* * *", "  ---" })
  elseif k == 6 then
    return r.pick({ "# ", "## ", "#" }) .. text(r)
  elseif k == 7 then
    return r.pick({ "> ", ">", "> > " }) .. text(r)
  elseif k == 8 then
    return r.pick({ "", "", "    ", "\t" })
  end
  return item_line(r)
end

-- Документ по зерну: список строк (без "\n").
function M.doc(seed)
  local r = rng(seed)
  local lines = {}
  for i = 1, r.int(24) do
    lines[i] = other_line(r)
  end
  return lines
end

return M
