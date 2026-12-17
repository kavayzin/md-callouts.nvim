-- Шаг автомата «лист». Каркас #2.
-- ОБХОД: импорт `leaf` снят — шаг листы не строит (возвращает тот же лист или nil), импорт не использован.
local cells = require("md_callouts.domain.cells")
local html = require("md_callouts.domain.html")

local M = {}

---Шаг 2 автомата: что делает открытый лист со строкой, когда все его контейнеры продолжились (иначе шаг не
---зовут: лист, кроме абзаца, закрывает `opener.open`, а абзац может продолжиться лениво). Ограждение
---закрывается строкой из того же знака не короче открывающей (до трёх клеток отступа) и поглощает остальные
---строки; блок кода отступом — отступом в четыре клетки (виртуальные пробелы частичного таба в счёте) или пустой
---строкой, иначе он закрыт и строку читает `opener.open`; HTML-блок — по условию конца (`html.ends`, виды 1–5)
---или пустой строкой (виды 6–7). Абзац пустой строкой закрыт и строку поглотил (`nil, true`); непустую строку
---абзац не поглощает: её читает шаг «начало блока» (строка может начать блок или продолжить абзац).
---@param leaf md_callouts.Leaf
---@param line string
---@param col integer     байт после префикса контейнеров
---@param column integer  столбец этого байта (клетки; частичный таб — см. `cells`)
---@return md_callouts.Leaf|nil next  лист после строки (nil — лист закрыт); у не поглощённой строки абзац возвращается тем же
---@return boolean consumed  строка принадлежит листу: начало блока не ищем
---@hsl pure
function M.continue(leaf, line, col, column)
  local next_col, _, indent = cells.first_nonblank(line, col, column)
  local blank = next_col >= #line
  local t = leaf.type
  if t == "paragraph" then
    if blank then
      return nil, true
    end
    return leaf, false
  elseif t == "fence" then
    if indent <= 3 and line:sub(next_col + 1, next_col + 1) == leaf.char then
      local run = line:match("^" .. leaf.char .. "+()[ \t]*$", next_col + 1)
      if run and run - next_col - 1 >= leaf.len then
        return nil, true
      end
    end
    return leaf, true
  elseif t == "code" then
    if indent >= 4 or blank then
      return leaf, true
    end
    return nil, false
  end
  if blank and leaf.html_end >= 6 then
    return nil, false
  end
  if html.ends(leaf.html_end, line, col) then
    return nil, true
  end
  return leaf, true
end

return M
