--# selene: allow(unused_variable)
-- Контейнер блоков CommonMark. Каркас #2.

---Открытый контейнер документа (термин CommonMark «container block»): цитата `>` или пункт списка с отступом
---содержимого. Значение: после построения не меняется, равенство по полям. Состояние автомата хранит контейнеры
---массивом снаружи внутрь; «добавить» и «снять» — новый массив, неизменный остаётся общим.
---@class md_callouts.Container
---@field kind "quote"|"item"
---@field content_col integer  для пункта: столбец (в клетках от начала строки с учётом табов) начала содержимого; для цитаты — 0
---@hsl value
local Container = {}
Container.__index = Container

---@return md_callouts.Container
function Container.quote()
  error("не сделано: шаг 2", 0)
end

---@param content_col integer  столбец содержимого пункта (маркер + зазор)
---@return md_callouts.Container
function Container.item(content_col)
  error("не сделано: шаг 2", 0)
end

---@param other md_callouts.Container
---@return boolean
function Container:equals(other)
  error("не сделано: шаг 2", 0)
end

return Container
