-- Знаки начала блока. Каркас #2.

local cells = require("md_callouts.domain.cells")

local M = {}

-- Знаки, с которых может начаться блок: `>` `-` `+` `*` `_` `=` `#` `~` `` ` `` `<` и цифры.
local SPECIAL = {}
for b in string.gmatch(">-+*_=#~`<0123456789", ".") do
  SPECIAL[string.byte(b)] = true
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
  local at, _, indent = cells.first_nonblank(line, col, column)
  local b = string.byte(line, at + 1)
  if b == nil then
    return false
  end
  return indent >= 4 or SPECIAL[b] == true
end

return M
