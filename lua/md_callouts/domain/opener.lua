-- Шаг автомата «начало блока». Каркас #2.
local Container = require("md_callouts.domain.container")
local Leaf = require("md_callouts.domain.leaf")
local Marker = require("md_callouts.domain.marker")
local Symbol = require("md_callouts.domain.symbol")
local Painting = require("md_callouts.domain.painting")
local cells = require("md_callouts.domain.cells")
local html = require("md_callouts.domain.html")
local starts = require("md_callouts.domain.starts")

local M = {}

local byte, find = string.byte, string.find
local SPACE, TAB = 32, 9

local H = {}

---Копия первых `count` контейнеров: неизменный массив состояния остаётся общим.
---@hsl pure
function H.prefix(containers, count)
  local out = {}
  for i = 1, count do
    out[i] = containers[i]
  end
  return out
end

---Пустой пункт, получивший потомка, заменяется на `filled()`: единственное место сброса признака.
---@hsl pure
function H.fill_last(list)
  local last = list[#list]
  if last ~= nil and last.empty then
    list[#list] = last:filled()
  end
  return list
end

---Контейнеры блока, начатого строкой: продолженные плюс начатые этой строкой.
---@hsl pure
function H.begin(containers, matched, started)
  started = started or H.prefix(containers, matched)
  return H.fill_last(started)
end

---Контейнеры после строки, которая ничего не начала: тот же массив, если продолжились все.
---@hsl pure
function H.settled(containers, matched)
  if matched == #containers then
    return containers
  end
  return H.prefix(containers, matched)
end

---ATX-заголовок: от одного до шести `#`, дальше пробел, таб или конец строки.
---@hsl pure
function H.is_atx(line, at)
  local run = string.match(line, "^#+", at + 1)
  if run == nil or #run > 6 then
    return false
  end
  local after = byte(line, at + #run + 1)
  return after == nil or after == SPACE or after == TAB
end

---Открывающее ограждение: три знака и больше; в строке информации обратных кавычек нет. Ответ — знак и длина ряда либо nil.
---@hsl pure
function H.fence_start(line, at)
  local b = byte(line, at + 1)
  if b ~= 96 and b ~= 126 then
    return nil
  end
  local char = b == 96 and "`" or "~"
  local run = string.match(line, "^" .. char .. "+", at + 1)
  if #run < 3 or (char == "`" and find(line, "`", at + #run + 1, true)) then
    return nil
  end
  return char, #run
end

---Подчёркивание setext: ряд `=` или `-` и дальше только пробелы и табы.
---@hsl pure
function H.is_setext(line, at)
  local b = byte(line, at + 1)
  return (b == 61 and find(line, "^=+[ \t]*$", at + 1) ~= nil)
    or (b == 45 and find(line, "^%-+[ \t]*$", at + 1) ~= nil)
end

---Разделитель: три знака `*`, `_` или `-` одного вида и больше, между ними пробелы и табы.
---@hsl pure
function H.is_thematic(line, at)
  local b = byte(line, at + 1)
  if b ~= 42 and b ~= 95 and b ~= 45 then
    return false
  end
  local count = 0
  for i = at + 1, #line do
    local c = byte(line, i)
    if c == b then
      count = count + 1
    elseif c ~= SPACE and c ~= TAB then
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
---  · пока абзац открыт и строка не ленивая (все контейнеры продолжились), не перебивают его пункты с
---    `Marker.interrupts == false` (пустой, упорядоченный с номером не 1); у ленивой строки поле не действует;
---  · HTML-блок вида 7 и код отступом не перебивают абзац ни обычной, ни ленивой строкой;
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
---Пустая строка при закрытом листе ничего не открывает: ответ `containers[1..matched]`, лист nil, раскраски нет;
---пустая строка при `matched < #containers` закрывает абзац — это правило `opener`, а не факт.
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
  local total = #containers
  local in_paragraph = leaf ~= nil and leaf.type == "paragraph"
  -- Контейнер строки — сам абзац: все контейнеры продолжились, абзац открыт (правила «перебить» действуют).
  local direct = in_paragraph and matched == total
  local started = nil -- контейнеры после строки; nil — пока ни одного нового
  local marker = nil -- маркер пункта, если последний начатый строкой контейнер — пункт
  while true do
    local at, now, indent = cells.first_nonblank(line, col, column)
    if byte(line, at + 1) == nil then
      return started or H.settled(containers, matched), nil, nil
    end
    if not starts.can_open(line, col, column) then
      col, column = at, now
      break
    end
    col, column = at, now
    local b = byte(line, at + 1)
    local grown = false
    if indent < 4 and b == 62 then
      started = H.begin(containers, matched, started)
      col, column = at + 1, now + 1
      local after = byte(line, col + 1)
      if after == SPACE or after == TAB then
        col, column = cells.shift(line, col, column, 1)
      end
      started[#started + 1] = Container.quote()
      marker, in_paragraph, direct, grown = nil, false, false, true
    elseif indent < 4 then
      if b == 35 and H.is_atx(line, at) then
        return H.begin(containers, matched, started), nil, nil
      end
      local char, len = H.fence_start(line, at)
      if char ~= nil then
        return H.begin(containers, matched, started), Leaf.fence(char, len, indent), nil
      end
      local html_end = b == 60 and html.start(line, at, in_paragraph) or nil
      if html_end ~= nil then
        local block = not html.ends(html_end, line, col) and Leaf.html(html_end) or nil
        return H.begin(containers, matched, started), block, nil
      end
      if direct and H.is_setext(line, at) then
        return containers, nil, nil
      end
      if H.is_thematic(line, at) then
        return H.begin(containers, matched, started), nil, nil
      end
      local read = Marker.read(line, at, now)
      if read ~= nil and (not direct or read.interrupts) then
        started = H.begin(containers, matched, started)
        started[#started + 1] = Container.item(indent + read.width, read.empty)
        col, column = read.text_col, now + read.width
        marker, in_paragraph, direct, grown = read, false, false, true
      end
    end
    if not grown then
      if indent >= 4 and not in_paragraph then
        return H.begin(containers, matched, started), Leaf.code(), nil
      end
      break
    end
  end
  if started == nil and in_paragraph then
    -- Абзац продолжен (в том числе лениво): те же значения.
    return containers, leaf, M.continues(leaf, line, col)
  end
  started = H.begin(containers, matched, started)
  if marker ~= nil then
    local symbol = Symbol.read(line, col)
    local kind = kinds:get(symbol.text)
    if kind ~= nil then
      return started,
        Leaf.paragraph(kind),
        Painting.new(kind, { col = marker.col, end_col = #line }, symbol)
    end
  end
  return started, Leaf.paragraph(nil), nil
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
  if leaf.kind == nil then
    return nil
  end
  local at = cells.first_nonblank(line, col, 0)
  if byte(line, at + 1) == nil then
    return nil
  end
  return Painting.new(leaf.kind, { col = at, end_col = #line }, nil)
end

return M
