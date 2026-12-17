--# selene: allow(unused_variable)
-- Настройка пользователя как значение домена. Каркас #2.
local Kinds = require("md_callouts.domain.kinds")

---Настройка плагина (#2: «setup задаёт набор видов; неверное — отказ при setup»). Единственное место, где
---сырая таблица `opts` превращается в значения домена: дальше по коду ходят только они.
---@class md_callouts.Options
---@field kinds md_callouts.Kinds
---@field filetypes string[]  типы файлов, буферы которых раскрашиваются; по умолчанию { "markdown" }
---@hsl value
local Options = {}
Options.__index = Options

---@param raw table|nil  `opts` из `setup`
---@return md_callouts.Options|nil
---@return md_callouts.Refusal|nil err  путь поля (`{ "kinds", … }`, `{ "filetypes" }`); текст отказа собирает interface
function Options.new(raw)
  error("не сделано: шаг 1", 0)
end

return Options
