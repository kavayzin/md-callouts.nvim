-- Маркер пункта списка. Каркас #2.
local cells = require("md_callouts.domain.cells")

---Маркер пункта (шаг «пункт списка» автомата): `-` `*` `+`, номер до девяти цифр с `.` или `)`. Единственное
---место, где строка читается как маркер; пункт без пробела (или таба) после маркера — не маркер, пустой пункт
---(маркер в конце строки) — маркер без текста. Значение.
---Зазор после маркера: 1–4 клетки (клетки считает `cells`); пять и больше — содержимое начинается через одну клетку,
---остальное — отступ кода. Начало содержимого — позиция (`text_col`, столбец маркера + `width`); при частично
---съеденном табе `text_col` указывает на таб.
---Правило «может ли пункт перебить абзац» — здесь, а не в `opener`: пункт, у которого после маркера только пробелы,
---табы, `\f` и `\v`, не перебивает, упорядоченный с номером не 1 не перебивает (CommonMark 0.31.2, «List items»);
---поле `interrupts` — ответ. `\f` и `\v` здесь пустые, как у эталона (commonmark.js, `reNonSpace`), хотя такой пункт
---не пуст (`empty` ложно: строка начинает в нём абзац).
---@class md_callouts.Marker
---@field col integer          первый байт маркера
---@field end_col integer      байт после маркера
---@field text_col integer     первый байт текста (после зазора); равен длине строки у пустого пункта
---@field width integer        клеток от маркера до содержимого: длина маркера + зазор (для `Container.item` — плюс отступ маркера, его прибавляет `opener.open`)
---@field empty boolean        после маркера только пробелы
---@field interrupts boolean   может перебить открытый абзац: после маркера есть знак, кроме пробела, таба, `\f`, `\v`, и номер упорядоченного — 1
---@hsl value
local Marker = {}
Marker.__index = Marker

---@param line string
---@param col integer     байт, с которого ищем маркер (с 0), после отступа и префиксов контейнеров
---@param column integer  столбец этого байта (клетки): зазор с табом считается от него
---@return md_callouts.Marker|nil  nil — в `col` маркера пункта нет
function Marker.read(line, col, column)
  local b = line:byte(col + 1)
  local len, first = 1, true
  if b and b >= 48 and b <= 57 then
    local stop = line:match("^%d%d?%d?%d?%d?%d?%d?%d?%d?()[.)]", col + 1)
    if not stop then
      return nil
    end
    len = stop - col
    first = tonumber(line:sub(col + 1, stop - 1)) == 1
  elseif not (b == 45 or b == 42 or b == 43) then
    return nil
  end
  local end_col = col + len
  local after = line:byte(end_col + 1)
  if not (after == nil or after == 32 or after == 9) then
    return nil
  end
  -- зазор: по клетке, пока он короче пяти клеток и дальше пробел или таб (CommonMark, «List items»)
  local start = column + len
  local text_col, text_column = end_col, start
  repeat
    text_col, text_column = cells.shift(line, text_col, text_column, 1)
    local next_b = line:byte(text_col + 1)
  until not (text_column - start < 5 and (next_b == 32 or next_b == 9))
  local gap = text_column - start
  if gap >= 5 or gap < 1 or line:byte(text_col + 1) == nil then
    gap = 1
    text_col = cells.shift(line, end_col, start, 1)
  end
  local empty = line:find("[^ \t]", end_col + 1) == nil
  return setmetatable({
    col = col,
    end_col = end_col,
    text_col = empty and #line or text_col,
    width = len + gap,
    empty = empty,
    interrupts = first and line:find("[^ \t\f\v]", end_col + 1) ~= nil,
  }, Marker)
end

return Marker
