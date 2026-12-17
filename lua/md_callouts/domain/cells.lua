-- Клетки строки: столбец с табами, первый непробельный знак, сдвиг на N клеток. Каркас #2.

local M = {}

local byte = string.byte
local SPACE, TAB = 32, 9

---Единственное место счёта клеток (CommonMark: таб — до ближайшего столбца, кратного 4; любой другой знак — одна
---клетка). `Marker.read`, `continue`, `leaf_step` и `opener` клетки сами не считают — зовут этот модуль.
---Позиция в строке — пара чисел: байт `col` (с 0) и столбец `column` (клетки от начала строки). Если `col`
---указывает на таб, а `column` лежит внутри таба, а не на его начале, таб съеден частично: остаток таба до
---ближайшего кратного 4 столбца — виртуальные пробелы, они считаются отступом (`\tfoo` в пункте, содержимое
---которого со 2-й клетки, оставляет 2 клетки отступа и не даёт кода отступом). Модуль чистый и числовой:
---таблиц не заводит (П-2).
---@param line string
---@param col integer  байт (с 0), столбец которого нужен
---@return integer column  столбец байта `col` от начала строки
---@hsl pure
function M.column(line, col)
  local column = 0
  for i = 1, math.min(col, #line) do
    local b = byte(line, i)
    if b == TAB then
      column = column + 4 - column % 4
    elseif b < 128 or b >= 192 then
      column = column + 1
    end
  end
  return column
end

---Первый непробельный знак (не пробел и не таб) с позиции `(col, column)`; до него — отступ.
---@param line string
---@param col integer     байт начала поиска (с 0)
---@param column integer  столбец этого байта
---@return integer col2     байт первого непробельного знака (длина строки, если его нет)
---@return integer column2  его столбец
---@return integer indent   клеток отступа от `column` до `column2` (виртуальные пробелы частичного таба — в счёте)
---@hsl pure
function M.first_nonblank(line, col, column)
  local at, now = col, column
  while true do
    local b = byte(line, at + 1)
    if b == SPACE then
      now = now + 1
    elseif b == TAB then
      now = now + 4 - now % 4
    else
      return at, now, now - column
    end
    at = at + 1
  end
end

---Сдвиг позиции на `n` клеток вправо по пробелам и табам; на непробельном знаке останавливается. Таб, съеденный не
---целиком, остаётся под `col`, столбец уходит внутрь таба (частичный таб).
---@param line string
---@param col integer
---@param column integer
---@param n integer  клеток
---@return integer col2
---@return integer column2
---@hsl pure
function M.shift(line, col, column, n)
  local target = column + n
  while column < target do
    local b = byte(line, col + 1)
    if b == SPACE then
      column = column + 1
    elseif b == TAB then
      local stop = column + 4 - column % 4
      if stop > target then
        return col, target
      end
      column = stop
    else
      break
    end
    col = col + 1
  end
  return col, column
end

return M
