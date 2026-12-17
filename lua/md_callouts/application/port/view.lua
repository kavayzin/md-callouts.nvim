---Порт окна: что видит пользователь. `cells` — ширина в ячейках экрана байтов `col`..`end_col` строки в этом
---окне: 0 у скрытых (conceal: tree-sitter, чужие метки, синтаксис), таб — по столбцу окна, широкий знак — 2;
---учтены `conceallevel`, `concealcursor`, строка курсора этого окна. Правило скрытия (П-9): при
---`conceallevel` 0 ничего не скрыто; при 1 серия подряд скрытых байтов — ровно одна клетка (`cchar` или пробел);
---при 2 серия — одна клетка, только если у скрытия есть `cchar`, иначе 0; при 3 — 0. Строка курсора с
---`concealcursor` без нужного режима не скрывает ничего. `icon_cells` — ширина иконки (ambiwidth).
---Одно окно — одни ответы: общего кэша между окнами одного буфера нет.
---@class md_callouts.ViewPort
---@field cells fun(win:integer, row:integer, col:integer, end_col:integer):integer
---@field icon_cells fun(icon:string):integer
---@hsl contract
local ViewPort = {}

return ViewPort
