-- Сценарий «разобрать строку» (#7). Только чтение.
local Snapshot = require("md_callouts.domain.snapshot")
local Diagnosis = require("md_callouts.domain.diagnosis")

local M = {}

---Разбор строки `row` буфера: тот же `Snapshot.scan`, что у раскраски, поэтому ответ равен нарисованному; плагин
---может быть выключен — ничего не рисуется и не запоминается.
---@param ports {buffer:md_callouts.BufferPort}
---@param kinds md_callouts.Kinds
---@param buf integer
---@param row integer  строка с 0
---@return md_callouts.Diagnosis
---@hsl command
function M.run(ports, kinds, buf, row)
  local lines = ports.buffer.lines(buf, 0, ports.buffer.line_count(buf))
  return Diagnosis.of(Snapshot.scan(lines, kinds), row, lines[row + 1], kinds)
end

return M
