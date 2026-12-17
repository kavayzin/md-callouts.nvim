--# selene: allow(unused_variable)
-- Раскладка иконки по окну. Каркас #2.
local Cover = require("md_callouts.domain.cover")

local M = {}

---Единственное место правила иконки (К3). `slots` — зазор после маркера и записи символа по порядку, у каждого
---ширина в ячейках в этом окне (0 — скрыт: косую прячет tree-sitter или чужая метка; таб — по столбцу окна, не
---по байтам). Иконка занимает последние `icon_cells` клеток «зазор + видимая запись» и кончается в последней
---видимой ячейке записи, левее — пробелы, следом ровно `after` клеток прежнего разделителя; текст не сдвинут.
---Иконка шире места — обрезается краем: решение по вопросу 1 research.
---@param slots {col:integer, end_col:integer, cells:integer}[]
---@param icon string
---@param icon_cells integer  ширина иконки в ячейках (1 или 2), считает окно
---@param after integer
---@return md_callouts.Cover[]
---@hsl pure
function M.icon(slots, icon, icon_cells, after)
  return error("не сделано: шаг 5", 0)
end

return M
