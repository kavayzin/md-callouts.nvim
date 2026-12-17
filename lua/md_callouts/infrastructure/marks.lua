--# selene: allow(unused_variable)
-- Адаптер порта меток над Neovim. Каркас #2.

local M = {}

---Адаптер: `nvim_buf_set_extmark` только в namespace «md_callouts» (К2): якорь без отображения (К3) и метка
---цвета с приоритетом ниже tree-sitter, `hl_group` — группа вида (К4). Чужие namespace не читает и не чистит.
---@return md_callouts.MarkPort
---@hsl command
function M.new()
  error("не сделано: шаг 10", 0)
end

return M
