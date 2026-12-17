--# selene: allow(unused_variable)
-- Группы подсветки видов. Каркас #2.

local M = {}

---Группы `MdCallout<имя>` для каждого вида набора: `default = true` и связь с группой темы `kind.theme` (поле вида; умолчания
---лежат в `Kinds`, здесь таблицы «вид → группа» нет — П-4; не равной Normal (тема пользователя сильнее; `:colorscheme` и `highlight clear` их не теряют — повтор по `ColorScheme`).
---Чужих групп не меняет.
---@param kinds md_callouts.Kinds
---@hsl command
function M.define(kinds)
  error("не сделано: шаг 11", 0)
end

return M
