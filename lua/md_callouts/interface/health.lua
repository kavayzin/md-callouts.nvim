-- :checkhealth md_callouts (#7): версия Neovim, принята ли настройка, соседи на строках выносок. Только чтение.
local plugin = require("md_callouts.interface.plugin")

local M = {}

---Соседи, которые рисуют на тех же строках, что плагин, по загруженным буферам: имя или номер namespace.
---@return string[]
---@hsl command
local function others()
  local found = {}
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(buf) then
      for _, other in ipairs(plugin.neighbours(buf)) do
        found[other.name or ("namespace №" .. other.id)] = true
      end
    end
  end
  local out = vim.tbl_keys(found)
  table.sort(out)
  return out
end

---Точка входа `:checkhealth`: Neovim ищет её в `lua/md_callouts/health.lua`.
---@hsl command
function M.check()
  vim.health.start("md_callouts")
  local version = vim.version()
  local label = ("Neovim %d.%d.%d"):format(version.major, version.minor, version.patch)
  if vim.fn.has("nvim-0.12") == 1 then
    vim.health.ok(label)
  else
    vim.health.error(label .. ": нужен Neovim 0.12 или новее")
  end
  local status = plugin.status()
  if status.refusal then
    vim.health.error(status.refusal, "поправьте настройку в setup()")
  elseif not status.configured then
    vim.health.error("setup() не вызван", "добавьте require('md_callouts').setup()")
  else
    vim.health.ok("настройка принята")
    for _, symbol in ipairs(status.kinds:symbols()) do
      local kind = status.kinds:get(symbol)
      if kind.color and not vim.o.termguicolors then
        vim.health.warn(
          ("у вида %s задан color, а 'termguicolors' выключен"):format(kind.name),
          "включите :set termguicolors"
        )
      end
    end
  end
  local list = others()
  if #list > 0 then
    vim.health.ok(
      "на строках выносок рисуют ещё: " .. table.concat(list, ", ")
    )
  else
    vim.health.ok("на строках выносок других меток нет")
  end
end

return M
