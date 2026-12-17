--# selene: allow(unused_variable)
-- Пользовательские вызовы и точка сборки адаптеров. Каркас #2.
local Options = require("md_callouts.domain.options")
local paint_buffer = require("md_callouts.application.paint_buffer")
local draw_line = require("md_callouts.application.draw_line")
local buffer = require("md_callouts.infrastructure.buffer")
local marks = require("md_callouts.infrastructure.marks")
local store = require("md_callouts.infrastructure.store")
local view = require("md_callouts.infrastructure.view")
local canvas = require("md_callouts.infrastructure.canvas")
local highlights = require("md_callouts.infrastructure.highlights")
local watch = require("md_callouts.infrastructure.watch")
local provider = require("md_callouts.infrastructure.provider")

local M = {}

---`setup(opts)`: проверить настройку в `Options.new` (отказ — `error` с понятным текстом при `setup`, без следа
---в буфере), собрать адаптеры (единственное место сборки), поставить группы, автокоманды FileType, слежение и
---провайдера, раскрасить открытые буферы нужных типов к возврату. Текст отказа собирает здесь, и только здесь:
---`Refusal` (путь, значение, правило) → «md_callouts: kinds[<vim.inspect ключа>].icon: <vim.inspect значения> — правило»
---(П-3: запись значения — `vim.inspect`, второй записи в домене нет). Повторный `setup`, повторный FileType и
---`:Lazy reload` идемпотентны: автокоманд, подписок и меток не прибавляется. Без `setup` ничего не рисуется.
---Выгрузка буфера: автокоманда `BufUnload` в той же группе снимает метки и снимок (`paint_buffer.clear`) — снимок
---мёртвого буфера в памяти не остаётся ни до `disable`, ни после.
---@param opts table|nil
---@hsl command
function M.setup(opts)
  error("не сделано: шаг 12", 0)
end

---Раскрасить открытые буферы и следить снова (К6).
---@hsl command
function M.enable()
  error("не сделано: шаг 12", 0)
end

---Снять свои метки, подписки, провайдера и отложенные проходы; правки и новые буферы не раскрашиваются (К6).
---@hsl command
function M.disable()
  error("не сделано: шаг 12", 0)
end

return M
