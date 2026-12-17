-- Пользовательские вызовы и точка сборки адаптеров. Каркас #2.
local Options = require("md_callouts.domain.options")
local paint_buffer = require("md_callouts.application.paint_buffer")
local inspect_line = require("md_callouts.application.inspect_line")
local show_line = require("md_callouts.application.show_line")
local show_space = require("md_callouts.application.show_space")
local command = require("md_callouts.interface.command")
local buffer = require("md_callouts.infrastructure.buffer")
local marks = require("md_callouts.infrastructure.marks")
local store = require("md_callouts.infrastructure.store")
local view = require("md_callouts.infrastructure.view")
local canvas = require("md_callouts.infrastructure.canvas")
local highlights = require("md_callouts.infrastructure.highlights")
local watch = require("md_callouts.infrastructure.watch")
local provider = require("md_callouts.infrastructure.provider")
local neighbours = require("md_callouts.infrastructure.neighbours")

local M = {}
local H = {}

-- Поколение модуля: номер этой установки; подписки прежнего модуля (`:Lazy reload`) видят чужое и отцепляются.
vim.g.md_callouts_generation = (vim.g.md_callouts_generation or 0) + 1
local GENERATION = vim.g.md_callouts_generation

-- Рабочее состояние после `setup`: значения домена и собранные адаптеры; `nil` — `setup` не звали.
local current

-- Текст отказа последнего `setup`; `nil` после верного (его читает `:checkhealth`).
local refused

---Текст отказа: «md_callouts: kinds[<ключ>].icon: <значение> — правило». Запись значения — только здесь (П-3).
---@param refusal md_callouts.Refusal
---@return string
---@hsl pure
function H.text(refusal)
  local path = {}
  for i, step in ipairs(refusal.path) do
    if i == 2 and refusal.path[1] == "kinds" then
      path[#path + 1] = "[" .. vim.inspect(step) .. "]"
    else
      path[#path + 1] = (i > 1 and "." or "") .. tostring(step)
    end
  end
  return ("md_callouts: %s: %s — %s"):format(
    table.concat(path),
    vim.inspect(refusal.value),
    refusal.reason
  )
end

---Раскрасить буфер с нуля и следить за его правками.
---@param buf integer
---@hsl command
function H.track(buf)
  local ports, kinds = current.ports, current.options.kinds
  paint_buffer.full(ports, kinds, buf)
  watch.attach(buf, function(changed, edit)
    paint_buffer.edited(ports, kinds, changed, edit)
  end, function(reloaded)
    paint_buffer.full(ports, kinds, reloaded)
  end, GENERATION)
end

---Включить: группы, автокоманды FileType, провайдер; открытые буферы нужных типов — раскрасить к возврату.
---@hsl command
function H.arm()
  local options, ports = current.options, current.ports
  highlights.define(options.kinds)
  local group = vim.api.nvim_create_augroup("md_callouts", { clear = true })
  vim.api.nvim_create_autocmd("FileType", {
    group = group,
    pattern = options.filetypes,
    callback = function(args)
      H.track(args.buf)
    end,
  })
  vim.api.nvim_create_autocmd("BufUnload", {
    group = group,
    callback = function(args)
      paint_buffer.clear(ports, args.buf)
    end,
  })
  provider.start(function(win, buf, row)
    show_line.run(ports, options, win, buf, row)
  end, function(win, buf, top, bot)
    show_space.run(ports, options, win, buf, top, bot)
  end)
  vim.api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI" }, {
    group = "md_callouts",
    callback = function()
      provider.redraw({ vim.api.nvim_get_current_win() })
    end,
  })
  vim.api.nvim_create_autocmd({ "ModeChanged", "WinEnter" }, {
    group = "md_callouts",
    callback = function()
      provider.redraw(vim.api.nvim_list_wins())
    end,
  })
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if
      vim.api.nvim_buf_is_loaded(buf) and vim.tbl_contains(options.filetypes, vim.bo[buf].filetype)
    then
      H.track(buf)
    end
  end
end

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
  local options, refusal = Options.new(opts)
  if not options then
    refused = H.text(refusal)
    error(refused, 0)
  end
  refused = nil
  current = {
    options = options,
    ports = {
      buffer = buffer.new(),
      marks = marks.new(options.icon_space),
      store = store.new(),
      view = view.new(),
      canvas = canvas.new(),
    },
  }
  command.register(M)
  H.arm()
end

---Раскрасить открытые буферы и следить снова (К6).
---@hsl command
function M.enable()
  H.arm()
end

---Снять свои метки, подписки, провайдера и отложенные проходы; правки и новые буферы не раскрашиваются (К6).
---@hsl command
function M.disable()
  vim.api.nvim_clear_autocmds({ group = "md_callouts" })
  watch.detach_all()
  provider.stop()
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    paint_buffer.clear(current.ports, buf)
  end
end

---Состояние для команды и `:checkhealth`: настроен ли плагин, включён ли (есть ли подписки), набор видов,
---текст отказа последнего `setup`. Флага «включён» нет: ответ — по подпискам К6.
---@return {configured:boolean, enabled:boolean, kinds:md_callouts.Kinds|nil, refusal:string|nil}
---@hsl command
function M.status()
  local ok, found = pcall(vim.api.nvim_get_autocmds, { group = "md_callouts" })
  return {
    configured = current ~= nil,
    enabled = ok and #found > 0,
    kinds = current and current.options.kinds,
    refusal = refused,
  }
end

---Разбор строки `row` (с 0) буфера: то же значение, по которому идёт раскраска.
---@param buf integer
---@param row integer
---@return md_callouts.Diagnosis
---@hsl command
function M.inspect(buf, row)
  return inspect_line.run(current.ports, current.options.kinds, buf, row)
end

---Чужие метки (не наши) по namespace: на строке `row` (с 0) или, без `row`, на всех строках с выносками буфера.
---@param buf integer
---@param row integer|nil
---@return {id:integer, name:string|nil, count:integer}[]
---@hsl command
function M.neighbours(buf, row)
  if row == nil then
    return neighbours.on_callouts(buf)
  end
  return neighbours.on_row(buf, row)
end

return M
