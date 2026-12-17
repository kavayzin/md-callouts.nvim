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
---@field color integer|nil  цвет текста из настройки: запись `#rrggbb` (регистр любой) как число; `nil` — цвета нет, группа связана с темой
---@hsl value
local Kind = {}
Kind.__index = Kind

---@param symbol string
---@param name string
---@param icon string
---@param theme string
---@param color string|nil  запись `#rrggbb`; другое (имя цвета, `#rgb`, пустая строка, не строка) — отказ
---@return md_callouts.Kind|nil
---@return md_callouts.Refusal|nil err  путь из одного имени поля — `{ "symbol" }`, `{ "name" }`, `{ "icon" }`, `{ "theme" }` или `{ "color" }`; `value` — полученное значение; `Kinds.build` дописывает спереди `"kinds"` и ключ; текст собирает interface
function Kind.new(symbol, name, icon, theme, color)
  local ok, reason = Symbol.check(symbol)
  if not ok then
    return nil, Refusal.new({ "symbol" }, symbol, reason)
  end
  if type(name) ~= "string" or not name:match("^%w+$") then
    return nil,
      Refusal.new({ "name" }, name, "имя — буквы и цифры без пробелов")
  end
  if type(icon) ~= "string" or not icon:match("^[\1-\127\194-\244][\128-\191]*$") then
    return nil, Refusal.new({ "icon" }, icon, "иконка — один знак")
  end
  if type(theme) ~= "string" or theme == "" or theme:find("%s") then
    return nil,
      Refusal.new({ "theme" }, theme, "тема — имя группы без пробелов")
  end
  if color ~= nil and (type(color) ~= "string" or not color:match("^#%x%x%x%x%x%x$")) then
    return nil, Refusal.new({ "color" }, color, "цвет — запись #rrggbb")
  end
  return setmetatable({
    symbol = symbol,
    name = name,
    group = "MdCallout" .. name,
    icon = icon,
    theme = theme,
    color = color and tonumber(color:sub(2), 16),
  }, Kind)
end

return Kind
