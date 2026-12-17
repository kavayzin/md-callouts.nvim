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

---Полный открывающий или закрывающий тег, после него до конца строки — только пробелы (вид 7).
---@param s string  строка с `<`
---@return boolean
---@hsl pure
local function whole_tag(s)
  if s:sub(1, 2) == "</" then
    return s:match("^</%a[%w%-]*%s*>%s*$") ~= nil
  end
  local i = s:match("^<%a[%w%-]*()")
  if not i then
    return false
  end
  while true do
    local j = s:match("^%s+[%a_:][%w_:%.%-]*()", i)
    if not j then
      break
    end
    i = s:match("^%s*=%s*[^%s\"'=<>`]+()", j)
      or s:match("^%s*=%s*'[^']*'()", j)
      or s:match('^%s*=%s*"[^"]*"()', j)
      or j
  end
  return s:match("^%s*/?>%s*$", i) ~= nil
end

---Начало HTML-блока (условия 1–7 CommonMark 0.31.2): `<script`, `<pre`, `<style`, `<textarea`; `<!--`; `<?`; `<!X`;
---`<![CDATA[`; имя блочного тега; полный открывающий или закрывающий тег на строке одним (вид 7). Единственное
---место, где строка читается как начало HTML-блока: `opener.open` зовёт его при начале блока, и только его.
---Вид 7 не перебивает абзац (`in_paragraph`); виды 1–6 перебивают.
---@param line string
---@param col integer  байт первого знака после отступа (с 0); отступ — не больше трёх клеток, проверяет вызывающий
---@param in_paragraph boolean  открыт абзац (не ленивый случай решает вызывающий)
---@return integer|nil html_end  номер условия 1–7 (оно же условие конца) или nil — блока нет
---@hsl pure
function M.start(line, col, in_paragraph)
  local s = line:sub(col + 1)
  local low = s:lower()
  local name = low:match("^<(%a+)")
  if name and RAW[name] and low:sub(#name + 2, #name + 2):match("^[%s>]?$") then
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
  if tag and BLOCK[tag] and (rest == "" or rest:match("^%s") or rest:match("^/?>")) then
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
