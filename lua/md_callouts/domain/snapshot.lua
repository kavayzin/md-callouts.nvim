--# selene: allow(unused_variable)
-- Снимок раскраски документа. Каркас #2.
local scan = require("md_callouts.domain.scan")
local State = require("md_callouts.domain.state")
local Edit = require("md_callouts.domain.edit")

---Снимок разбора документа: состояние автомата в начале каждой строки и раскраска каждой строки. Строится с
---нуля или пересчётом от правленой строки до строки, где состояние сошлось со старым (закон префикса,
---паттерн «инкрементальный лексер с точками синхронизации»). Пересчёт даёт тот же снимок, что и разбор с нуля.
---Снимок публичен (#7: inspect и раскраска делят один разбор).
---@class md_callouts.Snapshot
---@hsl value
local Snapshot = {}
Snapshot.__index = Snapshot

---@param lines string[]
---@param kinds md_callouts.Kinds
---@return md_callouts.Snapshot
function Snapshot.scan(lines, kinds)
  error("не сделано: шаг 3", 0)
end

---@param edit md_callouts.Edit
---@param line_count integer  строк в тексте после правки
---@param line_at fun(row:integer):string  строка текста после правки (чистая читалка: порт буфера)
---@param kinds md_callouts.Kinds
---@return md_callouts.Snapshot
---@return {first:integer, last:integer}  строки (с 0, `last` не включая), раскраска которых изменилась
function Snapshot:rescan(edit, line_count, line_at, kinds)
  error("не сделано: шаг 4", 0)
end

---@param row integer  строка с 0
---@return md_callouts.Painting|nil
function Snapshot:painting(row)
  error("не сделано: шаг 3", 0)
end

---@return integer
function Snapshot:line_count()
  error("не сделано: шаг 3", 0)
end

return Snapshot
