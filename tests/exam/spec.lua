-- Корпус Э1: примеры спецификации CommonMark 0.31.2 (spec.txt из bin/deps) и их варианты с символом.
-- Пример спецификации сам почти не содержит символов видов, поэтому каждый пример размножается:
-- голова выноски (символ, экранированный символ, entity) вставляется в каждую позицию строки,
-- перед которой пробел, таб или начало строки. Вердикт «выноска / не выноска» для варианта
-- даёт эталон (tests/exam/oracle.js) и хранит фикстура tests/fixtures/spec_callouts.json.
local M = {}

-- Разделы спецификации, где живёт структура блоков: пункты, списки, экранирование, код,
-- цитаты, табы и всё, что может перебить или продолжить абзац пункта.
M.sections = {
  ["Tabs"] = true,
  ["Backslash escapes"] = true,
  ["Entity and numeric character references"] = true,
  ["Thematic breaks"] = true,
  ["ATX headings"] = true,
  ["Setext headings"] = true,
  ["Indented code blocks"] = true,
  ["Fenced code blocks"] = true,
  ["HTML blocks"] = true,
  ["Link reference definitions"] = true,
  ["Paragraphs"] = true,
  ["Blank lines"] = true,
  ["Block quotes"] = true,
  ["List items"] = true,
  ["Lists"] = true,
}

-- Что вставляется в позицию k корпуса (модель символа, решение владельца 7809742004): символ вида
-- как есть; его запись с косой перед каждым знаком пунктуации; косая перед символом как есть (`\\!!` —
-- запись `!!`, `\\b` — слово `\\b`, не символ `b`); экранированная косая перед ним;
-- первый знак числовой ссылкой; символ другого вида; слово длиннее символа — символ и буква,
-- символ и его первый знак (`!` → `!!` — другой вид, `!!` → `!!!` — не вид). Символ идёт по кругу
-- всех видов экзамена (tests/exam/probe.lua): каждый вид встречает каждый раздел спецификации.
M.symbols = require("exam.probe").symbols()

local PUNCT = "!\"#$%&'()*+,-./:;<=>?@[\\]^_`{|}~"

-- Запись символа с косой перед каждым знаком пунктуации ASCII: так пишется любой символ.
function M.escaped(sym)
  return (sym:gsub(".", function(ch)
    return PUNCT:find(ch, 1, true) and "\\" .. ch or ch
  end))
end

function M.heads(k)
  local n = #M.symbols
  local s, o = M.symbols[k % n + 1], M.symbols[(k + 5) % n + 1]
  local entity = ("&#%d;"):format(s:byte(1)) .. s:sub(2)
  return {
    s .. " ",
    M.escaped(s) .. " ",
    "\\" .. s .. " ",
    "\\\\" .. s .. " ",
    entity .. " ",
    o .. " ",
    s .. "x ",
    s .. s:sub(1, 1) .. " ",
  }
end

local fence = string.rep("`", 32)

-- Примеры spec.txt: { number, section, markdown }; "→" в примерах — таб.
function M.examples(spec_text)
  local out, section, number = {}, nil, 0
  local lines = vim.split(spec_text, "\n", { plain = true })
  local i = 1
  while i <= #lines do
    local line = lines[i]
    local h = line:match("^#+ (.+)$")
    if h then
      section = h
    end
    if line == fence .. " example" then
      number = number + 1
      local md = {}
      i = i + 1
      while lines[i] ~= "." do
        md[#md + 1] = lines[i]
        i = i + 1
      end
      while lines[i] ~= fence do
        i = i + 1
      end
      local text = table.concat(md, "\n"):gsub("→", "\t")
      out[#out + 1] = { number = number, section = section, markdown = text }
    end
    i = i + 1
  end
  return out
end

-- Корпус: варианты примеров из разделов M.sections. Порядок детерминирован — по нему ключ фикстуры.
function M.corpus(spec_text)
  local docs, k = {}, 0
  for _, ex in ipairs(M.examples(spec_text)) do
    if M.sections[ex.section] then
      docs[#docs + 1] = { id = ex.number .. ":0", text = ex.markdown }
      local lines = vim.split(ex.markdown, "\n", { plain = true })
      for r, line in ipairs(lines) do
        for c = 0, #line do
          local prev = c == 0 and "" or line:sub(c, c)
          if prev == "" or prev == " " or prev == "\t" then
            k = k + 1
            for h, head in ipairs(M.heads(k)) do
              local copy = vim.list_slice(lines)
              copy[r] = line:sub(1, c) .. head .. line:sub(c + 1)
              docs[#docs + 1] = {
                id = ("%d:%d:%d:%d"):format(ex.number, r, c, h),
                text = table.concat(copy, "\n"),
              }
            end
          end
        end
      end
    end
  end
  return docs
end

return M
