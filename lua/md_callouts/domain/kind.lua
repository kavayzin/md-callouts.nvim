--# selene: allow(unused_variable)
-- Вид выноски: символ → группа подсветки и иконка. Каркас #2: тела — отказ «не сделано».
local Symbol = require("md_callouts.domain.symbol")

---Вид выноски (словарь #1). Правило «каким бывает символ вида» живёт здесь и только здесь: символ — непустое
---слово без пробела, таба, CR и LF (знаки разметки, составные символы, буквы и `\` законны; в документе их
---пишут с косой там, где без неё markdown читает иначе); имя — буквы и цифры без пробелов (из него группа
---`MdCallout<имя>`); иконка — один знак (ширину в ячейках считает окно, а не вид). Построить неверный вид
---нельзя: конструктор отказывает значением.
---@class md_callouts.Kind
---@field symbol string
---@field name string
---@field group string   `MdCallout<имя>`
---@field icon string
---@hsl value
local Kind = {}
Kind.__index = Kind

---@param symbol string
---@param name string
---@param icon string
---@return md_callouts.Kind|nil
---@return string|nil err  понятный текст с «md_callouts», полем (`symbol`, `name`, `icon`) и значением
function Kind.new(symbol, name, icon)
  error("не сделано: шаг 1", 0)
end

return Kind
