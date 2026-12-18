-- Сценарий «нарисовать выноски строки в окне»: цвет маркера и символа, иконка. Каркас #2.
local Symbol = require("md_callouts.domain.symbol")
local layout = require("md_callouts.domain.layout")

local M = {}
local H = {}

---Слоты раскладки одной записи символа в окне: сначала зазор (`layout.gap`), затем знаки записи (`Symbol:chars`),
---у каждого ширина в ячейках из порта окна.
---@param view md_callouts.ViewPort
---@param win integer
---@param row integer
---@param line string
---@param symbol md_callouts.Symbol
---@return {col:integer, end_col:integer, cells:integer}[]
---@hsl pure
function H.slots(view, win, row, line, symbol)
  local slots = {}
  local gap = layout.gap(line, symbol.col)
  slots[1] =
    { col = gap.col, end_col = gap.end_col, cells = view.cells(win, row, gap.col, gap.end_col) }
  for _, char in ipairs(symbol:chars(line)) do
    slots[#slots + 1] = {
      col = char.col,
      end_col = char.end_col,
      cells = view.cells(win, row, char.col, char.end_col),
    }
  end
  return slots
end

---Рисование строки в окне: якоря из меток → запись символа из строки буфера → вид по набору → ширины окна →
---раскладка домена → покрытия на холст. Слоты: зазор — `layout.gap`, затем `Symbol:chars` записи; ширины —
---`ViewPort.cells`; скрыть ли остаток записи — `ViewPort.hides`; вторую клетку после иконки при `icon_space` ставит
---адаптер меток (`Painting.after`, П-5). Ни снимка, ни своего кэша иконок: что нарисовано, определяют якоря
---и окно сейчас (два окна одного буфера рисуют каждое по себе).
---Цвет от маркера до конца записи символа — поверх tree-sitter (решение владельца 18.12.2026), рисуется всегда, и
---когда иконка снята; цвет текста за символом — постоянная метка ниже tree-sitter (К4).
---@param ports {buffer:md_callouts.BufferPort, marks:md_callouts.MarkPort, view:md_callouts.ViewPort, canvas:md_callouts.CanvasPort}
---@param kinds md_callouts.Kinds
---@param win integer
---@param buf integer
---@param row integer
---@param icon boolean  рисовать ли иконку; нет — видна запись символа (`Reveal:shown`)
---@hsl command
function M.run(ports, kinds, win, buf, row, icon)
  local line = ports.buffer.line_at(buf, row)
  for _, anchor in ipairs(ports.marks.anchors(buf, row)) do
    local symbol = Symbol.read(line, anchor.col)
    local kind = symbol and kinds:get(symbol.text)
    if kind then
      ports.canvas.color(buf, row, anchor.marker, symbol.end_col, kind.group)
    end
    if kind and icon then
      local covers = layout.icon(
        H.slots(ports.view, win, row, line, symbol),
        kind.icon,
        ports.view.icon_cells(kind.icon),
        ports.view.hides(win, row)
      )
      for _, cover in ipairs(covers) do
        ports.canvas.cover(win, buf, row, cover, kind.group)
      end
    end
  end
end

return M
