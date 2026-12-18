-- Сценарии «раскрасить буфер». Каркас #2.
local Snapshot = require("md_callouts.domain.snapshot")

local M = {}
local H = {}

---Раскраски строк `first`..`last` (не включая) снимка по строкам: разреженная таблица «строка → раскраска»; nil
---в неё не пишут (LuaJIT заводит узел и под nil — см. `Snapshot`).
---@param snapshot md_callouts.Snapshot
---@param first integer
---@param last integer
---@return table<integer, md_callouts.Painting>
---@hsl pure
function H.paintings(snapshot, first, last)
  local out = {}
  for row = first, math.min(last, snapshot:line_count()) - 1 do
    local painting = snapshot:painting(row)
    if painting then
      out[row] = painting
    end
  end
  return out
end

---Раскраска с нуля: строки буфера → снимок → метки; снимок кладётся в память. Синхронна: результат виден к
---возврату (К1). Сначала `marks.clear(buf)`, затем постановка: после `:e!` в укоротившемся файле меток ниже
---конца нет (П-6). Буфер читается одним `buffer.lines` (П-2). Работает через порты, `vim` не знает.
---@param ports {buffer:md_callouts.BufferPort, marks:md_callouts.MarkPort, store:md_callouts.StorePort}
---@param kinds md_callouts.Kinds
---@param buf integer
---@hsl command
function M.full(ports, kinds, buf)
  ports.marks.clear(buf)
  local snapshot = Snapshot.scan(ports.buffer.lines(buf, 0, ports.buffer.line_count(buf)), kinds)
  ports.store.put(buf, snapshot)
  ports.marks.replace(
    buf,
    0,
    snapshot:line_count(),
    H.paintings(snapshot, 0, snapshot:line_count())
  )
end

---Раскраска после правки: пересчёт снимка от правленой строки до схождения, метки строк из ответа `Snapshot:rescan` (П-6).
---Правка приходит значением (уже слитая за такт); буфер — тот, что правили, а не текущий (находка Н3).
---@param ports {buffer:md_callouts.BufferPort, marks:md_callouts.MarkPort, store:md_callouts.StorePort}
---@param kinds md_callouts.Kinds
---@param buf integer
---@param edit md_callouts.Edit
---@hsl command
function M.edited(ports, kinds, buf, edit)
  local snapshot, dirty = ports.store
    .get(buf)
    :rescan(edit, ports.buffer.line_count(buf), function(row)
      return ports.buffer.line_at(buf, row)
    end, kinds)
  ports.store.put(buf, snapshot)
  ports.marks.replace(buf, dirty.first, dirty.last, H.paintings(snapshot, dirty.first, dirty.last))
end

---Снятие раскраски: свои метки и снимок буфера (disable, выгрузка буфера). Решение по снимку мёртвого буфера:
---чистить. `plugin.setup` ставит автокоманду `BufUnload` в своей группе (`clear = true`, одна на все буферы), она
---зовёт этот сценарий; в `BufUnload` буфер ещё жив, и метки снимаются без ошибки. Снимок не переживает выгрузку:
---при возврате в буфер `FileType` раскрашивает его с нуля. Снимок и подписку теми же словами держит К6.
---@param ports {marks:md_callouts.MarkPort, store:md_callouts.StorePort}
---@param buf integer
---@hsl command
function M.clear(ports, buf)
  ports.marks.clear(buf)
  ports.store.drop(buf)
end

return M
