-- Снимок раскраски документа. Каркас #2.
local scan = require("md_callouts.domain.scan")
local State = require("md_callouts.domain.state")

-- Строк в куске снимка: правка пересобирает только куски вокруг себя.
local CHUNK = 512

---Снимок разбора документа: состояние автомата в начале каждой строки и раскраска каждой строки. Строится с
---нуля или пересчётом от правленой строки до строки, где состояние сошлось со старым (закон префикса,
---паттерн «инкрементальный лексер с точками синхронизации»). Пересчёт даёт тот же снимок, что и разбор с нуля.
---Снимок публичен (#7: inspect и раскраска делят один разбор).
---Хранение (П-2) — список кусков (паттерн «верёвка»: неизменные куски общие у старого и нового снимка). Кусок —
---окно `from + 1 .. from + count` в паре параллельных массивов `states` и `paintings` (второй разрежен, только у
---выносок); массивы не меняют, окна разных кусков делят один массив. Разбор с нуля кладёт все строки в одну пару
---массивов и режет её на окна; пересчёт после правки кладёт в новую пару только строки своих кусков — от начала
---куска с `first` до конца куска со строкой схождения — и берёт прочие куски старого снимка как есть, поэтому
---правка строки не зависит от длины документа. Кусок, кроме последнего, не короче `CHUNK / 2` строк:
---короткий пересобранный отрезок забирает следующий кусок. На строку без смены состояния память не берётся —
---запись ссылается на то же значение `State`.
---Поля (читает только сам `Snapshot`; снаружи — методы): `chunks` — куски по порядку; `starts[k]` — номер (с 0)
---первой строки куска `k`; `count` — строк в тексте.
---@class md_callouts.Snapshot
---@field chunks {states:md_callouts.State[], paintings:table<integer, md_callouts.Painting>, from:integer, count:integer}[]
---@field starts integer[]
---@field count integer
---@hsl value
local Snapshot = {}
Snapshot.__index = Snapshot

---Снимок из кусков `chunks[1..keep]`, строк `1..n` массивов `states` и `paintings`, нарезанных на куски не длиннее
---`CHUNK` (поровну), и кусков `chunks[resume..]`. Единственный конструктор значения.
---@param chunks table[]  куски прежнего снимка
---@param keep integer
---@param states md_callouts.State[]
---@param paintings table<integer, md_callouts.Painting>
---@param n integer
---@param resume integer
---@return md_callouts.Snapshot
function Snapshot.of(chunks, keep, states, paintings, n, resume)
  local out, starts, row = {}, {}, 0
  for k = 1, keep do
    out[k], starts[k], row = chunks[k], row, row + chunks[k].count
  end
  local parts = math.ceil(n / CHUNK)
  for part = 1, parts do
    local from, to = math.floor((part - 1) * n / parts), math.floor(part * n / parts)
    local k = #out + 1
    out[k] = { states = states, paintings = paintings, from = from, count = to - from }
    starts[k], row = row, row + to - from
  end
  for k = resume, #chunks do
    local at = #out + 1
    out[at], starts[at], row = chunks[k], row, row + chunks[k].count
  end
  return setmetatable({ chunks = out, starts = starts, count = row }, Snapshot)
end

---@param lines string[]
---@param kinds md_callouts.Kinds
---@return md_callouts.Snapshot
function Snapshot.scan(lines, kinds)
  local states, paintings = {}, {}
  local state = State.initial()
  for i = 1, #lines do
    states[i] = state
    local painting
    state, painting = scan.line(state, lines[i], kinds)
    paintings[i] = painting
  end
  return Snapshot.of({}, 0, states, paintings, #lines, 1)
end

---Кусок со строкой `row` (с 0, `0 <= row < count`): двоичный поиск по `starts`.
---@param row integer
---@return integer k
function Snapshot:chunk(row)
  local starts = self.starts
  local lo, hi = 1, #starts
  while lo < hi do
    local mid = math.floor((lo + hi + 1) / 2)
    if starts[mid] <= row then
      lo = mid
    else
      hi = mid - 1
    end
  end
  return lo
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
  local chunks, starts = self.chunks, self.starts
  local first = math.min(edit.first, self.count, line_count)
  -- пересобираются строки с начала куска, где `first` (за концом прежнего текста — последнего куска)
  local keep = #chunks == 0 and 0 or self:chunk(math.min(first, self.count - 1)) - 1
  local states, paintings, n = {}, {}, 0
  local function take(k, i) -- строка `i` (с 1) куска `k` прежнего снимка — в новые массивы
    local c = chunks[k]
    n = n + 1
    states[n], paintings[n] = c.states[c.from + i], c.paintings[c.from + i]
  end
  for row = starts[keep + 1] or 0, first - 1 do
    take(keep + 1, row - starts[keep + 1] + 1)
  end
  -- состояние в начале строки `first` (с 0): прежнее, а за концом прежнего текста — после его последней строки
  local state = self:state(first)
  if state == nil then
    state = first == 0 and State.initial()
      or scan.line(self:state(first - 1), line_at(first - 1), kinds)
  end
  local row = first
  while row < line_count do
    if row >= edit.last_new then
      local old = self:state(row - delta)
      if old ~= nil and state:equals(old) then
        break
      end
    end
    n = n + 1
    states[n] = state
    local painting
    state, painting = scan.line(state, line_at(row), kinds)
    paintings[n] = painting
    row = row + 1
  end
  local stop, resume = row, #chunks + 1
  if stop < line_count then
    -- до конца куска со строкой схождения; короткий отрезок забирает и следующий кусок
    local k = self:chunk(stop - delta)
    for i = stop - delta - starts[k] + 1, chunks[k].count do
      take(k, i)
    end
    resume = k + 1
    if n < CHUNK / 2 and resume <= #chunks then
      for i = 1, chunks[resume].count do
        take(resume, i)
      end
      resume = resume + 1
    end
  end
  local last = math.min(math.max(stop, edit.last_new + 1), line_count)
  return Snapshot.of(chunks, keep, states, paintings, n, resume), { first = first, last = last }
end

---@param row integer  строка с 0
---@return md_callouts.State|nil  состояние в начале строки; nil за концом текста
function Snapshot:state(row)
  if row < 0 or row >= self.count then
    return nil
  end
  local k = self:chunk(row)
  local c = self.chunks[k]
  return c.states[c.from + row - self.starts[k] + 1]
end

---@param row integer  строка с 0
---@return md_callouts.Painting|nil
function Snapshot:painting(row)
  if row < 0 or row >= self.count then
    return nil
  end
  local k = self:chunk(row)
  local c = self.chunks[k]
  return c.paintings[c.from + row - self.starts[k] + 1]
end

---@return integer
function Snapshot:line_count()
  return self.count
end

return Snapshot
