--# selene: allow(unused_variable)
-- Вид выноски: символ → группа подсветки и иконка. Каркас #2: тела — отказ «не сделано».
local Refusal = require("md_callouts.domain.refusal")
local Symbol = require("md_callouts.domain.symbol")

---Вид выноски (словарь #1). Правило «каким бывает символ вида» живёт здесь и только здесь: символ — непустое
---слово без пробела, таба, CR и LF (знаки разметки, составные символы, буквы и `\` законны; в документе их
---пишут с косой там, где без неё markdown читает иначе); имя — буквы и цифры без пробелов (из него группа
---`MdCallout<имя>`); иконка — один знак (ширину в ячейках считает окно, а не вид); тема — имя группы темы, с которой связана
---группа вида (П-4: связь — поле вида, умолчания лежат в `Kinds`; цвет hex в #6 — соседнее поле `color`, проверка
---там же, в `Kind.new`). Построить неверный вид нельзя: конструктор отказывает значением `Refusal`.
---@class md_callouts.Kind
---@field symbol string
---@field name string
---@field group string   `MdCallout<имя>`
---@field icon string
---@field theme string   имя группы темы: не пусто, без пробелов; группа вида `default`-связана с ней
---@hsl value
local Kind = {}
Kind.__index = Kind

---@param symbol string
---@param name string
---@param icon string
---@param theme string
---@return md_callouts.Kind|nil
---@return md_callouts.Refusal|nil err  путь из одного имени поля — `{ "symbol" }`, `{ "name" }`, `{ "icon" }` или `{ "theme" }`; `value` — полученное значение; `Kinds.build` дописывает спереди `"kinds"` и ключ; текст собирает interface
function Kind.new(symbol, name, icon, theme)
  error("не сделано: шаг 1", 0)
end

return Kind
