--# selene: allow(unused_variable)
-- Адаптер порта холста над Neovim. Каркас #2.

local M = {}

---Адаптер: ephemeral `nvim_buf_set_extmark` с `virt_text_pos = "overlay"`, `hl_mode = "replace"`,
---в кадре decoration provider. Договор холста (П-8): метка ставится по байту покрытия
---(`col`); `virt_text_win_col` (столбец окна) — только когда покрытие начинается с таба, для скрытых знаков он
---уводит иконку на клетку (0.13.0); результат `nvim_win_call` берётся первым значением в скобках (0.12.7 —
---одно значение, 0.13.0 — несколько).
---@return md_callouts.CanvasPort
---@hsl command
function M.new()
  error("не сделано: шаг 10", 0)
end

return M
