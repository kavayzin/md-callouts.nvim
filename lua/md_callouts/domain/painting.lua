--# selene: allow(unused_variable)
-- Раскраска строки: что нарисовать для выноски в этой строке. Каркас #2.

---Раскраска строки (словарь #1: «что нарисовать — отрезок цвета и иконка на месте символа; значение, а не вызов
---Neovim»). `color` — от маркера до конца строки в строке маркера, от первого непробельного байта текста до конца
---строки в продолжении (отступ и `>` не красятся, решение 7811327349); `anchor` — запись символа (только в
---строке маркера); `after` — клеток после иконки до текста (в #2 всегда 1; #5 меняет это число и больше ничего).
---@class md_callouts.Painting
---@field kind md_callouts.Kind
---@field color {col:integer, end_col:integer}
---@field anchor md_callouts.Symbol|nil
---@field after integer
---@hsl value
local Painting = {}
Painting.__index = Painting

---@param kind md_callouts.Kind
---@param color {col:integer, end_col:integer}
---@param anchor md_callouts.Symbol|nil
---@return md_callouts.Painting
function Painting.new(kind, color, anchor)
  error("не сделано: шаг 2", 0)
end

return Painting
