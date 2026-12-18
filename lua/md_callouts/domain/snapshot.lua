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
---окно `from + 1 .. from + count` в паре параллельных массивов `states` и `paintings` (второй разрежен: ключ есть
---только у выноски, nil в него не пишут — LuaJIT заводит узел и под nil, замер на 100 000 строк: 35 мс против 4);
---массивы не меняют, окна разных кусков делят один массив. Разбор с нуля кладёт все строки в одну пару
---массивов и режет её на окна; пересчёт после правки кладёт в новую пару только строки своих кусков — от начала
---куска с `first` до конца куска со строкой схождения — и берёт прочие куски старого снимка как есть, поэтому
---правка строки не зависит от длины документа. Пересобранный отрезок режется поровну на куски не длиннее `CHUNK`,
---поэтому кусков прибавляется только от вставки строк, удаление их не прибавляет. На строку без смены состояния
---память не берётся — запись ссылается на то же значение `State`.
---Поля (код плагина читает их только в самом `Snapshot`, снаружи — методы): `chunks` — куски по порядку, каждый
---непуст и не длиннее `CHUNK`; `starts[k]` — номер (с 0) первой строки куска `k`; `count` — строк в тексте.
---@class md_callouts.Snapshot
---@field chunks {states:md_callouts.State[], paintings:table<integer, md_callouts.Painting>, from:integer, count:integer}[]
---@field starts integer[]
---@field count integer
---@hsl value
local Snapshot = {}
Snapshot.__index = Snapshot

---Снимок из кусков `chunks[1..keep]`, строк `1..n` массивов `states` и `paintings`, нарезанных на куски не длиннее
---`CHUNK` (поровну), и кусков `chunks[resume..]` (без `resume` хвоста нет). Единственный конструктор значения.
---@param chunks table[]  куски прежнего снимка
---@param keep integer
---@param states md_callouts.State[]
---@param paintings table<integer, md_callouts.Painting>
---@param n integer
---@param resume integer|nil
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
  if resume then
    for k = resume, #chunks do
      local at = #out + 1
      out[at], starts[at], row = chunks[k], row, row + chunks[k].count
    end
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
    if painting then
      paintings[i] = painting
    end
  end
  return Snapshot.of({}, 0, states, paintings, #lines)
end

---Кусок со строкой `row` (с 0): двоичный поиск первого куска, который начинается после `row` (первый кусок
---начинается со строки 0 — с него поиск не начинают); ответ — кусок перед ним. За концом текста — последний кусок
---(у пустого снимка — 1).
---@param row integer
---@return integer k
function Snapshot:chunk(row)
  local starts = self.starts
  local lo, hi = 2, #starts + 1
  while lo < hi do
    local mid = math.floor((lo + hi) / 2)
    if starts[mid] <= row then
      lo = mid + 1
    else
      hi = mid
    end
  end
  return lo - 1
end

---Ответ — «строки, метки которых надо переставить» (П-6), а не «раскраска которых изменилась»: Neovim сносит
---метки стёртых строк в начало строки сразу за правкой — у правки, слитой из нескольких за такт, это может
---быть любая строка до `last_new` включительно (вставка выше, удаление ниже: метки удалённой строки ложатся
---в строку `last_new`), — а при удалении хвоста относит их за последнюю строку. Поэтому пересчёт идёт до схождения
---состояний не раньше строки после `last_new`, а ответ — ровно пересчитанные строки: `first..last_new` (вместе
---с `last_new`) и дальше до схождения; если он доходит до конца текста, `last == line_count` — и порт чистит
---метки до конца буфера, включая стоящие ниже последней строки.
---Край: правка в конце текста, когда `edit.first == line_count` (хвост удалён, новых строк нет), даёт
---`{ first = line_count, last = line_count }` — пустой отрезок строк с признаком «до конца буфера»: порт чистит метки,
---стоящие ниже последней строки, строк не ставит. `first <= last <= line_count` всегда.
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
  local keep = self:chunk(first) - 1
  local states, paintings, n = {}, {}, 0
  local function take(k, i) -- строка `i` (с 1) куска `k` прежнего снимка — в новые массивы
    local c = chunks[k]
    n = n + 1
    states[n] = c.states[c.from + i]
    if c.paintings[c.from + i] then
      paintings[n] = c.paintings[c.from + i]
    end
  end
  for i = 1, first - (starts[keep + 1] or first) do -- строки куска до `first`; у пустого снимка их нет
    take(keep + 1, i)
  end
  -- состояние в начале строки `first` (с 0): прежнее, а за концом прежнего текста — после его последней строки
  local state
  if first < self.count then
    state = self:state(first)
  elseif first == 0 then
    state = State.initial()
  else
    state = scan.line(self:state(first - 1), line_at(first - 1), kinds)
  end
  local row = first
  while row < line_count do
    if
      row > edit.last_new
      and row - delta < self.count
      and state:equals(self:state(row - delta))
    then
      break
    end
    n = n + 1
    states[n] = state
    local painting
    state, painting = scan.line(state, line_at(row), kinds)
    if painting then
      paintings[n] = painting
    end
    row = row + 1
  end
  local stop, resume = row, nil
  if stop < line_count then
    -- до конца куска со строкой схождения
    local k = self:chunk(stop - delta)
    for i = stop - delta - starts[k] + 1, chunks[k].count do
      take(k, i)
    end
    resume = k + 1
  end
  return Snapshot.of(chunks, keep, states, paintings, n, resume), { first = first, last = stop }
end

---Кусок со строкой `row` (с 0, `row < count`) и номер строки в его массивах.
---@param row integer
---@return table chunk
---@return integer i
function Snapshot:locate(row)
  local k = self:chunk(row)
  local c = self.chunks[k]
  return c, c.from + row - self.starts[k] + 1
end

---@param row integer  строка с 0, `row < count`
---@return md_callouts.State  состояние в начале строки
function Snapshot:state(row)
  local c, i = self:locate(row)
  return c.states[i]
end

---@param row integer  строка с 0, `row < count`
---@return md_callouts.Painting|nil
function Snapshot:painting(row)
  local c, i = self:locate(row)
  return c.paintings[i]
end

---@return integer
function Snapshot:line_count()
  return self.count
end

return Snapshot
