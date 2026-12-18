-- Раскраска строки: что нарисовать для выноски в этой строке. Каркас #2.

---Раскраска строки (словарь #1: «что нарисовать — отрезок цвета и иконка на месте символа; значение, а не вызов
---Neovim»). `color` — от маркера до конца строки в строке маркера, от первого непробельного байта текста до конца
---строки в продолжении (отступ и `>` не красятся, решение 7811327349); `anchor` — запись символа (только в
---строке маркера). Клеток после иконки до текста (#5) в раскраске нет: их число — `Painting.after(icon_space)`, одна
---функция, которую зовёт рисование (П-5).
---@class md_callouts.Painting
---@field kind md_callouts.Kind
---@field color {col:integer, end_col:integer}
---@field anchor md_callouts.Symbol|nil
---@field text boolean  за символом есть текст (у выноски без текста лишней клетки нет, #5)
---@hsl value
local Painting = {}
Painting.__index = Painting

---@param kind md_callouts.Kind
---@param color {col:integer, end_col:integer}
---@param anchor md_callouts.Symbol|nil
---@param text boolean|nil
---@return md_callouts.Painting
function Painting.new(kind, color, anchor, text)
  return setmetatable(
    { kind = kind, color = color, anchor = anchor, text = text == true },
    Painting
  )
end

---Клеток от иконки до текста (#5): одна — прежний разделитель, при настройке `icon_space` — две. Единственное место
---числа; вторую клетку ставит адаптер меток inline-меткой, раскладка иконки (`layout.icon`) её не знает.
---@param icon_space boolean
---@return integer
---@hsl pure
function Painting.after(icon_space)
  return icon_space and 2 or 1
end

return Painting
