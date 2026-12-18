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

---Единственное место правила иконки (К3). `slots` — зазор после маркера, затем знаки записи символа по порядку
---(`Symbol:chars`), у каждого ширина в ячейках в этом окне (0 — скрыт: косую прячет tree-sitter или чужая метка;
---таб — по столбцу окна, не по байтам).
---Иконка кончается в первой видимой ячейке записи, какой бы длины ни был символ: столбец иконок у выносок один.
---Иконка шириной 2 занимает и последнюю ячейку зазора; левее иконки — пробелы. У знака шириной 2 иконка
---кончается в его первой ячейке, вторая — пробел. Иконка шире места — обрезается краем: решение по вопросу 1
---research.
---Остаток записи — знаки после первого видимого. Окно скрывает знаки строки без следа (`hides`) — остаток скрыт,
---за иконкой сразу прежний разделитель; иначе остаток закрыт пробелами, и текст на месте.
---@param slots {col:integer, end_col:integer, cells:integer}[]
---@param icon string
---@param icon_cells integer  ширина иконки в ячейках (1 или 2), считает окно
---@param hides boolean  скрывает ли окно знаки этой строки без следа, отвечает порт окна
---@return md_callouts.Cover[]
---@hsl pure
function M.icon(slots, icon, icon_cells, hides)
  local gap, at = slots[1], 2
  while slots[at] and slots[at].cells == 0 do
    at = at + 1
  end
  local first = slots[at]
  if not first then
    return {}
  end
  local covers = {}
  local left = math.max(0, gap.cells + 1 - icon_cells)
  local text = icon .. string.rep(" ", first.cells - 1)
  if left < gap.cells then
    covers[1] = Cover.new(gap.col, first.end_col, string.rep(" ", left) .. text)
  else
    covers[1] = Cover.new(gap.col, gap.end_col, string.rep(" ", left))
    covers[2] = Cover.new(first.col, first.end_col, text)
  end
  for i = at + 1, #slots do
    local s = slots[i]
    covers[#covers + 1] = Cover.new(s.col, s.end_col, not hides and string.rep(" ", s.cells) or nil)
  end
  return covers
end

return M
