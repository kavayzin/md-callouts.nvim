--# selene: allow(unused_variable)
-- Сценарии «раскрасить буфер». Каркас #2.
local Snapshot = require("md_callouts.domain.snapshot")

local M = {}

---Раскраска с нуля: строки буфера → снимок → метки; снимок кладётся в память. Синхронна: результат виден к
---возврату (К1). Сначала `marks.clear(buf)`, затем постановка: после `:e!` в укоротившемся файле меток ниже
---конца нет (П-6). Буфер читается одним `buffer.lines` (П-2). Работает через порты, `vim` не знает.
---@param ports {buffer:md_callouts.BufferPort, marks:md_callouts.MarkPort, store:md_callouts.StorePort}
---@param kinds md_callouts.Kinds
---@param buf integer
---@hsl command
function M.full(ports, kinds, buf)
  error("не сделано: шаг 8", 0)
end

---Раскраска после правки: пересчёт снимка от правленой строки до схождения, метки строк из ответа `Snapshot:rescan` (П-6).
---Правка приходит значением (уже слитая за такт); буфер — тот, что правили, а не текущий (находка Н3).
---@param ports {buffer:md_callouts.BufferPort, marks:md_callouts.MarkPort, store:md_callouts.StorePort}
---@param kinds md_callouts.Kinds
---@param buf integer
---@param edit md_callouts.Edit
---@hsl command
function M.edited(ports, kinds, buf, edit)
  error("не сделано: шаг 8", 0)
end

---Снятие раскраски: свои метки и снимок буфера (disable, выгрузка буфера). Решение по снимку мёртвого буфера:
---чистить. `plugin.setup` ставит автокоманду `BufUnload` в своей группе (`clear = true`, одна на все буферы), она
---зовёт этот сценарий; в `BufUnload` буфер ещё жив, и метки снимаются без ошибки. Снимок не переживает выгрузку:
---при возврате в буфер `FileType` раскрашивает его с нуля. Снимок и подписку теми же словами держит К6.
---@param ports {marks:md_callouts.MarkPort, store:md_callouts.StorePort}
---@param buf integer
---@hsl command
function M.clear(ports, buf)
  error("не сделано: шаг 8", 0)
end

return M
