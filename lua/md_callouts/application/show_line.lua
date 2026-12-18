-- Сценарий «показать строку окна»: иконка либо исходный символ. Решение #4.
local draw_line = require("md_callouts.application.draw_line")

local M = {}

---Строка окна: правило `Reveal:shown` решает по курсору и режиму окна (порт окна) — снята иконка (цвет остаётся)
---или рисуется; рисует `draw_line`.
---@param ports {buffer:md_callouts.BufferPort, marks:md_callouts.MarkPort, view:md_callouts.ViewPort, canvas:md_callouts.CanvasPort}
---@param options md_callouts.Options
---@param win integer
---@param buf integer
---@param row integer
---@hsl command
function M.run(ports, options, win, buf, row)
  local cursor_row, mode = ports.view.focus(win)
  local icon = not options.reveal:shown(row, cursor_row, mode)
  draw_line.run(ports, options.kinds, win, buf, row, icon)
end

return M
