-- Покрытие: чем закрыть байты записи символа. Каркас #2.

---Одно покрытие раскладки иконки: байты строки `col`..`end_col` закрывает `text` (пробелы или иконка), а без
---`text` они скрыты и ячеек не занимают. Рисование — адаптер, значение считает домен.
---@class md_callouts.Cover
---@field col integer
---@field end_col integer
---@field text string|nil  nil — байты скрыты
---@hsl value
local Cover = {}
Cover.__index = Cover

---@param col integer
---@param end_col integer
---@param text string|nil
---@return md_callouts.Cover
function Cover.new(col, end_col, text)
  return setmetatable({ col = col, end_col = end_col, text = text }, Cover)
end

return Cover
