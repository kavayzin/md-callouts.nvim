-- Шаг автомата «лист». Каркас #2.
local cells = require("md_callouts.domain.cells")
local html = require("md_callouts.domain.html")

local M = {}

local byte = string.byte

local H = {}

---Закрывающее ограждение: ряд знака открывающего не короче его и дальше только пробелы и табы.
---@hsl pure
function H.closes_fence(leaf, line, at)
  local run = string.match(line, "^" .. (leaf.char == "`" and "`" or "~") .. "+", at + 1)
  return run ~= nil and #run >= leaf.len and string.find(line, "^[ \t]*$", at + #run + 1) ~= nil
end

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
  local at, _, indent = cells.first_nonblank(line, col, column)
  local blank = byte(line, at + 1) == nil
  if leaf.type == "paragraph" then
    if blank then
      return nil, true
    end
    return leaf, false
  elseif leaf.type == "fence" then
    if indent <= 3 and H.closes_fence(leaf, line, at) then
      return nil, true
    end
    return leaf, true
  elseif leaf.type == "code" then
    if indent >= 4 or blank then
      return leaf, true
    end
    return nil, false
  elseif blank and leaf.html_end >= 6 then
    return nil, true
  elseif html.ends(leaf.html_end, line, col) then
    return nil, true
  end
  return leaf, true
end

return M
