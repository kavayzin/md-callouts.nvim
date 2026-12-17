--# selene: allow(unused_variable)
-- Покрытие: чем закрыть байты записи символа. Каркас #2.

---Одно покрытие раскладки иконки: байты строки `col`..`end_col` закрывает `text` (пробелы или иконка).
---Рисование — адаптер, значение считает домен.
---@class md_callouts.Cover
---@field col integer
---@field end_col integer
---@field text string
---@field is_icon boolean
---@hsl value
local Cover = {}
Cover.__index = Cover

---@param col integer
---@param end_col integer
---@param text string
---@param is_icon boolean
---@return md_callouts.Cover
function Cover.new(col, end_col, text, is_icon)
  error("не сделано: шаг 5", 0)
end

return Cover
