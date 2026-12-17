--# selene: allow(unused_variable)
-- Единственный автомат «пункт ли это». Каркас #2.
local continue = require("md_callouts.domain.continue")
local leaf_step = require("md_callouts.domain.leaf_step")
local opener = require("md_callouts.domain.opener")
local State = require("md_callouts.domain.state")

local M = {}

---Одна строка автомата: (состояние в начале строки, строка, набор видов) → (состояние в начале следующей,
---раскраска строки или nil). Единственное место правила «пункт — выноска» как порядок шагов; сами шаги —
---названные чистые функции: `continue.containers` (продолжение контейнеров), `leaf_step.continue` (лист),
---`opener.open` (начало блока, пункт списка через `Marker.read`, выноска). `scan.line` только вызывает их
---по порядку и собирает состояние через `State:with_*`: замыканий и таблиц на строку не заводит. Строка без
---смены состояния возвращает `state` тем же объектом (П-2).
---@param state md_callouts.State
---@param line string
---@param kinds md_callouts.Kinds
---@return md_callouts.State next
---@return md_callouts.Painting|nil
---@hsl pure
function M.line(state, line, kinds)
  return error("не сделано: шаг 3", 0)
end

return M
