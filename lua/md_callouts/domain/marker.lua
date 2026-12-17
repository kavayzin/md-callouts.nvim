-- Маркер пункта списка. Каркас #2.
local cells = require("md_callouts.domain.cells")

---Маркер пункта (шаг «пункт списка» автомата): `-` `*` `+`, номер до девяти цифр с `.` или `)`. Единственное
---место, где строка читается как маркер; пункт без пробела (или таба) после маркера — не маркер, пустой пункт
---(маркер в конце строки) — маркер без текста. Значение.
---Зазор после маркера: 1–4 клетки (клетки считает `cells`); пять и больше — содержимое начинается через одну клетку,
---остальное — отступ кода. Начало содержимого — позиция (`text_col`, столбец маркера + `width`); при частично
---съеденном табе `text_col` указывает на таб.
---Правило «может ли пункт перебить абзац» — здесь, а не в `opener`: пустой пункт не перебивает, упорядоченный
---с номером не 1 не перебивает (CommonMark 0.31.2, «List items»); поле `interrupts` — ответ.
---@class md_callouts.Marker
---@field col integer          первый байт маркера
---@field end_col integer      байт после маркера
---@field text_col integer     первый байт текста (после зазора); равен длине строки у пустого пункта
---@field width integer        клеток от маркера до содержимого: длина маркера + зазор (для `Container.item` — плюс отступ маркера, его прибавляет `opener.open`)
---@field empty boolean        после маркера только пробелы
---@field interrupts boolean   может перебить открытый абзац: пункт не пуст и номер упорядоченного — 1
---@hsl value
local Marker = {}
Marker.__index = Marker

local byte, find = string.byte, string.find
local SPACE, TAB = 32, 9

---@param line string
---@param col integer     байт, с которого ищем маркер (с 0), после отступа и префиксов контейнеров
---@param column integer  столбец этого байта (клетки): зазор с табом считается от него
---@return md_callouts.Marker|nil  nil — в `col` маркера пункта нет
function Marker.read(line, col, column)
  local b = byte(line, col + 1)
  local size, interrupts = 1, true
  if b ~= 45 and b ~= 43 and b ~= 42 then
    local digits = string.match(line, "^%d+", col + 1)
    if digits == nil or #digits > 9 then
      return nil
    end
    local delimiter = byte(line, col + #digits + 1)
    if delimiter ~= 46 and delimiter ~= 41 then
      return nil
    end
    size = #digits + 1
    interrupts = tonumber(digits) == 1
  end
  local after = byte(line, col + size + 1)
  if after ~= nil and after ~= SPACE and after ~= TAB then
    return nil
  end
  local end_col = col + size
  local at, now = end_col, column + size
  local gap_from = now
  local next_byte = byte(line, at + 1)
  if next_byte == SPACE or next_byte == TAB then
    repeat
      at, now = cells.shift(line, at, now, 1)
      next_byte = byte(line, at + 1)
    until now - gap_from >= 5 or not (next_byte == SPACE or next_byte == TAB)
  end
  local gap = now - gap_from
  local empty = next_byte == nil or (gap >= 5 and find(line, "^[ \t]*$", at + 1) ~= nil)
  if gap >= 5 or gap < 1 or next_byte == nil then
    gap = 1
    at, now = cells.shift(line, end_col, gap_from, 1)
  end
  return setmetatable({
    col = col,
    end_col = end_col,
    text_col = empty and #line or at,
    width = size + gap,
    empty = empty,
    interrupts = interrupts and not empty,
  }, Marker)
end

return Marker
