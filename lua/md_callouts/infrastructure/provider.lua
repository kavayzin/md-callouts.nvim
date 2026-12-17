-- Decoration provider рисования иконок. Каркас #2.

local M = {}

local namespace = require("md_callouts.infrastructure.namespace")

---Поставить decoration provider в namespace «md_callouts» (`nvim_set_decoration_provider`): в `on_line` окна
---вызывает `draw(win, buf, row)` для строк с якорем. Повторный вызов заменяет провайдера, а не добавляет второго.
---@param draw fun(win:integer, buf:integer, row:integer)
---@hsl command
function M.start(draw)
  vim.api.nvim_set_decoration_provider(namespace.id(), {
    on_line = function(_, win, buf, row)
      draw(win, buf, row)
    end,
  })
end

---Снять провайдера (disable): иконок на экране больше нет.
---@hsl command
function M.stop()
  vim.api.nvim_set_decoration_provider(namespace.id(), {})
end

return M
