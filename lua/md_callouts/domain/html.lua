-- HTML-блок CommonMark: начало и конец. Каркас #2.

local M = {}

local find, sub, lower = string.find, string.sub, string.lower

-- Блочные теги условия 6 (CommonMark 0.31.2).
local BLOCK_TAGS = {}
for tag in
  string.gmatch(
    "address article aside base basefont blockquote body caption center col colgroup dd details dialog dir "
      .. "div dl dt fieldset figcaption figure footer form frame frameset h1 h2 h3 h4 h5 h6 head header hr html "
      .. "iframe legend li link main menu menuitem nav noframes ol optgroup option p param section source "
      .. "summary table tbody td tfoot th thead title tr track ul",
    "%S+"
  )
do
  BLOCK_TAGS[tag] = true
end

-- Условие 1: теги, чей блок кончается закрывающим тегом.
local RAW_TAGS = { "script", "pre", "style", "textarea" }

local H = {}

---Конец имени тега в условиях 1 и 6: пробельный знак, `>`, при `slash_ok` — `/>`, либо конец строки.
---@hsl pure
function H.tag_ends(rest, at, slash_ok)
  local b = string.byte(rest, at)
  if b == nil or find(sub(rest, at, at), "^%s$") or b == 62 then
    return true
  end
  return slash_ok and b == 47 and string.byte(rest, at + 1) == 62
end

---Условие 7: полный открывающий или закрывающий тег и дальше только пробелы; разбор в один проход, без возвратов регулярного выражения.
---@hsl pure
function H.whole_tag(rest)
  local at
  if find(rest, "^</[A-Za-z]") then
    local _, stop = find(rest, "^</[A-Za-z][A-Za-z0-9-]*%s*>")
    return stop ~= nil and find(rest, "^%s*$", stop + 1) ~= nil
  end
  local _, stop = find(rest, "^<[A-Za-z][A-Za-z0-9-]*")
  if stop == nil then
    return false
  end
  at = stop + 1
  while true do
    local _, spaces = find(rest, "^%s+", at)
    local name_at = (spaces or at - 1) + 1
    local _, name_end = find(rest, "^[A-Za-z_:][A-Za-z0-9:._-]*", name_at)
    if spaces == nil or name_end == nil then
      break
    end
    at = name_end + 1
    local _, equals = find(rest, "^%s*=%s*", at)
    if equals ~= nil then
      local value_at = equals + 1
      local _, value_end = find(rest, "^[^\"'=<>`\1- ]+", value_at)
      if value_end == nil then
        _, value_end = find(rest, "^'[^']*'", value_at)
      end
      if value_end == nil then
        _, value_end = find(rest, '^"[^"]*"', value_at)
      end
      if value_end == nil then
        return false
      end
      at = value_end + 1
    end
  end
  local _, close = find(rest, "^%s*/?>", at)
  return close ~= nil and find(rest, "^%s*$", close + 1) ~= nil
end

---Начало HTML-блока (условия 1–7 CommonMark 0.31.2): `<script`, `<pre`, `<style`, `<textarea`; `<!--`; `<?`; `<!X`;
---`<![CDATA[`; имя блочного тега; полный открывающий или закрывающий тег на строке одним (вид 7). Единственное
---место, где строка читается как начало HTML-блока: `opener.open` зовёт его при начале блока, и только его.
---Вид 7 не перебивает абзац (`in_paragraph`); виды 1–6 перебивают.
---@param line string
---@param col integer  байт первого знака после отступа (с 0); отступ — не больше трёх клеток, проверяет вызывающий
---@param in_paragraph boolean  абзац открыт, ленивая строка — тоже
---@return integer|nil html_end  номер условия 1–7 (оно же условие конца) или nil — блока нет
---@hsl pure
function M.start(line, col, in_paragraph)
  local whole = sub(line, col + 1)
  local rest = lower(whole)
  if string.byte(rest, 1) ~= 60 then
    return nil
  end
  for _, tag in ipairs(RAW_TAGS) do
    if sub(rest, 2, #tag + 1) == tag and H.tag_ends(rest, #tag + 2, false) then
      return 1
    end
  end
  if find(rest, "^<!%-%-") then
    return 2
  elseif find(rest, "^<%?") then
    return 3
  elseif find(rest, "^<![a-z]") then
    return 4
  elseif find(whole, "^<!%[CDATA%[") then
    return 5
  end
  local name = string.match(rest, "^</?(%w+)")
  if
    name
    and BLOCK_TAGS[name]
    and H.tag_ends(rest, #name + (string.byte(rest, 2) == 47 and 3 or 2), true)
  then
    return 6
  end
  if not in_paragraph and H.whole_tag(whole) then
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
  local rest = sub(line, col + 1)
  if html_end == 1 then
    rest = lower(rest)
    return find(rest, "</script>", 1, true) ~= nil
      or find(rest, "</pre>", 1, true) ~= nil
      or find(rest, "</style>", 1, true) ~= nil
      or find(rest, "</textarea>", 1, true) ~= nil
  elseif html_end == 2 then
    return find(rest, "-->", 1, true) ~= nil
  elseif html_end == 3 then
    return find(rest, "?>", 1, true) ~= nil
  elseif html_end == 4 then
    return find(rest, ">", 1, true) ~= nil
  elseif html_end == 5 then
    return find(rest, "]]>", 1, true) ~= nil
  end
  return false
end

return M
