--# selene: allow(unused_variable)
-- Адаптер памяти снимков. Каркас #2.

---Память снимков по буферам: таблица буфер → снимок. Единственное хранилище «последнего снимка»; снимки
---значения, сама таблица — память.
---@class md_callouts.Store: md_callouts.StorePort
---@hsl cell
local Store = {}

---@return md_callouts.StorePort
function Store.new()
  error("не сделано: шаг 7", 0)
end

return Store
