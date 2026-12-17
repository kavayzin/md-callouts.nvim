--# selene: allow(unused_variable)
-- Сценарий «нарисовать иконки строки в окне». Каркас #2.
local Symbol = require("md_callouts.domain.symbol")
local layout = require("md_callouts.domain.layout")
local Painting = require("md_callouts.domain.painting")

local M = {}

---Рисование строки в окне: якоря из меток → запись символа из строки буфера → вид по набору → ширины окна →
---раскладка домена → покрытия на холст. Слоты: зазор — `layout.gap`, затем
---`Symbol.units` записи; ширины — `ViewPort.cells`; число клеток после иконки — `Painting.after(kind)` (одна
---функция, П-5). Ни снимка, ни своего кэша иконок: что нарисовано, определяют якоря
---и окно сейчас (два окна одного буфера рисуют каждое по себе).
---@param ports {buffer:md_callouts.BufferPort, marks:md_callouts.MarkPort, view:md_callouts.ViewPort, canvas:md_callouts.CanvasPort}
---@param kinds md_callouts.Kinds
---@param win integer
---@param buf integer
---@param row integer
---@hsl command
function M.run(ports, kinds, win, buf, row)
  error("не сделано: шаг 9", 0)
end

return M
