---Порт буфера (словарь #1: «буфер — строки документа; Neovim виден только через порт»). Сценарию нужно
---ровно это: сколько строк и какая строка. Читает текущее содержимое, ничего не помнит.
---@class md_callouts.BufferPort
---@field line_count fun(buf:integer):integer
---@field line_at fun(buf:integer, row:integer):string   строка с 0
---@hsl contract
local BufferPort = {}

return BufferPort
