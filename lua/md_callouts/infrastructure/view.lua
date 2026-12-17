--# selene: allow(unused_variable)
-- Адаптер порта окна над Neovim. Каркас #2.

local M = {}

---Адаптер: ширина байтов в окне с учётом настоящего скрытия — захваты tree-sitter с `conceal`
---(`get_parser`, `query.get`, `iter_captures`, `get_range`: есть в 0.12.7 и в 0.13.0), чужие метки с `conceal`,
---`conceallevel` и `concealcursor` именно этого окна, строка курсора этого окна, `virtcol` для табов. Правило скрытия — как в порте окна (П-9: уровень 1 — серия скрытых
---байтов одна клетка, уровень 2 — клетка только у скрытия с `cchar`); результат `nvim_win_call` — первое значение
---в скобках (0.12.7 и 0.13.0 различаются числом значений).
---`get_captures_at_pos` не берём (устарела в 0.13).
---@return md_callouts.ViewPort
---@hsl command
function M.new()
  error("не сделано: шаг 10", 0)
end

return M
