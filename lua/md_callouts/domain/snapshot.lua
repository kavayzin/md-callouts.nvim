-- Снимок раскраски документа. Каркас #2.
local scan = require("md_callouts.domain.scan")
local State = require("md_callouts.domain.state")

---Снимок разбора документа: состояние автомата в начале каждой строки и раскраска каждой строки. Строится с
---нуля или пересчётом от правленой строки до строки, где состояние сошлось со старым (закон префикса,
---паттерн «инкрементальный лексер с точками синхронизации»). Пересчёт даёт тот же снимок, что и разбор с нуля.
---Снимок публичен (#7: inspect и раскраска делят один разбор).
---Хранение (П-2): параллельные массивы `states[row]` и `paintings[row]` (второй разрежен, только у выносок);
---на строку без смены состояния память не берётся — запись ссылается на то же значение `State`. Разбор с нуля —
---цикл по строкам без замыканий. Тип `Edit` здесь только в аннотациях; `State` нужен для `State.initial()` — начала разбора с нуля.
---Поля (читает только сам `Snapshot`; снаружи — методы): `states[i]` — состояние в начале строки с номером `i`
---(с 1; номер строки с 0 — `i - 1`); `paintings[i]` — раскраска строки `i`, разрежен: ключа нет у строки без
---выноски; `count` — строк в тексте (не меньше 1, даже при пустом `lines`: в буфере Neovim всегда есть строка).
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
  local count = #lines
  local states, paintings = {}, {}
  local state = State.initial()
  for i = 1, count do
    states[i] = state
    local painting
    state, painting = scan.line(state, lines[i], kinds)
    paintings[i] = painting
  end
  return setmetatable({ states = states, paintings = paintings, count = count }, Snapshot)
end

---Ответ — «строки, метки которых надо переставить» (П-6), а не «раскраска которых изменилась»: Neovim сносит
---метки стёртых строк в начало строки сразу за правкой — у правки, слитой из нескольких за такт, это может
---быть любая строка до `last_new` включительно (вставка выше, удаление ниже: метки удалённой строки ложатся
---в строку `last_new`), — а при удалении хвоста относит их за последнюю строку, поэтому ответ всегда включает
---`first..last_new` (вместе с `last_new`) и все строки до схождения состояний; если он доходит до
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
  local delta = edit.last_new - edit.last_old
  local old_states, old_paintings = self.states, self.paintings
  local first = math.min(edit.first, self.count, line_count)
  local states, paintings = {}, {}
  for i = 1, first do
    states[i] = old_states[i]
    paintings[i] = old_paintings[i]
  end
  -- состояние в начале строки `first` (с 0): прежнее, а за концом прежнего текста — после его последней строки
  local state = old_states[first + 1]
  if state == nil then
    state = first == 0 and State.initial()
      or scan.line(old_states[first], line_at(first - 1), kinds)
  end
  local row = first
  while row < line_count do
    if row >= edit.last_new then
      local old = old_states[row - delta + 1]
      if old ~= nil and state:equals(old) then
        break
      end
    end
    states[row + 1] = state
    local painting
    state, painting = scan.line(state, line_at(row), kinds)
    paintings[row + 1] = painting
    row = row + 1
  end
  local stop = row
  for i = stop + 1, line_count do
    states[i] = old_states[i - delta]
    paintings[i] = old_paintings[i - delta]
  end
  local last = math.min(math.max(stop, edit.last_new + 1), line_count)
  local snapshot =
    setmetatable({ states = states, paintings = paintings, count = line_count }, Snapshot)
  return snapshot, { first = first, last = last }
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
