-- Адаптер памяти снимков. Каркас #2.

---Память снимков по буферам: таблица буфер → снимок. Единственное хранилище «последнего снимка»; снимки
---значения, сама таблица — память.
---@class md_callouts.Store: md_callouts.StorePort
---@hsl cell
local Store = {}

---@return md_callouts.StorePort
function Store.new()
  local snapshots = {}
  return {
    get = function(buf)
      return snapshots[buf]
    end,
    put = function(buf, snapshot)
      snapshots[buf] = snapshot
    end,
    drop = function(buf)
      snapshots[buf] = nil
    end,
  }
end

return Store
