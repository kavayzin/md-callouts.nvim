-- Снимок раскраски документа. Каркас #2.
local scan = require("md_callouts.domain.scan")
local State = require("md_callouts.domain.state")

---Снимок разбора документа: состояние автомата в начале каждой строки и раскраска каждой строки. Строится с
---нуля или пересчётом от правленой строки до строки, где состояние сошлось со старым (закон префикса,
---паттерн «инкрементальный лексер с точками синхронизации»). Пересчёт даёт тот же снимок, что и разбор с нуля.
---Снимок публичен (#7: inspect и раскраска делят один разбор).
---Хранение (П-2): параллельные массивы `states[row]` и `paintings[row]` (второй разрежен, только у выносок);
---на строку без смены состояния память не берётся — запись ссылается на то же значение `State`. Разбор с нуля —
---цикл по строкам без замыканий. Тип `Edit` здесь только в аннотациях: `require` ему не нужен; `State` нужен — разбор начинается с `State.initial()`.
---Поля (читает только сам `Snapshot`; снаружи — методы): `states[i]` — состояние в начале строки с номером `i`
---(с 1; номер строки с 0 — `i - 1`); `paintings[i]` — раскраска строки `i`, разрежен: ключа нет у строки без
---выноски; `count` — строк в тексте (не меньше 1: в буфере Neovim всегда есть строка; пустой `lines` даёт `count = 1`). Дополнительно `states[count + 1]` — состояние после последней строки: от него начинается пересчёт правки в конце текста.
---@class md_callouts.Snapshot
---@field states md_callouts.State[]
---@field paintings table<integer, md_callouts.Painting>
---@field count integer
---@hsl value
local Snapshot = {}
Snapshot.__index = Snapshot

---@param lines string[]
---@param kinds md_callouts.Kinds
---@return md_callouts.Snapshot
function Snapshot.scan(lines, kinds)
  local count = math.max(#lines, 1)
  local states, paintings = {}, {}
  local state = State.initial()
  for i = 1, count do
    states[i] = state
    state, paintings[i] = scan.line(state, lines[i] or "", kinds)
  end
  states[count + 1] = state
  return setmetatable({ states = states, paintings = paintings, count = count }, Snapshot)
end

---Ответ — «строки, метки которых надо переставить» (П-6), а не «раскраска которых изменилась»: Neovim склеивает
---метки стёртых строк в строку `first`, а при удалении хвоста относит их за последнюю строку, поэтому ответ
---всегда включает `first..max(last_new, first+1)` и все строки до схождения состояний; если он доходит до
---конца текста, `last == line_count` — и порт чистит метки до конца буфера, включая стоящие ниже последней строки.
---Край: правка в конце текста, когда `edit.first == line_count` (хвост удалён, новых строк нет), даёт
---`{ first = line_count, last = line_count }` — пустой отрезок строк с признаком «до конца буфера»: порт чистит метки,
---стоящие ниже последней строки, строк не ставит. Ответ не выходит за `line_count`: `last = min(…, line_count)`;
---`first <= last <= line_count` всегда.
---@param edit md_callouts.Edit
---@param line_count integer  строк в тексте после правки
---@param line_at fun(row:integer):string  строка текста после правки (чистая читалка: порт буфера)
---@param kinds md_callouts.Kinds
---@return md_callouts.Snapshot
---@return {first:integer, last:integer}  строки (с 0, `last` не включая), метки которых надо переставить
function Snapshot:rescan(edit, line_count, line_at, kinds)
  local shift = edit.last_new - edit.last_old
  local old_states, old_paintings = self.states, self.paintings
  local states, paintings = {}, {}
  -- Строки до правки и состояние в начале правленой строки прежние (закон префикса).
  for i = 1, edit.first do
    states[i] = old_states[i]
    paintings[i] = old_paintings[i]
  end
  local state = old_states[edit.first + 1]
  states[edit.first + 1] = state
  local row = edit.first
  local converged = false
  while row < line_count do
    -- От первой неправленой строки сходимость: то же состояние, что было в этой строке до правки.
    if row >= edit.last_new and state:equals(old_states[row - shift + 1]) then
      converged = true
      break
    end
    state, paintings[row + 1] = scan.line(state, line_at(row), kinds)
    row = row + 1
    states[row + 1] = state
  end
  if converged then
    for i = row + 1, line_count + 1 do
      states[i] = old_states[i - shift]
      paintings[i] = old_paintings[i - shift]
    end
  end
  local snapshot =
    setmetatable({ states = states, paintings = paintings, count = line_count }, Snapshot)
  return snapshot,
    { first = edit.first, last = math.min(math.max(row, edit.first + 1), line_count) }
end

---@param row integer  строка с 0
---@return md_callouts.Painting|nil
function Snapshot:painting(row)
  return self.paintings[row + 1]
end

---@return integer
function Snapshot:line_count()
  return self.count
end

return Snapshot
