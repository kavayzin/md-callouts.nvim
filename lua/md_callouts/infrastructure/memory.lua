-- Двойники портов в памяти: сценарии application проверяются без Neovim. Каркас #2.

local M = {}

---Двойник порта буфера над списком строк; правка строк — `set` на двойнике; `lines` — как порт.
---@param lines string[]
---@return md_callouts.BufferPort twin
---@hsl command
function M.buffer(lines)
  local rows = vim.deepcopy(lines)
  local twin = {}
  function twin.line_count()
    return #rows
  end
  function twin.lines(_, first, last)
    return vim.list_slice(rows, first + 1, last)
  end
  function twin.line_at(_, row)
    return rows[row + 1]
  end
  function twin.set(new_lines)
    rows = vim.deepcopy(new_lines)
  end
  return twin
end

---Двойник порта меток: метки в таблице; `dump()` отдаёт их для сверки.
---@return md_callouts.MarkPort twin
---@hsl command
function M.marks()
  local stored = {}
  local twin = { replaced = {} }
  function twin.replace(buf, first, last, paintings)
    twin.replaced[#twin.replaced + 1] = { buf = buf, first = first, last = last }
    stored[buf] = stored[buf] or {}
    for row = first, last - 1 do
      local painting = paintings[row]
      stored[buf][row] = painting
          and {
            group = painting.kind.group,
            color = vim.deepcopy(painting.color),
            anchor = painting.anchor
              and { col = painting.anchor.col, end_col = painting.anchor.end_col },
          }
        or nil
    end
  end
  function twin.clear(buf)
    stored[buf] = nil
  end
  function twin.anchors(buf, row)
    local mark = stored[buf] and stored[buf][row]
    return mark
        and mark.anchor
        and { { col = mark.anchor.col, end_col = mark.anchor.end_col, marker = mark.color.col } }
      or {}
  end
  function twin.dump(buf)
    return vim.deepcopy(stored[buf] or {})
  end
  return twin
end

---Двойник порта окна: ширины из таблицы теста.
---@param widths table<string, integer>  ключ «строка:байт» → ширина; нет ключа — 1
---@param icon_cells integer
---@param hides boolean  скрывает ли окно знаки без следа
---@return md_callouts.ViewPort twin
---@hsl command
function M.view(widths, icon_cells, hides)
  local twin = {}
  function twin.cells(_, row, col, end_col)
    local total = 0
    for byte = col, end_col - 1 do
      total = total + (widths[row .. ":" .. byte] or 1)
    end
    return total
  end
  function twin.hides()
    return hides
  end
  function twin.icon_cells()
    return icon_cells
  end
  return twin
end

---Двойник порта холста: запоминает отрезки цвета и покрытия в порядке рисования.
---@return md_callouts.CanvasPort twin
---@hsl command
function M.canvas()
  local twin = { drawn = {}, colored = {} }
  function twin.color(_, row, col, end_col, group)
    twin.colored[#twin.colored + 1] = { row = row, col = col, end_col = end_col, group = group }
  end
  function twin.cover(win, buf, row, cover, group)
    twin.drawn[#twin.drawn + 1] = { win = win, buf = buf, row = row, cover = cover, group = group }
  end
  return twin
end

return M
