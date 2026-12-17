--# selene: allow(unused_variable)
-- Слежение за правками буфера. Каркас #2.
local Edit = require("md_callouts.domain.edit")

local M = {}

---Подписка на правки буфера (`nvim_buf_attach`, `on_lines`), по одной на буфер и поколение. Правки за такт
---сливаются `Edit:merge` и обрабатываются одним `vim.schedule` в буфере, который правили (не в текущем); таймеров
---после сходимости нет (К5). Поколение (`vim.g.md_callouts_generation`) отцепляет подписки прежнего модуля
---(`:Lazy reload`); повторный FileType и `:e!` не заводят вторую подписку.
---@param buf integer
---@param on_edit fun(buf:integer, edit:md_callouts.Edit)
---@param generation integer
---@hsl command
function M.attach(buf, on_edit, generation)
  error("не сделано: шаг 10", 0)
end

---Отцепить всех: следующий вызов `on_lines` вернёт `true`, отложенный проход не дойдёт (К6).
---@hsl command
function M.detach_all()
  error("не сделано: шаг 10", 0)
end

return M
