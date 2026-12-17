---Порт окна: что видит пользователь. `cells` — ширина в ячейках экрана байтов `col`..`end_col` строки в этом
---окне: 0 у скрытых (conceal: tree-sitter, чужие метки, синтаксис), таб — по столбцу окна, широкий знак — 2;
---учтены `conceallevel`, `concealcursor`, строка курсора этого окна. `icon_cells` — ширина иконки (ambiwidth).
---Одно окно — одни ответы: общего кэша между окнами одного буфера нет.
---@class md_callouts.ViewPort
---@field cells fun(win:integer, row:integer, col:integer, end_col:integer):integer
---@field icon_cells fun(icon:string):integer
---@hsl contract
local ViewPort = {}

return ViewPort
