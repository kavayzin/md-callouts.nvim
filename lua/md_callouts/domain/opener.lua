-- Шаг автомата «начало блока». Каркас #2.
-- ОБХОД: импорты `container` и `leaf` — шаг строит новые контейнеры (`Container.quote`, `Container.item`) и
-- листы (`Leaf.paragraph`, `fence`, `code`, `html`), а в каркасе их у `opener` нет (план: шесть импортов).
local Container = require("md_callouts.domain.container")
local Leaf = require("md_callouts.domain.leaf")
local Marker = require("md_callouts.domain.marker")
local Symbol = require("md_callouts.domain.symbol")
local Painting = require("md_callouts.domain.painting")
local cells = require("md_callouts.domain.cells")
local html = require("md_callouts.domain.html")
local starts = require("md_callouts.domain.starts")

local M = {}

---Контейнеры `containers[1..matched]`: тот же массив, если продолжились все.
---@param containers md_callouts.Container[]
---@param matched integer
---@return md_callouts.Container[]
---@hsl pure
local function prefix(containers, matched)
  if matched == #containers then
    return containers
  end
  return { unpack(containers, 1, matched) }
end

---Контейнеры, у которых самый вложенный пункт получил потомка: пустой пункт заменён на `Container:filled()`.
---@param cs md_callouts.Container[]
---@return md_callouts.Container[]
---@hsl pure
local function filled(cs)
  local n = #cs
  if n == 0 or not cs[n].empty then
    return cs
  end
  local out = { unpack(cs) }
  out[n] = cs[n]:filled()
  return out
end

---Контейнеры с новым самым вложенным контейнером `c` (прежний самый вложенный получил потомка).
---@param cs md_callouts.Container[]
---@param c md_callouts.Container
---@return md_callouts.Container[]
---@hsl pure
local function push(cs, c)
  local out = { unpack(cs) }
  local n = #out
  if n > 0 then
    out[n] = out[n]:filled()
  end
  out[n + 1] = c
  return out
end

---Разделитель: три и больше одинаковых `*` `_` `-`, между ними только пробелы и табы.
---@param line string
---@param col integer  первый непробельный байт
---@return boolean
---@hsl pure
local function thematic(line, col)
  local c = line:byte(col + 1)
  if c ~= 42 and c ~= 95 and c ~= 45 then
    return false
  end
  local count = 0
  for i = col + 1, #line do
    local b = line:byte(i)
    if b == c then
      count = count + 1
    elseif b ~= 32 and b ~= 9 then
      return false
    end
  end
  return count >= 3
end

