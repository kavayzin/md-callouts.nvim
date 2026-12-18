-- Адаптер порта меток над Neovim. Каркас #2.

local Painting = require("md_callouts.domain.painting")
local namespace = require("md_callouts.infrastructure.namespace")

-- Приоритет метки цвета ниже tree-sitter (100): встроенная разметка текста сохраняет свои цвета (К4). Цвет маркера
-- и символа поверх tree-sitter кладёт холст в кадре.
local COLOR_PRIORITY = 90

local M = {}

---Адаптер: `nvim_buf_set_extmark` только в namespace «md_callouts» (К2): якорь без отображения (К3), при `icon_space` — метка «после иконки вторая клетка» (#5; пробел виден, пока иконка не снята — `space`) и метка
---цвета с приоритетом ниже tree-sitter, `hl_group` — группа вида (К4). Обе метки — в строке начала: `end_row`
---не задают (так по умолчанию; поле лишнее на десятках тысяч меток при открытии). Таблица полей метки одна на
---вызов `replace` и переписывается от метки к метке: API копирует поля, а десятки тысяч таблиц при открытии —
---лишняя работа сборщику мусора. Чужие namespace не читает и не чистит.
---@param icon_space boolean  настройка #5: вторая клетка после иконки
---@return md_callouts.MarkPort
---@hsl command
function M.new(icon_space)
  return {
    replace = function(buf, first, last, paintings)
      local ns = namespace.id()
      local clear_to = last >= vim.api.nvim_buf_line_count(buf) and -1 or last
      vim.api.nvim_buf_clear_namespace(buf, ns, first, clear_to)
      local color, anchor = { priority = COLOR_PRIORITY }, {}
      for row = first, last - 1 do
        local painting = paintings[row]
        if painting then
          color.end_col, color.hl_group = painting.color.end_col, painting.kind.group
          vim.api.nvim_buf_set_extmark(buf, ns, row, painting.color.col, color)
          if painting.anchor then
            anchor.end_col = painting.anchor.end_col
            vim.api.nvim_buf_set_extmark(buf, ns, row, painting.anchor.col, anchor)
            if painting.text and Painting.after(icon_space) > 1 then
              vim.api.nvim_buf_set_extmark(buf, ns, row, painting.anchor.end_col, {})
            end
          end
        end
      end
    end,
    space = function(buf, row, col, on)
      local ns = namespace.id()
      for _, mark in
        ipairs(
          vim.api.nvim_buf_get_extmarks(buf, ns, { row, col }, { row, col }, { details = true })
        )
      do
        local details = mark[4]
        if not details.hl_group and not details.end_col and (details.virt_text ~= nil) ~= on then
          vim.api.nvim_buf_set_extmark(buf, ns, row, col, {
            id = mark[1],
            virt_text = on and { { " " } } or nil,
            virt_text_pos = on and "inline" or nil,
          })
        end
      end
    end,
    clear = function(buf)
      vim.api.nvim_buf_clear_namespace(buf, namespace.id(), 0, -1)
    end,
    anchors = function(buf, row)
      local out, spaced, marker = {}, {}, nil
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
        if details.hl_group then
          marker = mark[3]
        elseif details.end_col and details.end_col > mark[3] then
          out[#out + 1] = { col = mark[3], end_col = details.end_col, marker = marker or mark[3] }
        else
          spaced[mark[3]] = true
        end
      end
      for _, anchor in ipairs(out) do
        anchor.spaced = spaced[anchor.end_col] or nil
      end
      return out
    end,
  }
end

return M
