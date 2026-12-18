-- Адаптер порта холста над Neovim. Каркас #2.

local namespace = require("md_callouts.infrastructure.namespace")

-- Приоритет цвета маркера и символа: выше tree-sitter (100), ниже подсветки LSP (125).
local COLOR_PRIORITY = 110

local M = {}
local H = {}

---Столбец окна начала символа (с 0) для покрытия с таба: `virt_text_win_col` считается от первой клетки текста.
---@param win integer
---@param row integer
---@param col integer
---@return integer
---@hsl command
function H.win_col(win, row, col)
  local start = (
    vim.api.nvim_win_call(win, function()
      return vim.fn.virtcol({ row + 1, col + 1 }, true)[1]
    end)
  )
  return start
    - 1
    - vim.api.nvim_win_call(win, function()
      return vim.fn.winsaveview().leftcol
    end)
end

---Адаптер: цвет — ephemeral `nvim_buf_set_extmark` с `hl_group`; покрытие — ephemeral с `virt_text_pos = "overlay"`, `hl_mode = "replace"`,
---в кадре decoration provider; у покрытия без текста — с `conceal = ""` на его байтах (`conceallevel` окна не
---трогает). Договор холста (П-8): метка ставится по байту покрытия
---(`col`); `virt_text_win_col` (столбец окна) — только когда покрытие начинается с таба, для скрытых знаков он
---уводит иконку на клетку (0.13.0); результат `nvim_win_call` берётся первым значением в скобках (0.12.7 —
---одно значение, 0.13.0 — несколько).
---@return md_callouts.CanvasPort
---@hsl command
function M.new()
  return {
    color = function(buf, row, col, end_col, group)
      vim.api.nvim_buf_set_extmark(
        buf,
        namespace.id(),
        row,
        col,
        { end_col = end_col, hl_group = group, priority = COLOR_PRIORITY, ephemeral = true }
      )
    end,
    cover = function(win, buf, row, cover, group)
      if cover.text == nil then
        local hidden = { end_col = cover.end_col, conceal = "", ephemeral = true }
        vim.api.nvim_buf_set_extmark(buf, namespace.id(), row, cover.col, hidden)
        return
      end
      local opts = {
        virt_text = { { cover.text, group } },
        virt_text_pos = "overlay",
        hl_mode = "replace",
        ephemeral = true,
      }
      local first = vim.api.nvim_buf_get_text(buf, row, cover.col, row, cover.col + 1, {})[1]
      if first == "\t" then
        opts.virt_text_win_col = H.win_col(win, row, cover.col)
      end
      vim.api.nvim_buf_set_extmark(buf, namespace.id(), row, cover.col, opts)
    end,
  }
end

return M