---Шаг 3 автомата: строка начинает новые блоки — цитаты (`>`), пункты (`Marker.read`), ограждение, блок кода
---отступом, HTML-блок (`html.start`), ATX-заголовок, разделитель, setext — или остаётся продолжением абзаца
---(в том числе ленивым). Если после маркера пункта стоит символ вида (`Symbol.read` и `Kinds:get`), пункт —
---выноска: ответ несёт раскраску строки и абзац выноски. Выноска возможна только в строке маркера и только если
---первый абзац пункта начат в ней (пункт, чей маркер последний в строке: самый вложенный маркер строки решает).
---Правило «пункт — выноска» живёт здесь, потому что только здесь известны и маркер, и символ, и контекст
---контейнеров; снаружи его не повторяют.
---
---Что решает открытый лист и ленивость (правила начала блока, которые зависят от абзаца):
---  · пока абзац открыт, не перебивают его: пустой пункт, упорядоченный пункт с номером не 1 (`Marker.interrupts`),
---    HTML-блок вида 7, код отступом;
---  · подчёркивание setext (`===`, `---`) читается только при открытом абзаце и только не лениво: оно закрывает
---    абзац (лист nil), раскраски у строки подчёркивания нет;
---  · ленивая строка (`matched < #containers`, лист — абзац, строка пуста не бывает): если она не начинает блок,
---    она продолжает абзац, все контейнеры остаются, цвет — по `leaf.kind` (`opener.continues`); если начинает —
---    не продолжившиеся контейнеры закрыты. Лист не абзац и контейнеры не все продолжились — лист закрыт;
---  · когда пункт, ещё `empty`, получает потомка (любой блок или продолжение абзаца в нём), он заменяется на
---    `Container:filled()` — это единственное место сброса признака.
---Правило ответа: **те же значения — абзац продолжен.** Если строка только продолжает открытый абзац, `containers`
---и `leaf` — те самые аргументы (`rawequal`, не копии), раскраска — `opener.continues` (nil у обычного абзаца);
---`scan.line` по этому признаку возвращает прежнее состояние тем же объектом (П-2). Любой другой ответ — новое
---состояние: контейнеры после строки (префикс `matched`, затем новые) и лист после строки.
---Пустая строка при закрытом листе ничего не открывает: ответ `containers[1..matched]`, лист nil, раскраски нет.
---@param containers md_callouts.Container[]  контейнеры состояния целиком (не только продолжившиеся)
---@param matched integer  сколько из них продолжились этой строкой (`continue.containers`); `matched < #containers` — строка ленивая
---@param leaf md_callouts.Leaf|nil  лист состояния, не поглощённый строкой (`leaf_step.continue`)
---@param line string
---@param col integer     байт после префикса продолженных контейнеров
---@param column integer  столбец этого байта (клетки); пара — позиция, частичный таб — см. `cells`
---@param kinds md_callouts.Kinds
---@return md_callouts.Container[] containers  контейнеры после строки (тот же массив, если абзац продолжен)
---@return md_callouts.Leaf|nil leaf  лист после строки
---@return md_callouts.Painting|nil painting
---@hsl pure
function M.open(containers, matched, leaf, line, col, column, kinds)
  local len = #line
  if
    leaf ~= nil and (leaf.type ~= "paragraph" or cells.first_nonblank(line, col, column) >= len)
  then
    leaf = nil -- лист не абзац при ленивой строке, пустая строка ленивой не бывает
  end
  if not starts.can_open(line, col, column) then
    if leaf ~= nil then
      return containers, leaf, M.continues(leaf, line, col)
    end
    if cells.first_nonblank(line, col, column) >= len then
      return prefix(containers, matched), nil, nil
    end
    return filled(prefix(containers, matched)), Leaf.paragraph(nil), nil
  end
  local cs = prefix(containers, matched)
  local open_p = leaf ~= nil -- абзац открыт, строка ещё ничего не начала
  local interruptible = open_p and matched == #containers -- открыт и не ленив
  local fresh = nil -- байт самого вложенного маркера строки, если после него ничего не начато
  local off, at = col, column
  while starts.can_open(line, off, at) do
    local nns, nnc, indent = cells.first_nonblank(line, off, at)
    if indent >= 4 then
      if open_p then
        break
      end
      return filled(cs), Leaf.code(), nil
    end
    local c0 = line:byte(nns + 1)
    if c0 == 62 then
      off, at = nns + 1, nnc + 1
      local b = line:byte(off + 1)
      if b == 32 or b == 9 then
        off, at = cells.shift(line, off, at, 1)
      end
      cs = push(cs, Container.quote())
      fresh = nil
    else
      if c0 == 35 then
        local stop = line:match("^#+()", nns + 1)
        local after = line:byte(stop)
        if stop - nns - 1 <= 6 and (after == nil or after == 32 or after == 9) then
          return filled(cs), nil, nil
        end
      elseif c0 == 96 or c0 == 126 then
        local ch = string.char(c0)
        local stop = line:match("^" .. ch .. "+()", nns + 1)
        local run = stop - nns - 1
        if run >= 3 and (c0 == 126 or not line:find("`", stop, true)) then
          return filled(cs), Leaf.fence(ch, run, indent), nil
        end
      elseif c0 == 60 then
        local html_end = html.start(line, nns, open_p)
        if html_end then
          local next_leaf = not html.ends(html_end, line, nns) and Leaf.html(html_end) or nil
          return filled(cs), next_leaf, nil
        end
      end
      if
        interruptible and (line:match("^=+[ \t]*$", nns + 1) or line:match("^%-+[ \t]*$", nns + 1))
      then
        return containers, nil, nil
      end
      if thematic(line, nns) then
        return filled(cs), nil, nil
      end
      local m = Marker.read(line, nns, nnc)
      if not m or (interruptible and not m.interrupts) then
        break
      end
      cs = push(cs, Container.item(nnc - at + m.width, m.empty))
      off, at = m.text_col, nnc + m.width
      fresh = m.col
    end
    open_p, interruptible = false, false
  end
  if open_p then
    return containers, leaf, M.continues(leaf, line, col)
  end
  local text = cells.first_nonblank(line, off, at)
  if text >= len then
    return cs, nil, nil
  end
  local symbol = fresh and Symbol.read(line, text)
  local kind = symbol and kinds:get(symbol.text)
  local painting = kind
      and Painting.new(
        kind,
        { col = fresh, end_col = len },
        symbol,
        line:find("%S", symbol.end_col + 1) ~= nil
      )
    or nil
  return filled(cs), Leaf.paragraph(kind), painting
end

---Раскраска строки, продолжающей абзац выноски: от первого непробельного байта после префиксов до конца строки,
---в виде абзаца (`leaf.kind`); nil у обычного абзаца и у пустой строки. Единственное место этой раскраски: её
---берут и `opener.open` (ветка «абзац продолжен»), и быстрый путь `scan.line`.
---@param leaf md_callouts.Leaf  абзац
---@param line string
---@param col integer  байт после префикса (с 0)
---@return md_callouts.Painting|nil
---@hsl pure
function M.continues(leaf, line, col)
  local kind = leaf.kind
  if kind == nil then
    return nil
  end
  local text = cells.first_nonblank(line, col, cells.column(line, col))
  if text >= #line then
    return nil
  end
  return Painting.new(kind, { col = text, end_col = #line }, nil)
end

return M
