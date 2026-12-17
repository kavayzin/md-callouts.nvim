--# selene: allow(unused_variable)
-- Decoration provider рисования иконок. Каркас #2.

local M = {}

---Поставить decoration provider в namespace «md_callouts» (`nvim_set_decoration_provider`): в `on_line` окна
---вызывает `draw(win, buf, row)` для строк с якорем. Повторный вызов заменяет провайдера, а не добавляет второго.
---@param draw fun(win:integer, buf:integer, row:integer)
---@hsl command
function M.start(draw)
  error("не сделано: шаг 11", 0)
end

---Снять провайдера (disable): иконок на экране больше нет.
---@hsl command
function M.stop()
  error("не сделано: шаг 11", 0)
end

return M
