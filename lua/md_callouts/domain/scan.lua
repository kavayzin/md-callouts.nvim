--# selene: allow(unused_variable)
-- Единственный автомат «пункт ли это». Каркас #2.
local continue = require("md_callouts.domain.continue")
local starts = require("md_callouts.domain.starts")
local leaf_step = require("md_callouts.domain.leaf_step")
local opener = require("md_callouts.domain.opener")
local State = require("md_callouts.domain.state")

local M = {}

---Одна строка автомата: (состояние в начале строки, строка, набор видов) → (состояние в начале следующей,
---раскраска строки или nil). Единственное место правила «пункт — выноска» как порядок шагов; сами шаги —
---названные чистые функции: `continue.containers` (продолжение контейнеров; ответ — байт и столбец), `leaf_step.continue`
---(лист; зовётся, когда продолжились все контейнеры), `opener.open` (начало блока, пункт списка через
---`Marker.read`, выноска; получает открытый лист и `matched`, поэтому знает, ленива ли строка). `scan.line`
---только вызывает их по порядку и собирает состояние через `State:with_*`: замыканий и таблиц на строку не
---заводит. Быстрый путь (П-2): все контейнеры продолжились, `starts.can_open` ложно и либо лист — абзац (строка
---его продолжает: состояние то же, раскраска — `opener.continues`), либо листа нет и строка пуста (состояние то
---же, раскраски нет); `opener.open` не зовут. Непустая строка без листа начинает абзац — это уже `opener.open`.
---Строка без смены состояния возвращает `state` тем же объектом: и по быстрому пути, и по ответу `opener.open`
---«те же значения — абзац продолжен».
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
