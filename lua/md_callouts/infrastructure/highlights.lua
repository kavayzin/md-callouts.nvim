-- Группы подсветки видов. Каркас #2.

local M = {}
local H = {}

---Группы видов набора: `default = true` и связь с группой темы вида; чужих групп не меняет.
---@param kinds md_callouts.Kinds
---@hsl command
function H.set(kinds)
  for _, symbol in ipairs(kinds:symbols()) do
    local kind = kinds:get(symbol)
    vim.api.nvim_set_hl(0, kind.group, { link = kind.theme, default = true })
  end
end

---Группы `MdCallout<имя>` для каждого вида набора: `default = true` и связь с группой темы `kind.theme` (поле вида; умолчания
---лежат в `Kinds`, здесь таблицы «вид → группа» нет — П-4; не равной Normal (тема пользователя сильнее; `:colorscheme` и `highlight clear` их не теряют — повтор по `ColorScheme`).
---Чужих групп не меняет.
---@param kinds md_callouts.Kinds
---@hsl command
function M.define(kinds)
  H.set(kinds)
  vim.api.nvim_create_autocmd("ColorScheme", {
    group = vim.api.nvim_create_augroup("md_callouts_highlights", { clear = true }),
    callback = function()
      H.set(kinds)
    end,
  })
end

return M
