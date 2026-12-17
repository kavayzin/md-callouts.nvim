--# selene: allow(unused_variable)
-- Раскраска строки: что нарисовать для выноски в этой строке. Каркас #2.

---Раскраска строки (словарь #1: «что нарисовать — отрезок цвета и иконка на месте символа; значение, а не вызов
---Neovim»). `color` — от маркера до конца строки в строке маркера, от первого непробельного байта текста до конца
---строки в продолжении (отступ и `>` не красятся, решение 7811327349); `anchor` — запись символа (только в
---строке маркера). Клеток после иконки до текста (#5) в раскраске нет: их число — `Painting.after(kind)`, одна
---функция, которую зовёт рисование (П-5); #5 меняет её и больше ничего.
---@class md_callouts.Painting
---@field kind md_callouts.Kind
---@field color {col:integer, end_col:integer}
---@field anchor md_callouts.Symbol|nil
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

---Клеток прежнего разделителя, которые остаются после иконки: в #2 — 1 для любого вида; #5 меняет только эту
---функцию. Единственный путь числа до раскладки: `draw_line.run` зовёт её по виду из набора и отдаёт
---`layout.icon` (якорь и метки число не несут).
---Параметр назван `_kind`: в #2 число от вида не зависит, а линтер чистых колец не терпит неиспользуемого имени;
---#5 переименует его и прочтёт поле вида — подпись и единственное место числа остаются.
---@param _kind md_callouts.Kind
---@return integer
---@hsl pure
function Painting.after(_kind)
  return error("не сделано: шаг 2", 0)
end

return Painting
