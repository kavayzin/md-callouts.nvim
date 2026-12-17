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

-- Что вставляется в позицию k корпуса: символ вида, он же экранированный, экранированная косая перед
-- ним, он же числовой ссылкой и другой символ. Символ идёт по кругу всех семи видов: каждый вид
-- встречает каждый раздел спецификации.
M.symbols = { "!", "?", "&", "~", "@", "$", "%" }
M.entities = {
  ["!"] = "&#33;",
  ["?"] = "&#63;",
  ["&"] = "&#38;",
  ["~"] = "&#126;",
  ["@"] = "&#64;",
  ["$"] = "&#36;",
  ["%"] = "&#37;",
}
function M.heads(k)
  local s, o = M.symbols[k % 7 + 1], M.symbols[(k + 3) % 7 + 1]
  return { s .. " ", "\\" .. s .. " ", "\\\\" .. s .. " ", M.entities[s] .. " ", o .. " " }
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
