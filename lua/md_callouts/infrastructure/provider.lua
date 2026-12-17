-- Decoration provider рисования иконок. Каркас #2.

local M = {}

local namespace = require("md_callouts.infrastructure.namespace")

---Поставить decoration provider в namespace «md_callouts» (`nvim_set_decoration_provider`): в `on_line` окна
---вызывает `draw(win, buf, row)` для строк с якорем. Повторный вызов заменяет провайдера, а не добавляет второго.
---`on_win` перед кадром окна зовёт `frame(win, buf, top, bot)` (строки с 0): постоянные метки меняются здесь, до рисования строк.
---@param draw fun(win:integer, buf:integer, row:integer)
---@param frame fun(win:integer, buf:integer, top:integer, bot:integer)|nil
---@hsl command
function M.start(draw, frame)
  vim.api.nvim_set_decoration_provider(namespace.id(), {
    on_win = frame and function(_, win, buf, top, bot)
      frame(win, buf, top, bot)
    end or nil,
    on_line = function(_, win, buf, row)
      draw(win, buf, row)
    end,
  })
end

---Перерисовать окна: Neovim сам не перерисует прежнюю строку курсора и строки после смены режима, а `on_line`
---решает, снята ли иконка, заново в каждом кадре.
---@param wins integer[]
---@hsl command
function M.redraw(wins)
  for _, win in ipairs(wins) do
    vim.api.nvim__redraw({ win = win, valid = false })
  end
end

---Снять провайдера (disable): иконок на экране больше нет.
---@hsl command
function M.stop()
  vim.api.nvim_set_decoration_provider(namespace.id(), {})
end

return M
