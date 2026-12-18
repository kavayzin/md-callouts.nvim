-- Слежение за правками буфера. Каркас #2.
local Edit = require("md_callouts.domain.edit")

local M = {}

-- Живые подписки: буфер → номер. Номер прежней подписки на ближайшей правке не совпадает — она отцепляется.
local subscriptions = {}
local counter = 0

local H = {}

---Подписка жива: её номер — последний для буфера и поколение модуля — текущее.
---@param buf integer
---@param id integer
---@param generation integer
---@return boolean
---@hsl command
function H.live(buf, id, generation)
  return subscriptions[buf] == id and generation == vim.g.md_callouts_generation
end

---Подписка на правки буфера (`nvim_buf_attach`, `on_lines`, `on_reload`). Правило подписки (П-7): каждый `attach`
---заводит новую подписку со свежим номером в таблице «буфер → номер»; `on_lines` прежней видит чужой номер,
---возвращает `true` и отцепляется на ближайшей правке (повторный `FileType` подписки не приносит, поэтому «одна
---подписка» держится номером, а не подсчётом). Перечитывание буфера (измерено на 0.12.7 и 0.13.0): `:e!` и `:e`
---отцепляют подписку событием `on_detach`; событие `on_reload` приходит только при перечитывании по `checktime`.
---Оба события — одно действие: считать строки не нужно, потому что `on_reload` (параметр) зовёт сценарий
---`paint_buffer.full` (он читает буфер сам и чистит метки), после чего подписка заводится заново — одним обработчиком
---на оба события; для выгруженного буфера подписка заново не заводится. Правки за такт сливаются `Edit:merge` и обрабатываются одним `vim.schedule` в буфере, который правили (не в текущем); таймеров
---после сходимости нет (К5). Поколение (`vim.g.md_callouts_generation`) отцепляет подписки прежнего модуля
---(`:Lazy reload`); повторный FileType и `:e!` не заводят вторую подписку.
---@param buf integer
---@param on_edit fun(buf:integer, edit:md_callouts.Edit)
---@param on_reload fun(buf:integer)  буфер перечитан (`:e!`): раскрасить с нуля
---@param generation integer
---@hsl command
function M.attach(buf, on_edit, on_reload, generation)
  counter = counter + 1
  local id = counter
  subscriptions[buf] = id
  local pending, scheduled
  local reload = function()
    vim.schedule(function()
      if H.live(buf, id, generation) and vim.api.nvim_buf_is_loaded(buf) then
        on_reload(buf)
        M.attach(buf, on_edit, on_reload, generation)
      end
    end)
  end
  vim.api.nvim_buf_attach(buf, false, {
    on_lines = function(_, _, _, first, last_old, last_new)
      if not H.live(buf, id, generation) then
        return true
      end
      local edit = Edit.new(first, last_old, last_new)
      pending = pending and pending:merge(edit) or edit
      if not scheduled then
        scheduled = true
        vim.schedule(function()
          local merged = pending
          pending, scheduled = nil, false
          if H.live(buf, id, generation) and vim.api.nvim_buf_is_valid(buf) then
            on_edit(buf, merged)
          end
        end)
      end
    end,
    on_reload = reload,
    on_detach = reload,
  })
end

---Отцепить всех: следующий вызов `on_lines` вернёт `true`, отложенный проход не дойдёт (К6).
---@hsl command
function M.detach_all()
  subscriptions = {}
end

return M
