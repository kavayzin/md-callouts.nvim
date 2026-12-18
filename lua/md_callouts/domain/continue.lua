-- Шаг автомата «продолжение контейнеров». Каркас #2.

local cells = require("md_callouts.domain.cells")

local M = {}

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
  local col, column, matched = 0, 0, 0
  local len = #line
  for i = 1, #containers do
    local c = containers[i]
    local next_col, next_column, indent = cells.first_nonblank(line, col, column)
    if c.kind == "quote" then
      if indent >= 4 or line:byte(next_col + 1) ~= 62 then
        break
      end
      col, column = next_col + 1, next_column + 1
      local b = line:byte(col + 1)
      if b == 32 or b == 9 then
        col, column = cells.shift(line, col, column, 1)
      end
    elseif next_col >= len then
      if c.empty then
        break
      end
      col, column = next_col, next_column
    elseif indent >= c.width then
      col, column = cells.shift(line, col, column, c.width)
    else
      break
    end
    matched = i
  end
  return matched, col, column, cells.first_nonblank(line, col, column) >= len
end

return M
