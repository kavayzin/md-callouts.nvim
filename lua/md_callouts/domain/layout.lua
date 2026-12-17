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
    local b = string.byte(line, from)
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
  local total = 0
  for _, slot in ipairs(slots) do
    total = total + slot.cells
  end
  -- Иконка кончается на последней видимой клетке записи, когда после неё остаётся одна клетка прежнего
  -- разделителя (`after` = 1); больше клеток после иконки — иконка левее на столько же.
  local stop = total - (after - 1)
  local start = math.max(stop - icon_cells, 0)
  -- Черновик покрытий: слоты, которых касается иконка, склеены в одно покрытие; значения строятся после.
  local draft = {}
  local icon_at = nil
  local at = 0
  for _, slot in ipairs(slots) do
    local from, to = at, at + slot.cells
    at = to
    if slot.cells > 0 then
      if to <= start or from >= stop then
        draft[#draft + 1] = { slot.col, slot.end_col, string.rep(" ", slot.cells), false }
      elseif icon_at == nil then
        icon_at = #draft + 1
        draft[icon_at] = { slot.col, slot.end_col, string.rep(" ", start - from) .. icon, true }
      else
        draft[icon_at][2] = slot.end_col
      end
      if icon_at ~= nil and from < stop and to > stop then
        draft[icon_at][3] = draft[icon_at][3] .. string.rep(" ", to - stop)
      end
    end
  end
  local covers = {}
  for i, d in ipairs(draft) do
    covers[i] = Cover.new(d[1], d[2], d[3], d[4])
  end
  return covers
end

return M
