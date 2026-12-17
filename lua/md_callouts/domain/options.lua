-- Настройка пользователя как значение домена. Каркас #2.
local Kinds = require("md_callouts.domain.kinds")
local Refusal = require("md_callouts.domain.refusal")

---Настройка плагина (#2: «setup задаёт набор видов; неверное — отказ при setup»). Единственное место, где
---сырая таблица `opts` превращается в значения домена: дальше по коду ходят только они.
---@class md_callouts.Options
---@field kinds md_callouts.Kinds
---@field filetypes string[]  типы файлов, буферы которых раскрашиваются; по умолчанию { "markdown" }
---@hsl value
local Options = {}
Options.__index = Options

local H = {}

---Копия списка непустых строк или nil, если это не он.
---@hsl pure
function H.copy_names(list)
  if type(list) ~= "table" then
    return nil
  end
  local total = 0
  for _ in pairs(list) do
    total = total + 1
  end
  local out = {}
  for i = 1, total do
    if type(list[i]) ~= "string" or list[i] == "" then
      return nil
    end
    out[i] = list[i]
  end
  return out
end

---@param raw table|nil  `opts` из `setup`
---@return md_callouts.Options|nil
---@return md_callouts.Refusal|nil err  путь поля (`{ "kinds", … }`, `{ "filetypes" }`); настройка не таблица — `{}`; текст отказа собирает interface
function Options.new(raw)
  if raw == nil then
    raw = {}
  elseif type(raw) ~= "table" then
    return nil, Refusal.new({}, raw, "настройка — таблица")
  end
  local kinds, refusal = Kinds.build(raw.kinds)
  if not kinds then
    return nil, refusal
  end
  local filetypes = { "markdown" }
  if raw.filetypes ~= nil then
    filetypes = H.copy_names(raw.filetypes)
    if not filetypes then
      return nil,
        Refusal.new(
          { "filetypes" },
          raw.filetypes,
          "filetypes — список непустых строк"
        )
    end
  end
  return setmetatable({ kinds = kinds, filetypes = filetypes }, Options)
end

return Options
