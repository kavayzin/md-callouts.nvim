-- Показ исходного символа: когда иконка снята. Решение #4.
local Refusal = require("md_callouts.domain.refusal")

---Настройка показа исходного символа (словарь #1). Правило «строка снята?» живёт здесь и только здесь: иконка снята
---на строке курсора окна (если `cursor_line`) и во всех строках окна, пока режим окна из списка `modes`.
---Режим известен только у текущего окна: у остальных окон он `nil`, снимается лишь их строка курсора.
---@class md_callouts.Reveal
---@field cursor_line boolean  снимать иконку на строке курсора; по умолчанию true
---@field modes string[]       режимы (первая буква `mode()`), в которых снимаются все строки окна; по умолчанию { "i" }
---@hsl value
local Reveal = {}
Reveal.__index = Reveal

---@param raw table|nil  `opts.reveal`
---@return md_callouts.Reveal|nil
---@return md_callouts.Refusal|nil err  путь `{ "reveal" }`, `{ "reveal", "cursor_line" }` или `{ "reveal", "modes" }`
function Reveal.new(raw)
  if raw ~= nil and type(raw) ~= "table" then
    return nil, Refusal.new({ "reveal" }, raw, "показ — таблица")
  end
  raw = raw or {}
  local cursor_line = raw.cursor_line
  if cursor_line == nil then
    cursor_line = true
  elseif type(cursor_line) ~= "boolean" then
    return nil,
      Refusal.new(
        { "reveal", "cursor_line" },
        cursor_line,
        "показ на строке курсора — true или false"
      )
  end
  local modes = { "i" }
  if raw.modes ~= nil then
    if type(raw.modes) ~= "table" then
      return nil,
        Refusal.new(
          { "reveal", "modes" },
          raw.modes,
          "режимы — список непустых строк"
        )
    end
    modes = {}
    for _, mode in ipairs(raw.modes) do
      if type(mode) ~= "string" or mode == "" then
        return nil,
          Refusal.new(
            { "reveal", "modes" },
            raw.modes,
            "режимы — список непустых строк"
          )
      end
      modes[#modes + 1] = mode
    end
  end
  return setmetatable({ cursor_line = cursor_line, modes = modes }, Reveal)
end

---Снята ли иконка в строке окна.
---@param row integer          строка с 0
---@param cursor_row integer   строка курсора окна, с 0
---@param mode string|nil      `mode()` текущего окна; `nil` — окно не текущее
---@return boolean
---@hsl pure
function Reveal:shown(row, cursor_row, mode)
  if self.cursor_line and row == cursor_row then
    return true
  end
  if mode == nil then
    return false
  end
  for _, listed in ipairs(self.modes) do
    if listed == mode:sub(1, 1) then
      return true
    end
  end
  return false
end

return Reveal
