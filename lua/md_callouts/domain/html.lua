-- HTML-блок CommonMark: начало и конец. Каркас #2.

local M = {}

local RAW = { script = true, pre = true, textarea = true, style = true }
local BLOCK = {}
for w in
  ([[address article aside base basefont blockquote body caption center col colgroup dd details dialog dir
  div dl dt fieldset figcaption figure footer form frame frameset h1 h2 h3 h4 h5 h6 head header hr html
  iframe legend li link main menu menuitem nav noframes ol optgroup option p param search section summary
  table tbody td tfoot th thead title tr track ul]]):gmatch("%S+")
do
  BLOCK[w] = true
end
local CLOSE = { nil, "-->", "?>", ">", "]]>" }
-- Пробелы эталона длиннее байта (UTF-8): U+00A0, U+1680, U+2000–U+200A, U+2028, U+2029, U+202F, U+205F, U+3000, U+FEFF.
local WIDE = {
  ["\194\160"] = true,
  ["\225\154\128"] = true,
  ["\226\128\168"] = true,
  ["\226\128\169"] = true,
  ["\226\128\175"] = true,
  ["\226\129\159"] = true,
  ["\227\128\128"] = true,
  ["\239\187\191"] = true,
}
for b = 128, 138 do
  WIDE["\226\128" .. string.char(b)] = true
end

---Пробелы в HTML-теге — единственное место их класса (виды 1, 6 и 7): как у эталона commonmark.js (JS `\s`) —
---пробел, таб, `\v`, `\f` и пробелы Юникода (`WIDE`). `\r` — обычный знак (эталон видит его U+0001, Э-8), `\n` в
---строке буфера — это NUL (у эталона U+FFFD): не пробелы.
---@param s string
---@param i integer  байт (с 1), с которого идут пробелы
---@return integer  байт после них (`i`, если пробела нет)
---@hsl pure
local function spaces(s, i)
  while true do
    local b = s:byte(i)
    if b == 32 or b == 9 or b == 11 or b == 12 then
      i = i + 1
    elseif WIDE[s:sub(i, i + 1)] then
      i = i + 2
    elseif WIDE[s:sub(i, i + 2)] then
      i = i + 3
    else
      return i
    end
  end
end

---Полный открывающий или закрывающий тег, после него до конца строки — только пробелы (вид 7). Значение атрибута
---без кавычек — без знаков `\0`–пробел, как у эталона.
---@param s string  строка с `<`
---@return boolean
---@hsl pure
local function whole_tag(s)
  local close = s:match("^</%a[%w%-]*()")
  local i = close or s:match("^<%a[%w%-]*()")
  if not i then
    return false
  end
  while not close do -- атрибуты открывающего тега: пробелы, имя, значение по желанию
    local j = spaces(s, i)
    local k = j > i and s:match("^[%a_:][%w_:%.%-]*()", j)
    if not k then
      break
    end
    i = k
    local v = spaces(s, k)
    if s:sub(v, v) == "=" then
      v = spaces(s, v + 1)
      i = s:match("^[^\"'=<>`%z\1- ]+()", v)
        or s:match("^'[^']*'()", v)
        or s:match('^"[^"]*"()', v)
        or k
    end
  end
  i = spaces(s, i)
  if not close and s:sub(i, i) == "/" then
    i = i + 1
  end
  return s:sub(i, i) == ">" and spaces(s, i + 1) > #s
end

---Начало HTML-блока (условия 1–7 CommonMark 0.31.2): `<script`, `<pre`, `<style`, `<textarea`; `<!--`; `<?`; `<!X`;
---`<![CDATA[`; имя блочного тега; полный открывающий или закрывающий тег на строке одним (вид 7). Единственное
---место, где строка читается как начало HTML-блока: `opener.open` зовёт его при начале блока, и только его.
---Вид 7 не перебивает абзац (`in_paragraph`); виды 1–6 перебивают.
---@param line string
---@param col integer  байт первого знака после отступа (с 0); отступ — не больше трёх клеток, проверяет вызывающий
---@param in_paragraph boolean  открыт абзац, ленивый тоже (как у эталона)
---@return integer|nil html_end  номер условия 1–7 (оно же условие конца) или nil — блока нет
---@hsl pure
function M.start(line, col, in_paragraph)
  local s = line:sub(col + 1)
  local low = s:lower()
  local name = low:match("^<(%a+)")
  local after = name and #name + 2
  if
    name
    and RAW[name]
    and (after > #low or low:sub(after, after) == ">" or spaces(low, after) > after)
  then
    return 1
  end
  if low:sub(1, 4) == "<!--" then
    return 2
  end
  if low:sub(1, 2) == "<?" then
    return 3
  end
  if low:match("^<!%a") then
    return 4
  end
  if s:sub(1, 9) == "<![CDATA[" then
    return 5
  end
  local tag, rest = low:match("^</?(%a%w*)(.*)$")
  if tag and BLOCK[tag] and (rest == "" or spaces(rest, 1) > 1 or rest:match("^/?>")) then
    return 6
  end
  if not in_paragraph and whole_tag(s) then
    return 7
  end
  return nil
end

---Условие конца блока 1–5 — единственное место: его читают и при начале блока (строка может открыть и закрыть
---блок разом: `<!-- x -->`), и при продолжении (`leaf_step.continue`). Конец ищется в строке от `col`; строка с
---концом принадлежит блоку. Виды 6 и 7 кончаются пустой строкой — это видит `leaf_step.continue`, здесь для них
---всегда `false`.
---@param html_end integer  номер условия 1–7
---@param line string
---@param col integer  байт, с которого ищем конец (с 0)
---@return boolean
---@hsl pure
function M.ends(html_end, line, col)
  if html_end == 1 then
    local low = line:sub(col + 1):lower()
    for tag in pairs(RAW) do
      if low:find("</" .. tag .. ">", 1, true) then
        return true
      end
    end
    return false
  end
  local close = CLOSE[html_end]
  return close ~= nil and line:find(close, col + 1, true) ~= nil
end

return M
