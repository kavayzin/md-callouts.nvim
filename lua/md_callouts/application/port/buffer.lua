---Порт буфера (словарь #1: «буфер — строки документа; Neovim виден только через порт»). Сценарию нужно
---ровно это: сколько строк, какая строка и пачка строк (разбор с нуля читает буфер одним вызовом, а не по
---строке на вызов — П-2). Читает текущее содержимое, ничего не помнит.
---@class md_callouts.BufferPort
---@field line_count fun(buf:integer):integer
---@field lines fun(buf:integer, first:integer, last:integer):string[]   строки `first`..`last` не включая, с 0
---@field line_at fun(buf:integer, row:integer):string   строка с 0
---@hsl contract
local BufferPort = {}

return BufferPort
