-- Клетки строки: столбец с табами, первый непробельный знак, сдвиг на N клеток. Каркас #2.

local M = {}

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
  for i = 1, col do
    if line:byte(i) == 9 then
      column = column + 4 - column % 4
    else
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
  local col2, column2 = col, column
  local b = line:byte(col2 + 1)
  while b == 32 or b == 9 do
    if b == 9 then
      column2 = column2 + 4 - column2 % 4
    else
      column2 = column2 + 1
    end
    col2 = col2 + 1
    b = line:byte(col2 + 1)
  end
  return col2, column2, column2 - column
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
  while n > 0 do
    local b = line:byte(col + 1)
    if b == 32 then
      col, column, n = col + 1, column + 1, n - 1
    elseif b == 9 then
      local to_stop = 4 - column % 4
      if to_stop > n then
        return col, column + n
      end
      col, column, n = col + 1, column + to_stop, n - to_stop
    else
      break
    end
  end
  return col, column
end

return M
