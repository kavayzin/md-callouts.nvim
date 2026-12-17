-- Адаптер порта меток над Neovim. Каркас #2.

local Painting = require("md_callouts.domain.painting")
local namespace = require("md_callouts.infrastructure.namespace")

-- Приоритет метки цвета ниже tree-sitter (100): встроенная разметка сохраняет свои цвета (К4).
local COLOR_PRIORITY = 90

local M = {}

---Адаптер: `nvim_buf_set_extmark` только в namespace «md_callouts» (К2): якорь без отображения (К3), при `icon_space` — inline-метка пробела (#5) и метка
---цвета с приоритетом ниже tree-sitter, `hl_group` — группа вида (К4). Чужие namespace не читает и не чистит.
---@param icon_space boolean  настройка #5: вторая клетка после иконки
---@return md_callouts.MarkPort
---@hsl command
function M.new(icon_space)
  return {
    replace = function(buf, first, last, paintings)
      local ns = namespace.id()
      local clear_to = last >= vim.api.nvim_buf_line_count(buf) and -1 or last
      vim.api.nvim_buf_clear_namespace(buf, ns, first, clear_to)
      for row = first, last - 1 do
        local painting = paintings[row]
        if painting then
          vim.api.nvim_buf_set_extmark(buf, ns, row, painting.color.col, {
            end_row = row,
            end_col = painting.color.end_col,
            hl_group = painting.kind.group,
            priority = COLOR_PRIORITY,
          })
          if painting.anchor then
            vim.api.nvim_buf_set_extmark(buf, ns, row, painting.anchor.col, {
              end_row = row,
              end_col = painting.anchor.end_col,
            })
            if painting.text and Painting.after(icon_space) > 1 then
              vim.api.nvim_buf_set_extmark(buf, ns, row, painting.anchor.end_col, {
                virt_text = { { " " } },
                virt_text_pos = "inline",
              })
            end
          end
        end
      end
    end,
    clear = function(buf)
      vim.api.nvim_buf_clear_namespace(buf, namespace.id(), 0, -1)
    end,
    anchors = function(buf, row)
      local out = {}
      for _, mark in
        ipairs(
          vim.api.nvim_buf_get_extmarks(
            buf,
            namespace.id(),
            { row, 0 },
            { row, -1 },
            { details = true }
          )
        )
      do
        local details = mark[4]
        if not details.hl_group and details.end_col and details.end_col > mark[3] then
          out[#out + 1] = { col = mark[3], end_col = details.end_col }
        end
      end
      return out
    end,
  }
end

return M
