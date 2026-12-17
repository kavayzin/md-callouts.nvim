-- Раскладка иконки по окну. Каркас #2.
local Cover = require("md_callouts.domain.cover")

local M = {}

---Слот зазора (П-8): байты пробелов и табов между маркером и записью символа — строит домен, не адаптер и не
---сценарий. Зазор — непрерывная серия пробелов и табов, кончающаяся перед `col`; начинается после последнего
---непробельного байта левее (маркер или `>`). Ширину зазора в клетках окна даёт порт окна (таб — по столбцу).
---@param line string
---@param col integer  первый байт записи символа (с 0)
---@return {col:integer, end_col:integer}
---@hsl pure
function M.gap(line, col)
  local from = col
  while from > 0 do
    local b = line:byte(from)
    if b ~= 32 and b ~= 9 then
      break
    end
    from = from - 1
  end
  return { col = from, end_col = col }
end

---Единственное место правила иконки (К3). `slots` — зазор после маркера и записи символа по порядку, у каждого
---ширина в ячейках в этом окне (0 — скрыт: косую прячет tree-sitter или чужая метка; таб — по столбцу окна, не
---по байтам). Иконка занимает последние `icon_cells` клеток «зазор + видимая запись» и кончается в последней
---видимой ячейке записи, левее — пробелы, следом ровно `after` клеток прежнего разделителя; текст не сдвинут.
---Иконка шире места — обрезается краем: решение по вопросу 1 research.
---Слоты по порядку: сначала зазор (`layout.gap`), затем записи символа (`Symbol.units`), у каждого `cells`.
---@param slots {col:integer, end_col:integer, cells:integer}[]
---@param icon string
---@param icon_cells integer  ширина иконки в ячейках (1 или 2), считает окно
---@param after integer
---@return md_callouts.Cover[]
---@hsl pure
function M.icon(slots, icon, icon_cells, after)
  local total, first_vis, last_vis = 0, nil, nil
  for i, s in ipairs(slots) do
    if s.cells > 0 then
      first_vis = first_vis or i
      last_vis = i
      total = total + s.cells
    end
  end
  if not first_vis then
    return {}
  end
  local icon_start = math.max(0, total - (after - 1) - icon_cells)
  local covers = {}
  local at = 0
  for i = first_vis, last_vis do
    local s = slots[i]
    if s.cells > 0 then
      if at + s.cells <= icon_start then
        covers[#covers + 1] = Cover.new(s.col, s.end_col, string.rep(" ", s.cells), false)
      else
        local text = string.rep(" ", icon_start - at) .. icon .. string.rep(" ", after - 1)
        covers[#covers + 1] = Cover.new(s.col, slots[last_vis].end_col, text, true)
        break
      end
      at = at + s.cells
    end
  end
  return covers
end

return M
