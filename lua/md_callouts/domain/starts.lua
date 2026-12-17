-- Знаки начала блока. Каркас #2.
-- ОБХОД: импорт `cells` — правило «отступ не меньше 4 клеток» требует счёта клеток, а их считает только `cells`;
-- в каркасе у `starts` импортов нет (без него — второе место счёта клеток или неиспользуемый `column`).
local cells = require("md_callouts.domain.cells")

local M = {}

local START = {}
for c in ("><-+*_=#~`0123456789"):gmatch(".") do
  START[c:byte()] = true
end

---Единственное место знаков, с которых может начаться блок: первый непробельный знак из `>` `-` `+` `*` `_` `=`
---`#` `~` `` ` `` `<` или цифра, либо отступ не меньше 4 клеток (код отступом). Ответ — «может»: ложное «может»
---допустимо (строку тогда читает `opener.open`), ложное «не может» — нарушение правила. Зовут его два места:
---`opener.open` (раннее «блок не начат») и быстрый путь `scan.line` (строка без знаков начала не меняет
---состояние и не выделяет память, П-2). Закон: когда ответ «нет», `opener.open` ничего не открывает.
---@param line string
---@param col integer     байт после префикса контейнеров (с 0)
---@param column integer  его столбец
---@return boolean
---@hsl pure
function M.can_open(line, col, column)
  local col2, _, indent = cells.first_nonblank(line, col, column)
  local b = line:byte(col2 + 1)
  return b ~= nil and (indent >= 4 or START[b] == true)
end

return M
