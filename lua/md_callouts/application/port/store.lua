---Порт памяти снимков: последний снимок раскраски каждого буфера. Нужен только пересчёту после правки;
---рисование иконки его не читает (иначе иконка разойдётся с якорями — находка Э-3).
---@class md_callouts.StorePort
---@field get fun(buf:integer):md_callouts.Snapshot|nil
---@field put fun(buf:integer, snapshot:md_callouts.Snapshot)
---@field drop fun(buf:integer)
---@hsl contract
local StorePort = {}

return StorePort
