--# selene: allow(unused_variable)
-- Адаптер порта холста над Neovim. Каркас #2.

local M = {}

---Адаптер: ephemeral `nvim_buf_set_extmark` с `virt_text_pos = "overlay"`, `hl_mode = "replace"`,
---`virt_text_win_col` по столбцу окна; в кадре decoration provider.
---@return md_callouts.CanvasPort
---@hsl command
function M.new()
  error("не сделано: шаг 9", 0)
end

return M
