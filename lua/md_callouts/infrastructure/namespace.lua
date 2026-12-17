-- Своё пространство меток плагина: единственное место его имени.
local M = {}

---Пространство меток `md_callouts`: в нём и постоянные метки, и ephemeral-покрытия кадра (одно на плагин, К2).
---@return integer
---@hsl command
function M.id()
  return vim.api.nvim_create_namespace("md_callouts")
end

return M
