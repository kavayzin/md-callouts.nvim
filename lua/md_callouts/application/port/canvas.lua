---Порт холста окна: нарисовать покрытие на кадр (ephemeral overlay, `hl_mode = "replace"`: ячейка иконки в
---группе вида, без смешения с подсветкой под ней). Постоянных меток с отображением у плагина нет (К3).
---@class md_callouts.CanvasPort
---@field cover fun(win:integer, buf:integer, row:integer, cover:md_callouts.Cover, group:string)
---@hsl contract
local CanvasPort = {}

return CanvasPort
