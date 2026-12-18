---Порт холста окна. `color` — отрезок строки `col`..`end_col` в группе вида на кадр, поверх tree-sitter.
---`cover` — нарисовать покрытие на кадр (ephemeral overlay, `hl_mode = "replace"`: ячейка иконки в
---группе вида, без смешения с подсветкой под ней); покрытие без текста — скрыть его байты (ephemeral `conceal`
---без знака: ячеек не занимают). Постоянных меток с отображением у плагина нет (К3). Договор адаптера (П-8): метка ставится по байту
---покрытия (`col`); столбец окна `virt_text_win_col` берётся только когда покрытие начинается с таба —
---для скрытых знаков он уводит иконку на клетку (0.13.0); результат `nvim_win_call` берётся первым значением в
---скобках (0.12.7 отдаёт одно значение, 0.13.0 — несколько).
---@class md_callouts.CanvasPort
---@field color fun(buf:integer, row:integer, col:integer, end_col:integer, group:string)
---@field cover fun(win:integer, buf:integer, row:integer, cover:md_callouts.Cover, group:string)
---@hsl contract
local CanvasPort = {}

return CanvasPort
