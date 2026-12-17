-- Шаг автомата «продолжение контейнеров». Каркас #2.

local cells = require("md_callouts.domain.cells")

local M = {}

local byte = string.byte
local GREATER, SPACE, TAB = 62, 32, 9

---Шаг 1 автомата: сколько открытых контейнеров состояния продолжаются этой строкой и где кончается их префикс.
---Цитата продолжается знаком `>` (до трёх клеток отступа, один необязательный пробел после; таб после `>` съедается
---частично), пункт — отступом после префикса родителей не меньше `Container.width` или пустой строкой, кроме
---пустого пункта (`Container.empty`): пустая строка его не продолжает. Идёт снаружи внутрь и останавливается на
---первом контейнере, который не продолжился. Ответ — числа, не таблицы: строка без смены состояния память не берёт
---(П-2). Позиция префикса — пара (байт, столбец в клетках): без столбца частично съеденный таб терялся
---(`\tfoo` в пункте с содержимым со 2-й клетки не даёт код отступом); клетки считает `cells`.
---@param containers md_callouts.Container[]
---@param line string
---@return integer matched  сколько контейнеров снаружи продолжились (0..#containers)
---@return integer col      байт после префикса продолжившихся контейнеров (с 0); при частично съеденном табе — байт таба
---@return integer column   столбец этой позиции в клетках
---@return boolean blank    после префикса только пробелы и табы
---@hsl pure
function M.containers(containers, line)
  local col, column = 0, 0
  local matched = 0
  for i = 1, #containers do
    local container = containers[i]
    local at, now, indent = cells.first_nonblank(line, col, column)
    local b = byte(line, at + 1)
    if container.kind == "quote" then
      if indent >= 4 or b ~= GREATER then
        break
      end
      col, column = at + 1, now + 1
      local next_byte = byte(line, col + 1)
      if next_byte == SPACE or next_byte == TAB then
        col, column = cells.shift(line, col, column, 1)
      end
    elseif b == nil then
      if container.empty then
        break
      end
      col, column = at, now
    elseif indent >= container.width then
      col, column = cells.shift(line, col, column, container.width)
    else
      break
    end
    matched = i
  end
  local at = cells.first_nonblank(line, col, column)
  return matched, col, column, byte(line, at + 1) == nil
end

return M
