-- Настройка пользователя как значение домена. Каркас #2.
local Kinds = require("md_callouts.domain.kinds")
local Reveal = require("md_callouts.domain.reveal")
local Refusal = require("md_callouts.domain.refusal")

---Настройка плагина (#2: «setup задаёт набор видов; неверное — отказ при setup»). Единственное место, где
---сырая таблица `opts` превращается в значения домена: дальше по коду ходят только они.
---@class md_callouts.Options
---@field kinds md_callouts.Kinds
---@field reveal md_callouts.Reveal
---@field icon_space boolean  лишняя клетка после иконки (#5); по умолчанию false
---@field filetypes string[]  типы файлов, буферы которых раскрашиваются; по умолчанию { "markdown" }
---@hsl value
local Options = {}
Options.__index = Options

---@param raw table|nil  `opts` из `setup`
---@return md_callouts.Options|nil
---@return md_callouts.Refusal|nil err  путь поля (`{ "kinds", … }`, `{ "filetypes" }`); текст отказа собирает interface
function Options.new(raw)
  if raw ~= nil and type(raw) ~= "table" then
    return nil, Refusal.new({}, raw, "настройка — таблица")
  end
  raw = raw or {}
  local kinds, err = Kinds.build(raw.kinds)
  if not kinds then
    return nil, err
  end
  local filetypes = { "markdown" }
  if raw.filetypes ~= nil then
    if type(raw.filetypes) ~= "table" then
      return nil,
        Refusal.new(
          { "filetypes" },
          raw.filetypes,
          "типы файлов — список непустых строк"
        )
    end
    filetypes = {}
    for _, filetype in ipairs(raw.filetypes) do
      if type(filetype) ~= "string" or filetype == "" then
        return nil,
          Refusal.new(
            { "filetypes" },
            raw.filetypes,
            "типы файлов — список непустых строк"
          )
      end
      filetypes[#filetypes + 1] = filetype
    end
  end
  local reveal, refusal = Reveal.new(raw.reveal)
  if not reveal then
    return nil, refusal
  end
  if raw.icon_space ~= nil and type(raw.icon_space) ~= "boolean" then
    return nil,
      Refusal.new(
        { "icon_space" },
        raw.icon_space,
        "пробел после иконки — true или false"
      )
  end
  return setmetatable({
    kinds = kinds,
    filetypes = filetypes,
    reveal = reveal,
    icon_space = raw.icon_space == true,
  }, Options)
end

return Options
