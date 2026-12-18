-- Группы подсветки видов. Каркас #2.

local M = {}
local H = {}

-- Группы с цветом из прошлого `define`: у вида, потерявшего цвет, определение сбрасывается.
local colored = {}

---Группы видов набора. Вид с цветом: `{ fg }` без `default` (настройка главнее темы). Вид без цвета: `default = true`
---и связь с группой темы вида; если группа прежде несла цвет — сначала `:highlight clear` (`nvim_set_hl(g, {})` гасит
---последующий `default`). Чужих групп не меняет.
---@param kinds md_callouts.Kinds
---@param reset boolean  сбросить группы, что несли цвет прежней настройки (`setup`); на `ColorScheme` тема уже сбросила всё
---@hsl command
function H.set(kinds, reset)
  local now = {}
  for _, symbol in ipairs(kinds:symbols()) do
    local kind = kinds:get(symbol)
    if kind.color then
      now[kind.group] = true
      vim.api.nvim_set_hl(0, kind.group, { fg = kind.color })
    else
      if reset and colored[kind.group] then
        vim.cmd.highlight({ args = { "clear", kind.group } })
      end
      vim.api.nvim_set_hl(0, kind.group, { link = kind.theme, default = true })
    end
  end
  colored = now
end

---Группы `MdCallout<имя>` для каждого вида набора: `default = true` и связь с группой темы `kind.theme` (поле вида; умолчания
---лежат в `Kinds`, здесь таблицы «вид → группа» нет — П-4; не равной Normal (тема пользователя сильнее; `:colorscheme` и `highlight clear` их не теряют — повтор по `ColorScheme`).
---Чужих групп не меняет.
---@param kinds md_callouts.Kinds
---@hsl command
function M.define(kinds)
  H.set(kinds, true)
  vim.api.nvim_create_autocmd("ColorScheme", {
    group = vim.api.nvim_create_augroup("md_callouts_highlights", { clear = true }),
    callback = function()
      H.set(kinds, false)
    end,
  })
end

return M
