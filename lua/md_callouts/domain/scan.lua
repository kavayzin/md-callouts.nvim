--# selene: allow(unused_variable)
-- Единственный автомат «пункт ли это». Каркас #2.
local Painting = require("md_callouts.domain.painting")
local State = require("md_callouts.domain.state")
local Symbol = require("md_callouts.domain.symbol")

local M = {}

---Одна строка автомата: (состояние в начале строки, строка, набор видов) → (состояние в начале следующей,
---раскраска строки или nil). Это единственное место правила «пункт — выноска»: грамматика пункта CommonMark
---(маркеры `-` `*` `+` `1.` `1)`, отступ, вложенность, цитата `> -`), не выноски (блок кода ``` и ~~~, символ,
---которого нет в наборе, пункт без пробела после маркера), абзац пункта с ленивыми строками. Второго места
---правила нет: его не повторяют ни снимок, ни слой Neovim.
---@param state md_callouts.State
---@param line string
---@param kinds md_callouts.Kinds
---@return md_callouts.State next
---@return md_callouts.Painting|nil
---@hsl pure
function M.line(state, line, kinds)
  return error("не сделано: шаг 2", 0)
end

return M
