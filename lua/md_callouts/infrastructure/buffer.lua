--# selene: allow(unused_variable)
-- Адаптер порта буфера над Neovim. Каркас #2.

local M = {}

---Адаптер: `nvim_buf_line_count`, `nvim_buf_get_lines`. Решений домена не принимает.
---@return md_callouts.BufferPort
---@hsl command
function M.new()
  error("не сделано: шаг 10", 0)
end

return M
