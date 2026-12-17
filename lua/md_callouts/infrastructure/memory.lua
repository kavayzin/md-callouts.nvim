--# selene: allow(unused_variable)
-- Двойники портов в памяти: сценарии application проверяются без Neovim. Каркас #2.

local M = {}

---Двойник порта буфера над списком строк; правка строк — `set` на двойнике; `lines` — как порт.
---@param lines string[]
---@return md_callouts.BufferPort twin
---@hsl command
function M.buffer(lines)
  error("не сделано: шаг 7", 0)
end

---Двойник порта меток: метки в таблице; `dump()` отдаёт их для сверки.
---@return md_callouts.MarkPort twin
---@hsl command
function M.marks()
  error("не сделано: шаг 7", 0)
end

---Двойник порта окна: ширины из таблицы теста.
---@param widths table<string, integer>  ключ «строка:байт» → ширина; нет ключа — 1
---@param icon_cells integer
---@return md_callouts.ViewPort twin
---@hsl command
function M.view(widths, icon_cells)
  error("не сделано: шаг 7", 0)
end

---Двойник порта холста: запоминает покрытия в порядке рисования.
---@return md_callouts.CanvasPort twin
---@hsl command
function M.canvas()
  error("не сделано: шаг 7", 0)
end

return M
