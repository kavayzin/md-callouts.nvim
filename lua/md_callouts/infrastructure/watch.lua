--# selene: allow(unused_variable)
-- Слежение за правками буфера. Каркас #2.
local Edit = require("md_callouts.domain.edit")

local M = {}

---Подписка на правки буфера (`nvim_buf_attach`, `on_lines`, `on_reload`). Правило подписки (П-7): каждый `attach`
---заводит новую подписку со свежим номером в таблице «буфер → номер»; `on_lines` прежней видит чужой номер,
---возвращает `true` и отцепляется на ближайшей правке (`:e!` отцепляет подписку молча, `FileType` и
---`on_detach` не приходят, поэтому «одна подписка» держится номером, а не подсчётом). `on_reload` — правка
---«весь буфер»: считать строки не нужно, потому что `on_reload` зовёт сценарий `paint_buffer.full` (он читает
---буфер сам и чистит метки), после чего подписка заводится заново. Правки за такт сливаются `Edit:merge` и обрабатываются одним `vim.schedule` в буфере, который правили (не в текущем); таймеров
---после сходимости нет (К5). Поколение (`vim.g.md_callouts_generation`) отцепляет подписки прежнего модуля
---(`:Lazy reload`); повторный FileType и `:e!` не заводят вторую подписку.
---@param buf integer
---@param on_edit fun(buf:integer, edit:md_callouts.Edit)
---@param on_reload fun(buf:integer)  буфер перечитан (`:e!`): раскрасить с нуля
---@param generation integer
---@hsl command
function M.attach(buf, on_edit, on_reload, generation)
  error("не сделано: шаг 11", 0)
end

---Отцепить всех: следующий вызов `on_lines` вернёт `true`, отложенный проход не дойдёт (К6).
---@hsl command
function M.detach_all()
  error("не сделано: шаг 11", 0)
end

return M
