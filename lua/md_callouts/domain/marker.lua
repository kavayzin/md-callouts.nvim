--# selene: allow(unused_variable)
-- Маркер пункта списка. Каркас #2.

---Маркер пункта (шаг «пункт списка» автомата): `-` `*` `+`, номер до девяти цифр с `.` или `)`. Единственное
---место, где строка читается как маркер; пункт без пробела (или табa) после маркера — не маркер, пустой пункт
---(маркер в конце строки) — маркер без текста. Значение.
---@class md_callouts.Marker
---@field col integer          первый байт маркера
---@field end_col integer      байт после маркера
---@field text_col integer     первый байт текста (после зазора); равен длине строки у пустого пункта
---@field content_col integer  столбец содержимого в клетках (для `Container.item`): маркер + зазор 1–4 клетки
---@field empty boolean        после маркера только пробелы
---@hsl value
local Marker = {}
Marker.__index = Marker

---@param line string
---@param col integer  байт, с которого ищем маркер (с 0), после отступа и префиксов контейнеров
---@return md_callouts.Marker|nil  nil — в `col` маркера пункта нет
function Marker.read(line, col)
  error("не сделано: шаг 2", 0)
end

return Marker
