-- Адаптер порта буфера над Neovim. Каркас #2.

local M = {}

---Адаптер: `nvim_buf_line_count`, `nvim_buf_get_lines`. Решений домена не принимает.
---@return md_callouts.BufferPort
---@hsl command
function M.new()
  return {
    line_count = vim.api.nvim_buf_line_count,
    lines = function(buf, first, last)
      return vim.api.nvim_buf_get_lines(buf, first, last, false)
    end,
    line_at = function(buf, row)
      return vim.api.nvim_buf_get_lines(buf, row, row + 1, false)[1]
    end,
  }
end

return M
