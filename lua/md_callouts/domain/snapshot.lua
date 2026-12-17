--# selene: allow(unused_variable)
-- Снимок раскраски документа. Каркас #2.
local scan = require("md_callouts.domain.scan")

---Снимок разбора документа: состояние автомата в начале каждой строки и раскраска каждой строки. Строится с
---нуля или пересчётом от правленой строки до строки, где состояние сошлось со старым (закон префикса,
---паттерн «инкрементальный лексер с точками синхронизации»). Пересчёт даёт тот же снимок, что и разбор с нуля.
---Снимок публичен (#7: inspect и раскраска делят один разбор).
---Хранение (П-2): параллельные массивы `states[row]` и `paintings[row]` (второй разрежен, только у выносок);
---на строку без смены состояния память не берётся — запись ссылается на то же значение `State`. Разбор с нуля —
---цикл по строкам без замыканий. Типы `Edit` и `State` здесь только в аннотациях: `require` им не нужен.
---@class md_callouts.Snapshot
---@hsl value
local Snapshot = {}
Snapshot.__index = Snapshot

---@param lines string[]
---@param kinds md_callouts.Kinds
---@return md_callouts.Snapshot
function Snapshot.scan(lines, kinds)
  error("не сделано: шаг 4", 0)
end

---Ответ — «строки, метки которых надо переставить» (П-6), а не «раскраска которых изменилась»: Neovim склеивает
---метки стёртых строк в строку `first`, а при удалении хвоста относит их за последнюю строку, поэтому ответ
---всегда включает `first..max(last_new, first+1)` и все строки до схождения состояний; если он доходит до
---конца текста, `last == line_count` — и порт чистит метки до конца буфера, включая стоящие ниже последней строки.
---@param edit md_callouts.Edit
---@param line_count integer  строк в тексте после правки
---@param line_at fun(row:integer):string  строка текста после правки (чистая читалка: порт буфера)
---@param kinds md_callouts.Kinds
---@return md_callouts.Snapshot
---@return {first:integer, last:integer}  строки (с 0, `last` не включая), метки которых надо переставить
function Snapshot:rescan(edit, line_count, line_at, kinds)
  error("не сделано: шаг 5", 0)
end

---@param row integer  строка с 0
---@return md_callouts.Painting|nil
function Snapshot:painting(row)
  error("не сделано: шаг 4", 0)
end

---@return integer
function Snapshot:line_count()
  error("не сделано: шаг 4", 0)
end

return Snapshot
